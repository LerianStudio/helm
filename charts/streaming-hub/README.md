# streaming-hub Helm chart

Deploys **streaming-hub** — the Lerian service that consumes
[`lib-streaming`](https://github.com/LerianStudio) CloudEvents from
Kafka/Redpanda and fans them out to per-tenant SaaS/BYOC subscribers.

This is a **multi-component** chart built on one image and one binary, selected
at runtime into a role via `STREAMING_HUB_ROLE`. There are **no** database,
broker, or OTEL subcharts — Kafka/Redpanda and PostgreSQL are shared external
infra, and OTEL is env-wired (see [External dependencies](#external-dependencies)).

---

## Chart Contract

- Chart type: `multi-component`
- Required secrets: `secrets.STREAMING_HUB_POSTGRES_DSN` (the DSN carries the DB password); `secrets.STREAMING_HUB_DASHBOARD_CURSOR_HMAC_KEY` (32 bytes base64, mandatory in every mode from `appVersion 2.x` on — see [Requirements of the 2.x line](#requirements-of-the-2x-line)); `secrets.LICENSE_KEY` (the Lerian license, mandatory in every environment on a license-gated image unless `streamingHub.licenseFile.existingSecret` is set — see [License](#license-lib-license-go-global-mode)); `secrets.STREAMING_HUB_KAFKA_SCRAM_PASSWORD` (when the broker requires SASL/SCRAM; the matching `configmap.STREAMING_HUB_KAFKA_SCRAM_USERNAME` is NOT a credential and lives in the ConfigMap); `secrets.STREAMING_HUB_DEV_KEK` (dev-only KEK material — the pointer `configmap.STREAMING_HUB_KEK_REF` names it; in staging and production, including the chart default `STREAMING_HUB_ENV=production`, the hub refuses to start unless `STREAMING_HUB_KEK_REF` names another variable in the Secret that carries the KEK); `secrets.STREAMING_HUB_REDIS_PASSWORD` (when the rate-limiter Redis/Valkey requires AUTH — the endpoint itself is not a credential and lives in `configmap.STREAMING_HUB_REDIS_ADDRESS`). Multi-tenant needs exactly one extra secret: `secrets.MULTI_TENANT_SERVICE_API_KEY`, which authenticates the hub to the tenant-manager it reads the control-plane allowlist from — from the 2.x line on, an empty one refuses the boot alongside a missing `configmap.MULTI_TENANT_URL`. It also needs `ENV_NAME` (`global.observability.deploymentEnvironment` or `configmap.ENV_NAME`) set to the environment name; empty or `local` refuses the boot. Each TENANT's own credentials still need no secret here: the hub sweeps them from AWS Secrets Manager with its own IAM identity. All blank by default; the DSN is always emitted (an empty DSN fails the app fast at boot rather than failing the render). Provide sensitive values inline through a protected values source or set `streamingHub.useExistingSecret` + `streamingHub.existingSecretName` (the path GitOps uses, with a Vault-injected Secret).
- Dependency notes: **No bundled subcharts.** Kafka/Redpanda, PostgreSQL and Redis/Valkey are shared external infra — supply `configmap.STREAMING_HUB_KAFKA_BROKERS`, `secrets.STREAMING_HUB_POSTGRES_DSN` and `configmap.STREAMING_HUB_REDIS_ADDRESS` (every role refuses to start without it; see [Rate limiting](#rate-limiting)). OTEL is env-wired to a node-local collector (`HOST_IP:4317`, gated on `streamingHub.telemetry.enabled`) — there is no OTEL collector subchart. The optional `bootstrap-postgres` Job provisions the hub's single database when `global.externalPostgresDefinitions.enabled=true`.
- Migrations: the hub applies its schema **out of band** (the app never migrates itself). Enable the migration Job with `streamingHub.migrations.enabled=true` (default off). It is a PreSync hook that runs the stock `migrate/migrate` toolchain (image `ghcr.io/lerianstudio/streaming-hub-migrations`) BEFORE the app rolls out. The hook chain is **`bootstrap-postgres` (sync-wave -10, role+db) → `migration-secret` (-5, the DSN) → `migrations` Job (-1, the schema) → app Deployment (main Sync)**. The Job's only env is `STREAMING_HUB_POSTGRES_DSN` (from the migration-secret, or `migrations.existingSecretName` when `migrations.useExistingSecret=true`). Without the Job (or migrations applied another way), the app refuses to boot or stays not ready, because the database schema is older than the version it requires. **When `migrations.useExistingSecret=true`, the named secret must already exist in the namespace before the PreSync phase runs** — do not point it at the chart-managed application Secret (`streamingHub.existingSecretName` / inline `secrets.*`), which is created later in the main Sync phase and is therefore absent when the hook fires; the chart provisions its own PreSync `migration-secret` precisely to close that ordering gap.
- Production overrides: choose `streamingHub.mode` (`all` vs `split`); size per-role `replicaCount` / `autoscaling` / `resources` and the Postgres pool (`poolMaxOpenConns` / `poolMaxIdleConns`) honoring **Σ(replicas × poolMaxOpenConns) ≤ Postgres `max_connections`**; set `image.tag`, `ingress`, the secrets (inline or `useExistingSecret`), and `configmap.TRUSTED_PROXIES` to the CIDRs of the proxies in front of the hub (see [Access Manager client settings](#access-manager-client-settings-trusted_proxies-auth_cache_ttl)).
- Source/license: Source is in `github.com/LerianStudio/helm`; license is Elastic License 2.0.

---

## Requirements of the 2.x line

`appVersion 2.1.0` asks for four things the 1.x line did not. They do **not**
all behave the same way when missing, and the difference matters when you are
reading a pod that will not start — or one that started against the wrong Redis. All four are environment wiring the chart exposes but does not invent.

### Refuse the boot

| Requirement | Where | Without it |
|-------------|-------|------------|
| **`STREAMING_HUB_DASHBOARD_CURSOR_HMAC_KEY`**, 32 bytes, base64 | Secret (always emitted; pinned via `secretKeyRef`) | Mandatory in EVERY mode. Absent or short, the app refuses to start. The value is never echoed — supply it through the gitops/Vault path (`useExistingSecret`), never in a values file in git. |
| **A DSN that verifies the server certificate**: `sslmode=verify-full` plus `sslrootcert=/etc/streaming-hub/postgres-ca/bundle.pem` | Secret (the DSN) + `postgres.caBundle` (the file) | In staging and production the hardened boot rejects `sslmode=require` with no CA. Turn on `postgres.caBundle.enabled` so the bundle exists at that path — see [Postgres TLS and the CA bundle](#postgres-tls-and-the-ca-bundle). |
| **`STREAMING_HUB_REDIS_ADDRESS`** and **`RATE_LIMIT_ENABLED=true`** | ConfigMap (`streamingHub.datastores.redis` / `streamingHub.rateLimit` / `configmap.<KEY>`) | Every role refuses to start when the address is empty or `RATE_LIMIT_ENABLED` is not `true`. The connection is also checked at boot: an address the hub cannot reach stops it. |

### Degrade instead

| Situation | What actually happens |
|-----------|-----------------------|
| The address points at the **tenant-manager's** Redis | Also no crash: **nothing at boot detects this.** Giving the hub its own instance is a Lerian decision about blast radius and quota, not something the app enforces — the control-plane store is a different tenant of the same technology, not a shared cache. Getting it wrong is silent, so it is the operator's job to point `STREAMING_HUB_REDIS_ADDRESS` at an instance dedicated to the hub. |

---

## License (lib-license-go, GLOBAL mode)

streaming-hub `3.0.0` and later refuses to
boot without a valid Lerian license, in **every** environment. Two
**unprefixed** variables carry the contract (`LICENSE_KEY`, or `LICENSE_FILE_PATH`, which the chart sets). They follow the platform's
lib-license-go convention, so a `STREAMING_HUB_`-prefixed spelling reads empty.

| Variable | Where | Default | Without it / wrong |
|----------|-------|---------|--------------------|
| **`LICENSE_KEY`** | Secret: `secrets.LICENSE_KEY` (always emitted, even empty), or the Secret named by `existingSecretName`, where the Deployments pin it via `secretKeyRef` | `""` | Required unless `streamingHub.licenseFile.existingSecret` is set (file mode, below). Without either the app refuses to start (`ErrMissingLicenseKey`). On the `useExistingSecret` path a Secret without the key fails container creation (`CreateContainerConfigError`, "couldn't find key LICENSE_KEY"). Supply it through Vault/ExternalSecret, never in a values file in git. |
| `ORGANIZATION_IDS` | ConfigMap: `configmap.ORGANIZATION_IDS` | unset | Deprecated and ignored: still accepted so an upgrade that sets it keeps validating, never rendered. |
| `IS_DEVELOPMENT` | ConfigMap: `configmap.IS_DEVELOPMENT` | unset | Deprecated and ignored: still accepted so an upgrade that sets it keeps validating, never rendered. Products validate licenses only on the production license server. |

The render refuses `streamingHub.extraEnvVars.LICENSE_KEY`,
because that would put the license in plaintext on the Deployment spec.

**Licence file (optional).** `streamingHub.licenseFile.existingSecret` names a Secret
holding a signed licence file under the key `license`. It is mounted read-only as the
directory `/etc/lerian/license` on every Deployment and `LICENSE_FILE_PATH` points at
it; only the `license` key is projected (a Secret without it fails pod creation), and the `LICENSE_KEY` `secretKeyRef` then becomes `optional`. File mode needs an image on lib-license-go v5.

> **Rollout order on the `useExistingSecret` path.** From this chart version on,
> every Deployment pins `LICENSE_KEY` by name, whatever the image tag, unless
> `streamingHub.licenseFile.existingSecret` is set. Add the key
> to the Vault/ExternalSecret source **before** you roll the chart out. That
> includes environments still pinned to a pre-license image, which ignores the
> value but cannot start without the key being present.

---

## Pod Spreading (`global.scheduling.spread`)

Every component Deployment (`all`, `ingest`, `delivery`) renders
`topologySpreadConstraints` from the `lerian-common` spread preset. The default is
**soft** (`ScheduleAnyway`) across nodes, so replicas spread across nodes (e.g. spot
nodes) whenever possible, but a pod is never left `Pending` because of it. Zone
spreading is **off** by default (`zone: ""`): on clusters without the
`topology.kubernetes.io/zone` label a zone constraint silently cancels the node spread.

Precedence: `streamingHub.<component>.topologySpreadConstraints` (non-empty) >
`streamingHub.topologySpreadConstraints` > the preset, whose fields resolve
`streamingHub.<component>.spread.<field>` > `streamingHub.spread.<field>` >
`global.scheduling.spread.<field>`. Each constraint counts only the component's own
pods of the same ReplicaSet (`matchLabelKeys: [pod-template-hash]`).

On EKS + Karpenter use a hard node spread:

```yaml
global:
  scheduling:
    spread: { hostname: DoNotSchedule, zone: ScheduleAnyway, maxSkew: 1, minDomains: 2, nodeTaintsPolicy: Honor }
```

`minDomains: 2` is required with `DoNotSchedule`: skew is measured only against
existing nodes, so a single eligible node would otherwise take both replicas.

## Installing the Chart

```bash
helm install streaming-hub oci://ghcr.io/lerianstudio/streaming-hub-helm --version <version> -n streaming-hub --create-namespace
```

With a custom values file:

```bash
helm install streaming-hub oci://ghcr.io/lerianstudio/streaming-hub-helm --version <version> -n streaming-hub -f my-values.yaml
```

## Uninstalling the Chart

```bash
helm uninstall streaming-hub -n streaming-hub
```

---

## The `mode` switch (read this first)

`streamingHub.mode` decides the topology. It is an **either/or**:

| `mode`  | Renders | `STREAMING_HUB_ROLE` | When |
|---------|---------|----------------------|------|
| `all` (default) | ONE Deployment + Service + PDB (+ HPA) | `all` | Single co-resident deployment. Byte-equivalent to the historical single binary. |
| `split` | TWO Deployments + Services (ingest + delivery), each with its own PDB (+ HPA) | `ingest` / `delivery` | Ingest and delivery scaled independently as N + M replicas. |

### > **DOUBLE-CONSUME HAZARD — the load-bearing rule**

> **NEVER run a `mode: all` release AND a `mode: split` release against the same
> Kafka/Redpanda cluster.** Both consuming roles (`all` and `ingest`) join the **one**
> ingest consumer group. An `all` pod and an `ingest` pod consuming together
> means **every event is double-consumed and double-delivered.** The `mode`
> switch enforces either/or within a single release — do not defeat it by
> deploying two releases that overlap.

### Worked example — `mode: all`

```yaml
streamingHub:
  mode: all
  all:
    replicaCount: 1
    poolMaxOpenConns: 25   # role=all holds both planes' connections
    poolMaxIdleConns: 12
```

Renders: `streaming-hub-all` Deployment + `streaming-hub-all` Service, plus the
shared `streaming-hub` ConfigMap + Secret + ServiceAccount. One consumer-group
member set — no double-consume possible.

### Worked example — `mode: split` (independent scaling)

```yaml
streamingHub:
  mode: split
  ingest:
    replicaCount: 3
    poolMaxOpenConns: 8    # consume-poll + inbox tx + partition-cron
    poolMaxIdleConns: 4
    autoscaling: { enabled: true, minReplicas: 3, maxReplicas: 4 }
  delivery:
    replicaCount: 2
    poolMaxOpenConns: 16   # 8 dispatch workers + reclaim + dlq + delivery /readyz
    poolMaxIdleConns: 10
    autoscaling: { enabled: true, minReplicas: 2, maxReplicas: 4 }
```

Renders `streaming-hub-ingest` and `streaming-hub-delivery` Deployments +
Services + HPAs, sharing the one ConfigMap + Secret. Each Deployment gets its
own `STREAMING_HUB_ROLE` and pool sizing as **explicit per-Deployment env**
(which wins over the shared `envFrom`).

---

## Connection-budget invariant

streaming-hub owns **ONE** shared PostgreSQL database. Every open connection on
every pod of every role draws from that single `max_connections` budget.

> **Σ over all running pods of `(replicas × poolMaxOpenConns)` + headroom ≤ PostgreSQL `max_connections`.**
> Under HPA, use `maxReplicas` (not `replicaCount`) in the sum.

Worked example (`max_connections = 100`, `mode: split`):

| Role | replicas | poolMaxOpenConns | connections |
|------|----------|------------------|-------------|
| ingest | 3 | 8 | 24 |
| delivery | 4 | 16 | 64 |
| **total** | | | **88** (leaves 12 for admin/migrations) ✅ |

Adding an `all` pod (25) → `88 + 25 = 113 > 100` ❌. The `mode` either/or already
forbids that combination; the budget math is why it also matters operationally.

---

## Health, drain, and termination

- **Probes** come from the `lerian-common` health preset and hit the internal `health` port `8099` (`HEALTH_PORT`):
  - `startupProbe` and `livenessProbe`: `GET /health`, process only.
  - `readinessProbe`: `GET /readyz`, the pod's own state (including the `license` check, so a pod whose license server is unreachable at boot stays alive and not ready). Postgres and Kafka hold `/readyz` until their first success, then only report.
  - `/metrics` and, in multi-tenant mode, `/readyz/tenant/:id` are served on `8099` too. The main port `8080` keeps `/health`, `/version` and `/runtime`; `/healthz` no longer exists.
- **Port `8099` is an internal ClusterIP Service port** (`health`), never an Ingress backend.
- **2 replicas, a PDB and a zero-unavailable rolling update** are owned by the preset; the replica count is `streamingHub.<role>.replicaCount`.
- **Drain.** `SHUTDOWN_DRAIN_DELAY` (default `15s`) keeps serving after SIGTERM, then `SHUTDOWN_TIMEOUT` (default `30s`, the hub refuses to boot at `35s` or more) bounds the teardown. `terminationGracePeriodSeconds` is `drain + timeout + 10s` = `55`. Tune only `streamingHub.health.drainSeconds` / `shutdownSeconds`.
- `STREAMING_HUB_SHUTDOWN_TIMEOUT` and `STREAMING_HUB_PRE_STOP_DRAIN_TIMEOUT` are gone from the chart. The chart refuses an `image.tag` below `3.3.0` (the first image serving `8099`); the image and the chart move together.

---

## Secrets sourcing

Two mutually-exclusive paths:

| `useExistingSecret` | Behavior |
|---------------------|----------|
| `false` (default) | The chart renders `templates/secrets.yaml` from `streamingHub.secrets` (base64-encoded). `STREAMING_HUB_POSTGRES_DSN` is ALWAYS emitted (even empty) so a bare `helm template` succeeds; an empty DSN fails the app fast at boot. Empty optional keys are skipped. |
| `true` | **No** Secret is rendered. Deployments reference `existingSecretName`. This is the **gitops/Vault path** (an external secret is projected into the named Secret) and is the production default. **Key contract:** the named Secret MUST carry `STREAMING_HUB_POSTGRES_DSN`, `STREAMING_HUB_DASHBOARD_CURSOR_HMAC_KEY` **and** `LICENSE_KEY` (unless `streamingHub.licenseFile.existingSecret` is set) — each Deployment pins them via explicit `secretKeyRef`s, so a Secret missing a required one fails container creation (`CreateContainerConfigError`, "couldn't find key") instead of CrashLooping the app. |

Sensitive keys (all in `streamingHub.secrets`, all default `""`):
`STREAMING_HUB_POSTGRES_DSN`, `STREAMING_HUB_KAFKA_CA_CERT`,
`STREAMING_HUB_DEV_KEK` (dev only) and
`STREAMING_HUB_DASHBOARD_CURSOR_HMAC_KEY` (32 bytes base64, mandatory from 2.x) and
`LICENSE_KEY` (mandatory in every environment on a license-gated image unless `streamingHub.licenseFile.existingSecret` is set — see
[License](#license-lib-license-go-global-mode))
— these five are ALWAYS emitted (even empty)
so a bare render succeeds and their non-credential-shaped names are still counted
by the coverage check; plus `STREAMING_HUB_KAFKA_SCRAM_PASSWORD`,
`STREAMING_HUB_REDIS_PASSWORD` (rate-limiter AUTH; may legitimately stay empty)
and `POSTGRES_PASSWORD` (migration-toolchain parity; no in-cluster consumer), all
emit-when-set. Not secrets (live in the ConfigMap): `STREAMING_HUB_KAFKA_SCRAM_USERNAME`
(username, not a credential — and **emit-when-set there too**: the Deployment reads
the Secret first and the ConfigMap second, so an unconditional empty value here
would overwrite a username projected from Vault into the same key; set it in one
place, never both), `STREAMING_HUB_KEK_REF` (a POINTER — the NAME of
the env var holding the KEK material) and `STREAMING_HUB_REDIS_ADDRESS` /
`STREAMING_HUB_REDIS_TLS` / `STREAMING_HUB_REDIS_CA_CERT` (an endpoint, a flag,
and a public CA cert — the credential travels in its own key).

---

## External dependencies

This chart provisions **none** of the following — they live outside it:

- **Kafka / Redpanda** — the CloudEvents bus the hub consumes. Point
  `STREAMING_HUB_KAFKA_BROKERS` at the cluster; supply SASL/SCRAM creds via the
  Secret when `STREAMING_HUB_KAFKA_SCRAM_MECHANISM` is set. In staging and
  production (the chart default `STREAMING_HUB_ENV=production`) the hub refuses
  plaintext Kafka: set `configmap.STREAMING_HUB_KAFKA_TLS_ENABLED="true"`.
- **PostgreSQL** — the single hub-owned database (`tenant_id` is a column, not a
  per-tenant DB). Either point `STREAMING_HUB_POSTGRES_DSN` at a pre-provisioned
  managed host, **or** enable `global.externalPostgresDefinitions.enabled` to run
  the bootstrap Job that creates the hub's one DB + role on a shared host.
- **Redis / Valkey** — the store behind the control plane's per-tenant rate
  limiting (`lib-commons` ratelimit, fixed window). Point
  `configmap.STREAMING_HUB_REDIS_ADDRESS` at it (`host:port`) and put its
  password, if it takes one, in `secrets.STREAMING_HUB_REDIS_PASSWORD`. See
  [Rate limiting](#rate-limiting) — **the chart ships no default address, and every role refuses to start without one.**
- **OTEL collector** — **not** a subchart (deliberate; declaring it would force
  an OCI pull on `helm lint`/`template`). When `streamingHub.telemetry.enabled=true`
  (a chart-level toggle, not an app env var), the Deployment injects `HOST_IP` via
  the downward API and sets `OTEL_EXPORTER_OTLP_ENDPOINT=$(HOST_IP):4317`
  (node-local DaemonSet collector).

---

## Plaintext OTEL to the node-local collector (`ALLOW_INSECURE_OTEL`)

With `streamingHub.telemetry.enabled` on, the pod ships telemetry to the collector on its own node at `http://$(HOST_IP):4317`, in plaintext. lib-observability refuses a plaintext exporter in production unless `ALLOW_INSECURE_OTEL` carries a reason, so the chart sets that variable on the container. The value resolves in this order:

1. `streamingHub.configmap.ALLOW_INSECURE_OTEL`
2. `global.observability.allowInsecureOtel`, one value for the whole environment
3. the default reason, `node-local collector on the pod's own node`

`null` counts as unset. An empty string is an explicit refusal, and the app then refuses the plaintext exporter in production. The configmap value also lands in the ConfigMap, so it also reaches the app when you point at an explicit plaintext endpoint.

A key in `streamingHub.extraEnvVars` or a non-empty `streamingHub.secrets.ALLOW_INSECURE_OTEL` in the chart's own Secret is the legacy route, and the chart then adds no entry of its own. The Secret counts only while nothing in the order above is set: a configmap, knob or global value, a refusal included, keeps the chart's entry, which wins over the Secret. With `useExistingSecret: true` the chart cannot see the Secret, so the container entry overrides any `ALLOW_INSECURE_OTEL` held there; set `streamingHub.configmap.ALLOW_INSECURE_OTEL` instead. This needs `lerian-common-helm` 2.7.0 or later, which the chart depends on.

## Access Manager client settings (`TRUSTED_PROXIES`, `AUTH_CACHE_TTL`)

From chart 2.4.0, `streamingHub.configmap` accepts `TRUSTED_PROXIES` and `AUTH_CACHE_TTL`, which tune how the hub calls the Access Manager. Neither has a chart default: the ConfigMap carries a key only when you set it, so an install that sets neither renders as before. Chart 2.3.x rejected both under `configmap`; the documented route was `streamingHub.extraEnvVars`. A key you already set there keeps working, and no migration is needed. You can move it to `configmap`; if you do, remove the old `extraEnvVars` entry, because container env wins over the ConfigMap and the old value stays in effect while the entry remains.

| Key | Default | What it does |
|-----|---------|--------------|
| `TRUSTED_PROXIES` | unset | Comma-separated CIDRs of the proxies in front of the hub, ingress included. Set it so the caller IP reaches the Access Manager: tenants and partners with an IP allowlist need it. Unset, the hub forwards no caller IP, so the Access Manager cannot check those tenant and partner IP allowlists against the real caller for traffic through the hub. When the hub reaches it over a private network, as with the chart default `PLUGIN_AUTH_ADDRESS` (an in-cluster Service), current Access Manager releases let the request through without that check: the allowlist is not enforced, with no error to the caller (the hub logs an error at boot when the key is unset). The exact outcome depends on the Access Manager release and on how the hub reaches it. Set it in every deployment. |
| `AUTH_CACHE_TTL` | unset | TTL of the authorization cache, as a Go duration (`10s`). Empty or `0` disables the cache. Above `0`, a suspension or a narrower scope can take up to the TTL to reach a pod. |

Write CIDRs, not bare addresses. With image `3.14.0` (the chart default), the hub refuses to start on a `TRUSTED_PROXIES` entry that is neither an IP address nor a CIDR, and on an `AUTH_CACHE_TTL` without a unit (`30` instead of `30s`). Some entries do not stop the hub: a bare address (for example `10.1.2.3`) or a range wider than `/8` (IPv4) or `/48` (IPv6) is dropped with an error log while the hub still starts. If every entry is dropped, the hub behaves as if the key were unset. Every address inside a listed range is trusted to set `X-Forwarded-For`, so list only your ingress and proxy ranges: listing the whole pod or node network lets any workload there choose the caller IP that tenant IP allowlists are checked against.

Setting either key changes the ConfigMap, so every Deployment rolls.

```yaml
streamingHub:
  configmap:
    TRUSTED_PROXIES: "10.20.30.0/24"  # example: only the ingress / load balancer range
    # AUTH_CACHE_TTL: "10s"           # unset or "0" disables the cache
```

## Postgres TLS and the CA bundle

The DSN decides whether the server certificate is verified; the chart only makes
the certificate authority available to verify it against. Set
`postgres.caBundle.enabled=true` and the bundle is projected read-only at

```
/etc/streaming-hub/postgres-ca/bundle.pem
```

in **all three roles** (`all` / `ingest` / `delivery`) **and** in the migrations
Job — `migrate/migrate` dials the same DSN, so it needs the same file. Point the
DSN's `sslrootcert` at that path (`sslmode=verify-full&sslrootcert=/etc/streaming-hub/postgres-ca/bundle.pem`).

Two mutually-exclusive sources, and enabling with neither fails the render on
purpose (a volume naming a ConfigMap that does not exist hangs every pod in
`ContainerCreating` with no useful message):

| Value | Behavior |
|-------|----------|
| `postgres.caBundle.pem` | The chart renders `<fullname>-postgres-ca` holding the PEM under the key `bundle.pem`. For AWS RDS this is the PUBLIC `global-bundle.pem`, which is why a ConfigMap — not a Secret — is the right home. |
| `postgres.caBundle.existingConfigMap` | An operator-managed ConfigMap is mounted instead. **Key contract:** it MUST carry `bundle.pem`; the volume pins that single key, so a ConfigMap keyed otherwise blocks pod creation with a clear kubelet event instead of booting the app with no certificate at the path. |

Setting both fails the render: the chart would build a ConfigMap from `pem` that
nothing ever mounts while every workload silently verified against the other one.

**With `existingConfigMap`, that ConfigMap has to exist BEFORE the sync starts.**
The migrations Job is a PreSync hook, so a ConfigMap the same Application creates
at wave 0 does not exist yet when the Job's pod is scheduled and the Job sits in
`ContainerCreating` until it times out. Create it outside the chart (the estate
does), or use `pem` and let the chart render the PreSync copy for you.

On the chart-managed (`pem`) path with `migrations.enabled=true`, a **PreSync copy**
of the ConfigMap (`<fullname>-migrations-postgres-ca`, sync-wave -5) is rendered
alongside it. The migrations Job is a PreSync hook at wave -1 and Helm applies
normal resources only after every pre-install hook has run, so the main-Sync
ConfigMap does not exist yet when the Job's pod is created — the same ordering
gap `migration-secret` closes for the DSN, with the same
`before-hook-creation`-only delete policy (a `hook-succeeded` policy would delete
it at the end of wave -5, before the Job at wave -1 mounts it).

---

## Rate limiting

> **Live from the 2.x line.** `appVersion 2.1.0` requires
> `STREAMING_HUB_REDIS_ADDRESS` and `RATE_LIMIT_ENABLED=true`: without either, every role refuses to start. The store
> has to be an instance **dedicated to the hub**, and nothing at boot checks
> that — point it at the tenant-manager's Redis and it just works, wrongly. See
> [Requirements of the 2.x line](#requirements-of-the-2x-line).
> (On `1.7.0` and earlier these keys were inert.)

The control plane rate-limits its HTTP API per tenant through the `lib-commons` limiter, backed by **Redis/Valkey**, which this chart does not provision. The chart renders the shared `lerian-common.rateLimit.env` keys; of those, the hub reads only `RATE_LIMIT_ENABLED`, `ALLOW_RATELIMIT_FAIL_OPEN` and `RATE_LIMIT_REDIS_TIMEOUT_MS`. The ConfigMap is shared by all roles, so the keys reach every pod.

**The connection** (`streamingHub.datastores.redis`, or `global.datastores.redis`
for the shared tier; `configmap.<KEY>` overrides either):

| Key | Mask field | Default | What it does |
|-----|-----------|---------|--------------|
| `STREAMING_HUB_REDIS_ADDRESS` | `host` | `""` | Full `host:port`. **Required:** every role refuses to start without it. |
| `STREAMING_HUB_REDIS_TLS` | `tls` | `"true"` | TLS to Redis. |
| `STREAMING_HUB_REDIS_CA_CERT` | `caCert` | `""` | Base64 PEM CA bundle. Empty trusts the container's system roots. |
| `STREAMING_HUB_REDIS_PASSWORD` | — (`secrets`) | `""` | AUTH password. Emit-when-set — leave empty for an instance that takes none. |

**The shared keys** (`streamingHub.rateLimit.<field>`; `configmap.<KEY>` overrides). The hub does not read `ALLOW_RATELIMIT_DISABLED` or the `*_MAX` / `*_WINDOW_SEC` keys. It sizes its limits from `STREAMING_HUB_PULL_RATE` (requests per second on `GET /v1/events`), `STREAMING_HUB_DASHBOARD_RATE` and `STREAMING_HUB_READ_RATE` (requests per minute; set these two through `extraEnvVars`):

| Key | Field | Default |
|-----|-------|---------|
| `RATE_LIMIT_ENABLED` | `enabled` | `"true"` |
| `ALLOW_RATELIMIT_DISABLED` | `allowDisabled` | `""` |
| `ALLOW_RATELIMIT_FAIL_OPEN` | `allowFailOpen` | `"true"` (chart sets it — see below) |
| `RATE_LIMIT_MAX` / `RATE_LIMIT_WINDOW_SEC` | `max` / `windowSec` | `500` / `60` |
| `AGGRESSIVE_RATE_LIMIT_MAX` / `..._WINDOW_SEC` | `aggressiveMax` / `aggressiveWindowSec` | `100` / `60` |
| `RELAXED_RATE_LIMIT_MAX` / `..._WINDOW_SEC` | `relaxedMax` / `relaxedWindowSec` | `1000` / `60` |
| `RATE_LIMIT_REDIS_TIMEOUT_MS` | `redisTimeoutMs` | `500` |

> **`ALLOW_RATELIMIT_FAIL_OPEN` is a security bypass, and `lib-commons` says so.**
> The library forbids fail-open by default and, when permitted, logs
> `security bypass active` for the life of the process. This chart sets
> `streamingHub.rateLimit.allowFailOpen: "true"` because the hub's intended
> posture is that a Redis **outage** degrades enforcement rather than taking the
> control plane down. Unset it for fail-closed, where an unreachable limiter
> refuses the request.

This Redis is **not** the multi-tenant registry, and the two must be **separate
instances**. `MULTI_TENANT_REDIS_*` points at the *tenant-manager's* Valkey, which
the hub subscribes to for tenant-lifecycle events; `STREAMING_HUB_REDIS_*` is the
hub's own rate-limiter store. Nothing at boot checks that they differ, so pointing
one at the other just works, wrongly. Enabling rate limiting does not turn on the
tenant-lifecycle bus, and vice versa.

`STREAMING_HUB_PULL_RATE` sets the pull limit: requests per second per tenant on `GET /v1/events`, counted in this Redis.
`STREAMING_HUB_PULL_BURST` was its burst half and is **retired on 2.x** — the
fixed window has no separate burst allowance, so the chart ships no default for it
and a stale value earns one WARN per boot.

---

## Top-level values

| Key | Default | Description |
|-----|---------|-------------|
| `streamingHub.mode` | `all` | Topology switch: `all` \| `split`. Schema-enforced enum. |
| `streamingHub.image.repository` | `ghcr.io/lerianstudio/streaming-hub` | Image repo. |
| `streamingHub.image.tag` | `"3.14.0"` | Empty falls back to `Chart.appVersion`. |
| `streamingHub.image.pullPolicy` | `IfNotPresent` | |
| `streamingHub.imagePullSecrets` | `[]` | Private registry pull secrets. |
| `streamingHub.service.type` | `ClusterIP` | Lerian convention (Ingress fronts external). |
| `streamingHub.service.port` | `8080` | Control-plane HTTP port. |
| `streamingHub.ingress.enabled` | `false` | Control-plane API ingress (opt-in per env). |
| `streamingHub.serviceAccount.create` | `true` | |
| `streamingHub.health.drainSeconds` / `shutdownSeconds` | `15` / `30` | Shutdown must stay below `35`. The grace period is derived: drain + shutdown + 10. |
| `streamingHub.dnsConfig` | `options: ndots 2, timeout 1` | Pod `dnsConfig` on every Deployment and the migrations Job: a lost DNS packet costs `timeout` seconds, not 5. `null` renders nothing. With an unreachable upstream resolver, an in-cluster name with 2 to 4 dots that is not a full FQDN (for example `redpanda.ns.svc`) can take up to 2 s to fall back to the search list; use the full `.svc.cluster.local` name or set `null`. |
| `streamingHub.securityContext` | nonroot 65532, drop ALL, RO rootfs, RuntimeDefault | Distroless:nonroot. |
| `streamingHub.useExistingSecret` | `false` | `true` = Vault/gitops path. |
| `streamingHub.existingSecretName` | `""` | Required when `useExistingSecret`. |
| `streamingHub.configmap` | `{}` | Non-sensitive env override hatch (defaults live in `templates/configmap.yaml`). `configmap.<KEY>` overrides an enumerated (allowlisted) key — the schema `propertyNames.enum` rejects a key outside the allowlist; use `extraEnvVars` to inject one that is not enumerated. See `README.params.md`. |
| `streamingHub.datastores` | `{}` | Dedicated datastore masks: `postgres` (host/port/user/name/ssl) and `redis` (host carries `host:port`, tls, caCert). `global.datastores.<type>` is the shared tier. |
| `streamingHub.rateLimit` | `{allowFailOpen: "true"}` | `lib-commons` rate-limit contract (10 keys) via `lerian-common.rateLimit.env`. See [Rate limiting](#rate-limiting). |
| `streamingHub.extraEnvVars` | `{}` | Per-Deployment env hatch (key → value map). Never credentials. |
| `streamingHub.secrets` | (all `""`) | Shared sensitive env. DSN always emitted; other empty values skipped. |
| `streamingHub.secrets.STREAMING_HUB_DASHBOARD_CURSOR_HMAC_KEY` | `""` | Dashboard cursor signing key, 32 bytes base64. Mandatory from `appVersion 2.x`; always emitted and pinned via `secretKeyRef`. |
| `streamingHub.secrets.LICENSE_KEY` | `""` | Lerian license key (lib-license-go, GLOBAL mode). Required unless `streamingHub.licenseFile.existingSecret` is set (file mode, image on lib-license-go v5); always emitted and pinned via `secretKeyRef`. See [License](#license-lib-license-go-global-mode). |
| `streamingHub.licenseFile.existingSecret` | `""` | Optional Secret with a signed licence file under the key `license`, mounted read-only as the directory `/etc/lerian/license`; sets `LICENSE_FILE_PATH`. Replaces `LICENSE_KEY`. File mode needs an image on lib-license-go v5. |
| `streamingHub.configmap.ORGANIZATION_IDS` | unset | Deprecated and ignored: accepted, never rendered. |
| `streamingHub.configmap.IS_DEVELOPMENT` | unset | Deprecated and ignored: accepted, never rendered. |
| `streamingHub.configmap.TRUSTED_PROXIES` | unset | Comma-separated CIDRs of the proxies in front of the hub. Needed for tenants and partners with an IP allowlist. Rendered only when set. See [Access Manager client settings](#access-manager-client-settings-trusted_proxies-auth_cache_ttl). |
| `streamingHub.configmap.AUTH_CACHE_TTL` | unset | Authorization cache TTL as a Go duration (e.g. `10s`). Empty or `0` disables the cache. Rendered only when set. |
| `streamingHub.secrets.STREAMING_HUB_REDIS_PASSWORD` | `""` | Rate-limiter Redis AUTH password. Emit-when-set; may stay empty. |
| `streamingHub.<role>.replicaCount` | `2` | Per role: `all` / `ingest` / `delivery`. |
| `streamingHub.<role>.poolMaxOpenConns` | all `25` / ingest `8` / delivery `16` | Postgres pool (connection-budget invariant). |
| `streamingHub.<role>.poolMaxIdleConns` | all `12` / ingest `4` / delivery `10` | |
| `streamingHub.<role>.autoscaling.enabled` | `false` | HPA per role (`autoscaling/v2`, CPU+memory). |
| `global.externalPostgresDefinitions.enabled` | `false` | Bootstrap Job for the hub's one DB/role (PreSync, sync-wave -10). |
| `streamingHub.migrations.enabled` | `false` | Out-of-band schema migration Job (PreSync, sync-wave -1). |
| `streamingHub.migrations.image.repository` | `ghcr.io/lerianstudio/streaming-hub-migrations` | Migrations image (`FROM migrate/migrate` + the hub's `migrations/`). |
| `streamingHub.migrations.image.tag` | `""` | Empty falls back to `streamingHub.image.tag` (any `@sha256:...` suffix stripped), then `Chart.appVersion`. |
| `streamingHub.migrations.image.digest` | `""` | Pin the migrations image by digest; wins over tag. An app digest is never inherited. |
| `streamingHub.migrations.useExistingSecret` | `false` | `true` = Job reads `STREAMING_HUB_POSTGRES_DSN` from `existingSecretName`. |
| `streamingHub.migrations.existingSecretName` | `""` | Required when `migrations.useExistingSecret`. Must already exist before the PreSync phase — not the main-Sync app Secret. |
| `streamingHub.migrations.backoffLimit` | `3` | Job retry cap. |
| `streamingHub.migrations.activeDeadlineSeconds` | `600` | Job wall-clock cap. |
| `streamingHub.migrations.ttlSecondsAfterFinished` | `600` | Finished-Job GC TTL. |
| `postgres.caBundle.enabled` | `false` | Project the Postgres server CA at `/etc/streaming-hub/postgres-ca/bundle.pem` in all three roles and the migrations Job. See [Postgres TLS and the CA bundle](#postgres-tls-and-the-ca-bundle). |
| `postgres.caBundle.pem` | `""` | The PEM itself; the chart renders the ConfigMap holding it. |
| `postgres.caBundle.existingConfigMap` | `""` | Mount an operator-managed ConfigMap instead. Must carry the key `bundle.pem`. |

See [`docs/TOPOLOGY.md`](docs/TOPOLOGY.md) for the role model in depth.
