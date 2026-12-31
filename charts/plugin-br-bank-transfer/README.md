# Plugin BR Bank Transfer Helm Chart

## Chart Contract

- Chart type: `single-service`
- Required secrets: `bankTransfer.secrets.JD_INCOMING_RAW_XML_ENCRYPTION_KEY` and `RECIPIENT_DETAILS_ENCRYPTION_KEY`; `LICENSE_KEY` (or a signed licence file via `bankTransfer.licenseFile.existingSecret`), which the chart does not check but newer app images refuse to boot without; JD and webhook fields are required when their non-sandbox features are enabled. The PostgreSQL, Valkey, and MongoDB passwords are **not** operator-provided with the bundled subcharts: each is auto-generated into its `<release>-{postgresql,valkey,mongodb}` Secret and read via `secretKeyRef`. The app is MongoDB-URI-only, so `MONGO_URI` is assembled on the deployment as `mongodb://<mongodb.auth.usernames[0]>:$(MONGO_PASSWORD)@<release>-mongodb…` where `MONGO_PASSWORD` is sourced from the subchart Secret (`mongodb-passwords`); with `bankTransfer.useExistingSecret=true` the chart assembles nothing and that Secret must carry a fully resolved `MONGO_URI` (no `$(MONGO_PASSWORD)` reference). For external PostgreSQL or Valkey, set `<subchart>.external=true` plus `<subchart>.auth.existingSecret`; with migrations on (the default), an external PostgreSQL also needs `bankTransfer.secrets.POSTGRES_PASSWORD` (or an existing Secret with that key) for the migrations Job. An external MongoDB takes `mongodb.external=true` plus, in single-tenant mode, `bankTransfer.secrets.MONGO_URI` (the render fails without it): either with the credential inline, or referencing `$(MONGO_PASSWORD)`, which `mongodb.auth.existingSecret` (key `mongodb-passwords`) or `bankTransfer.secrets.MONGO_PASSWORD` supplies. See `docs/helm-chart-standard.md` "Single-Source Infra Secrets".
- Streaming: required from application `4.0.0-beta.3`, see [Streaming](#streaming).
- Dependency notes: Uses local PostgreSQL, Valkey and MongoDB dependency charts unless external services are configured.
- Production overrides: Provide bank-transfer credentials through chart secrets or `bankTransfer.useExistingSecret`; override Midaz/CRM/Fees/JD endpoints, image tags, ingress, resources, and persistence.
- Source/license: Source is in `github.com/LerianStudio/helm`; license is Elastic License 2.0.

This Helm chart installs **Plugin BR Bank Transfer** for Midaz, a high-performance ledger.

---

## Install Plugin BR Bank Transfer Helm Chart

To install Plugin BR Bank Transfer using Helm, run the following command:

```console
$ helm install plugin-br-bank-transfer oci://registry-1.docker.io/lerianstudio/plugin-br-bank-transfer-helm --version <version> -n midaz-plugins --create-namespace
```

This will create a new namespace called `midaz-plugins` if it doesn't already exist and deploy the Plugin BR Bank Transfer Helm chart.

After installation, you can verify that the release was successful by listing the Helm releases in the `midaz-plugins` namespace:

```console
$ helm list -n midaz-plugins
```

---

## Upgrading

To upgrade the chart to a new version:

```console
$ helm upgrade plugin-br-bank-transfer oci://ghcr.io/lerianstudio/plugin-br-bank-transfer-helm --version <new-version> -n midaz-plugins
```

- Latest stable v1: chart `1.5.0`, application `1.2.1` — see
  [UPGRADE-1.5.md](docs/UPGRADE-1.5.md).
- Latest stable v2: chart `2.8.0`, application `3.2.0` — see
  [UPGRADE-2.8.md](docs/UPGRADE-2.8.md). Upgrading from v1 to v2 is covered by the mandatory
  [v1-to-v2 deployment how-to](docs/UPGRADE-2.0.md); that major upgrade forbids
  rolling old and new binaries together.
- Upgrading from v2 to v3 is covered by [UPGRADE-3.0.md](docs/UPGRADE-3.0.md).
- Before moving to application `4.0.0-beta.3` or later, follow [Streaming](#streaming).

---

## Uninstalling

To uninstall the chart:

```console
$ helm uninstall plugin-br-bank-transfer -n midaz-plugins
```

---

## Managed Cloud (`global.cloud`)

Point this chart at a managed-cloud environment (AWS/GCP/Azure) instead of the
bundled in-cluster Postgres/Redis with one knob:

```yaml
global:
  cloud: "aws"   # aws | gcp | azure — leave unset for the bundled dev topology
  datastores:
    postgres: { host: "my-rds.example.com", user: "bank_transfer" }
    redis: { host: "my-elasticache.example.com:6379" }
  env:
    name: "production"
  auth:
    host: "https://plugin-access-manager-auth.example:4000"

# Disable the bundled subcharts — the masks above point at your managed
# infra instead, so the in-cluster Postgres/Redis/MongoDB would otherwise
# still deploy unused alongside it.
postgresql:
  enabled: false
  external: true
valkey:
  enabled: false
  external: true
mongodb:
  enabled: false
  external: true
```

`global.cloud` sets the connection TOPOLOGY (TLS, SSL mode) for the masks
above; only the ENDPOINTS (host/port/user) still come from
`global.datastores` — a cloud preset can't know your RDS host. A native
`bankTransfer.configmap.<KEY>` always overrides any mask. `redis.host` is
`host:port` (no separate `redis.port` field).
MongoDB has no mask: an external MongoDB needs `bankTransfer.secrets.MONGO_URI`.

Copy `values-template.yaml` as your starting point — it documents every
`global.*` mask with a working example, including the required
`enabled: false` / `external: true` pair for each bundled subchart on a
managed-cloud install. `values.yaml` is the full power-user reference;
`values.schema.json` validates it.

---

## Pod Spreading (`global.scheduling.spread`)

The bank-transfer Deployment renders `topologySpreadConstraints` from the `lerian-common` spread
preset. The default is **soft** (`ScheduleAnyway`) across nodes, so replicas
are spread across nodes (e.g. spot nodes) whenever possible, but a pod is never
left `Pending` because of it.

Zone spreading is **off** by default (`zone: ""`). When scoring a soft spread, the
scheduler skips every node that lacks the `topology.kubernetes.io/zone` label, so on
clusters without zone labels (bare-metal, k3s) a zone constraint silently cancels the
node spread. Turn it on (`zone: ScheduleAnyway`) where every node carries zone labels
(EKS, GKE, AKS).

```yaml
global:
  scheduling:
    spread:
      enabled: true            # master switch
      hostname: ScheduleAnyway # kubernetes.io/hostname: ScheduleAnyway | DoNotSchedule | "" (off)
      zone: ""                 # topology.kubernetes.io/zone: same values (off by default)
      maxSkew: 1               # integer >= 1
      minDomains: 0            # DoNotSchedule constraints only; 0 = off
      nodeTaintsPolicy: ""     # Honor | Ignore | "" (Kubernetes default Ignore)
bankTransfer:
  spread: { hostname: DoNotSchedule }  # field-level override
  topologySpreadConstraints: []        # raw list; non-empty replaces the preset
```

On EKS + Karpenter use a hard node spread:

```yaml
global:
  scheduling:
    spread:
      hostname: DoNotSchedule
      zone: ScheduleAnyway
      maxSkew: 1
      minDomains: 2
      nodeTaintsPolicy: Honor
```

`minDomains: 2` is required with `DoNotSchedule`. Skew is measured only against nodes
that already exist, so on a single eligible node all replicas would otherwise share
it. With fewer than 2 nodes the extra replica stays `Pending` until Karpenter launches
another node. `nodeTaintsPolicy: Honor` stops tainted nodes (for example a node being
drained) from counting as domains.

Precedence: `bankTransfer.topologySpreadConstraints` (non-empty, wins entirely) >
`bankTransfer.spread.<field>` > `global.scheduling.spread.<field>` > off. Each preset
constraint selects only this Deployment's own pods (`labelSelector` = its
`spec.selector.matchLabels`) of the same ReplicaSet (`matchLabelKeys:
[pod-template-hash]`), so a rolling update is never blocked by the old ReplicaSet's
pods, even with `DoNotSchedule`. Requires Kubernetes >= 1.27 with the
`MatchLabelKeysInPodTopologySpread` feature gate enabled (beta, on by default). Use
`DoNotSchedule` only when the cluster can always provide enough distinct nodes/zones
for the replica count. Jobs are not spread.

**Upgrade note:** the preset is on by default, so upgrading to the chart version
that introduces it adds `topologySpreadConstraints` to the pod template and
triggers **one rolling restart** of the Deployment. No values change is required.
To keep the previous pod template exactly, set
`global.scheduling.spread.enabled: false`.

## Configuring Ingress for Different Controllers

The Plugin Bank Transfer Helm Chart optionally supports different Ingress Controllers for exposing services when necessary.

### NGINX Ingress Controller
To use the **NGINX Ingress Controller**, configure the `values.yaml` as follows:

```yaml
bankTransfer:
  ingress:
    enabled: true
    className: "nginx"
    annotations: {}
    hosts:
      - host: bank-transfer.example.com
        paths:
          - path: /
            pathType: Prefix
    tls:
      - secretName: bank-transfer-tls
        hosts:
          - bank-transfer.example.com
```

---

## Probes and health port

The `lerian-common.health` preset owns probes, ports, grace period, rollout strategy and PodDisruptionBudget; the render refuses probe, grace period and PDB value overrides, and `HEALTH_PORT` or `SHUTDOWN_*` in `bankTransfer.configmap`. The app serves `/health`, `/readyz` and `/metrics` on the internal port 8099, never through the Ingress.

Probes: startup and liveness `/health`, readiness `/readyz`, all on port 8099. See [UPGRADE-3.2](docs/UPGRADE-3.2.md) for the multi-tenant route, load balancer checks and rollback.

## Parameters

### Bank Transfer Service

| Parameter | Description | Default |
| --- | --- | --- |
| `bankTransfer.enabled` | Enable or disable the bank-transfer service | `true` |
| `bankTransfer.replicaCount` | Number of replicas for the deployment | `2` |
| `bankTransfer.image.repository` | Repository for the container image | `ghcr.io/lerianstudio/plugin-br-bank-transfer` |
| `bankTransfer.image.pullPolicy` | Image pull policy | `IfNotPresent` |
| `bankTransfer.image.tag` | Image tag used for deployment; the chart refuses tags below `3.6.0-beta.9`, the first image that serves the health port | `3.6.0-beta.9` |
| `bankTransfer.imagePullSecrets` | Secrets for pulling images from a private registry | `[]` |
| `bankTransfer.revisionHistoryLimit` | Old ReplicaSets to retain | `10` |
| `nameOverride` | Overrides the default generated name | `bank-transfer` |
| `fullnameOverride` | Overrides the full name generated by Helm | `""` |
| `bankTransfer.ingress.enabled` | Enable or disable ingress | `false` |
| `bankTransfer.ingress.className` | Ingress class name | `""` |
| `bankTransfer.ingress.annotations` | Additional ingress annotations | `{}` |
| `bankTransfer.ingress.hosts` | Ingress host configuration | See `values.yaml` |
| `bankTransfer.ingress.tls` | TLS configuration for ingress | `[]` |
| `bankTransfer.service.type` | Kubernetes service type | `ClusterIP` |
| `bankTransfer.service.port` | Service port | `4027` |
| `bankTransfer.health.shutdownSeconds` | SHUTDOWN_TIMEOUT, one total budget for the graceful stop; the grace period is derived (drain 15s + this + 10s). `health.drainSeconds` tunes the drain | `30` |
| `bankTransfer.podSecurityContext` | Pod security context | `{}` |
| `bankTransfer.securityContext` | Security context for the container | See `values.yaml` |
| `bankTransfer.pdb.enabled` | Enable or disable PodDisruptionBudget (`maxUnavailable: 1`, `AlwaysAllow`; the budget comes from the health preset) | `true` |
| `bankTransfer.resources` | CPU and memory limits for pods | See `values.yaml` |
| `bankTransfer.autoscaling.enabled` | Enable or disable horizontal pod autoscaling | `true` |
| `bankTransfer.autoscaling.minReplicas` | Minimum number of replicas (the health preset floors an unset value at 2) | `2` |
| `bankTransfer.autoscaling.maxReplicas` | Maximum number of replicas | `5` |
| `global.scheduling.spread` | Pod spreading preset (enabled / hostname / zone / maxSkew / minDomains / nodeTaintsPolicy), see [Pod Spreading](#pod-spreading-globalschedulingspread) | `{enabled: true, hostname: ScheduleAnyway, zone: "", maxSkew: 1, minDomains: 0, nodeTaintsPolicy: ""}` |
| `bankTransfer.spread` | Field-level override of `global.scheduling.spread` | `{}` |
| `bankTransfer.topologySpreadConstraints` | Raw topologySpreadConstraints; non-empty replaces the preset (an entry without `labelSelector` gets the selector labels) | `[]` |
| `bankTransfer.nodeSelector` | Node selector for scheduling pods | `{}` |
| `bankTransfer.tolerations` | Tolerations for scheduling on tainted nodes | `[]` |
| `bankTransfer.affinity` | Affinity rules for pod scheduling | `{}` |
| `bankTransfer.useExistingSecret` | Use an existing secret instead of creating a new one | `false` |
| `bankTransfer.existingSecretName` | The name of the existing secret to use | `""` |

### PostgreSQL Dependency

| Parameter | Description | Default |
| --- | --- | --- |
| `postgresql.enabled` | Enable the PostgreSQL dependency | `true` |
| `postgresql.external` | Use an external PostgreSQL instance | `false` |
| `postgresql.auth.postgresPassword` | PostgreSQL admin password. Leave empty to let the subchart auto-generate it into the `<release>-postgresql` Secret (read via `secretKeyRef`). | `""` |
| `postgresql.auth.username` | Application DB user | `bank_transfer` |
| `postgresql.auth.password` | Application DB password. Leave empty to let the subchart auto-generate it. | `""` |
| `postgresql.auth.database` | Application DB name | `bank_transfer` |

### Valkey (Redis-compatible) Dependency

| Parameter | Description | Default |
| --- | --- | --- |
| `valkey.enabled` | Enable the Valkey dependency | `true` |
| `valkey.architecture` | Valkey architecture | `standalone` |
| `valkey.auth.enabled` | Enable authentication | `true` |
| `valkey.auth.password` | Valkey password. Leave empty to let the subchart auto-generate it into the `<release>-valkey` Secret (read via `secretKeyRef`). | `""` |

### MongoDB Dependency

| Parameter | Description | Default |
| --- | --- | --- |
| `mongodb.enabled` | Enable the MongoDB dependency | `true` |
| `mongodb.auth.rootPassword` | MongoDB admin password. Leave empty to let the subchart auto-generate it into the `<release>-mongodb` Secret. | `""` |
| `mongodb.auth.usernames` | Application DB users | `["bank_transfer"]` |
| `mongodb.auth.passwords` | Application DB passwords. Leave empty to let the subchart auto-generate them (read via `secretKeyRef`, key `mongodb-passwords`). | `[""]` |
| `mongodb.auth.databases` | Application database, where the subchart creates `bank_transfer` and the authSource of the URI the chart assembles. Keep it equal to `bankTransfer.configmap.MONGO_DATABASE`. | `["plugin_br_bank_transfer"]` |

### RabbitMQ Dependency (Optional)

| Parameter | Description | Default |
| --- | --- | --- |
| `rabbitmq.enabled` | Enable the RabbitMQ dependency | `false` |
| `rabbitmq.authentication.user.value` | RabbitMQ username | `bank_transfer` |
| `rabbitmq.authentication.password.value` | RabbitMQ password (operator-provided). | `""` |
| `rabbitmq.authentication.erlangCookie.value` | RabbitMQ Erlang cookie (operator-provided; e.g. `openssl rand -base64 32`). Must be set when `rabbitmq.enabled=true`. | `""` |

> **IMPORTANT - Security Warning:**
> - The bundled dependencies (PostgreSQL, Valkey, MongoDB) are **NOT intended for production**
> - For the bundled PostgreSQL/Valkey/MongoDB the password is auto-generated by each Bitnami subchart into its own Secret and read by the app via `secretKeyRef` — operators do **not** supply these passwords. Pin them only by setting the `<dependency>.auth.*` values or `<dependency>.auth.existingSecret`.
> - The RabbitMQ password and Erlang cookie have **no default** and are operator-provided; set them when `rabbitmq.enabled=true`.
> - For production, use external/managed services and set `<dependency>.enabled=false` plus `<dependency>.external=true`
> - Use `useExistingSecret` / `<dependency>.auth.existingSecret` options to reference pre-created Kubernetes secrets for sensitive data

---

## Plaintext OTEL to the node-local collector (`ALLOW_INSECURE_OTEL`)

With telemetry on (`global.observability.enabled`) and no explicit endpoint, the pod ships telemetry to the collector on its own node at `http://$(HOST_IP):4317`, in plaintext. lib-observability refuses a plaintext exporter in production unless `ALLOW_INSECURE_OTEL` carries a reason, so the chart sets that variable on the container. The value resolves in this order:

1. `bankTransfer.configmap.ALLOW_INSECURE_OTEL`
2. `global.observability.allowInsecureOtel`, one value for the whole environment
3. the default reason, `node-local collector on the pod's own node`

`null` counts as unset. An empty string is an explicit refusal, and the app then refuses the plaintext exporter in production. The ConfigMap carries the configmap value, or else the global one, so the setting also reaches the app when the node-local collector is off and you point at an explicit plaintext endpoint.

A key in `bankTransfer.extraEnvVars` is the legacy route. It still works, and the chart then adds no entry of its own. With `useExistingSecret: true` the chart cannot see the Secret, so the container entry overrides any `ALLOW_INSECURE_OTEL` held there; set `bankTransfer.configmap.ALLOW_INSECURE_OTEL` instead. This needs `lerian-common-helm` 2.7.0 or later, which the chart depends on.

## Streaming

From application `4.0.0-beta.3` the app refuses to start without streaming, and the chart stops the render (`helm install`, `upgrade` or `template`) with a sentence naming the values to set. Older versions (every 3.x included), and tags that are not versions, are not stopped. A `STREAMING_*` key in `bankTransfer.configmap` or `bankTransfer.extraEnvVars` wins over `global.streaming`. From `4.0.0-beta.3` the chart reads the two alike, so a broker, switch or SASL setting in `extraEnvVars` gets the same checks as one in `configmap`. Older versions render as before: `extraEnvVars` are only added to the pod.

Before either mode: if `audit-trail` sets `AUDIT_CONSUMER_SOURCES`, add `plugin-br-bank-transfer` to it. Its consumer sends records of a product not listed there to the dead-letter topic.

**From 3.x to 4.x, in both modes, never as a rolling upgrade.** Transfers, received TEDs included, stop from the moment the 3.x pods do until the new pods are ready, so plan it outside the JD reading window:

- Before stopping anything, read the "Operator notes" of the version you are moving to, in `migrations/README.md` of the application repository (without access to it, ask Lerian support for them). They say what to do while the app is stopped and what to do once the new pods run. For `4.0.0-beta.22`, "Upgrading with usage limits from 4.0.0-beta.9 or earlier" and "Upgrading to 4.0.0: the automatic returns have new keys" are among them.
- Stop every 3.x pod: upgrade with the chart version you have installed and your current values, image tags included, plus `bankTransfer.autoscaling.enabled: false` and `bankTransfer.replicaCount: 0`, and wait until no pod of the app is left. If Helm 4 reports a conflict on the replica count (the autoscaler owns it), add `--force-conflicts`. Do not use `kubectl scale`: with autoscaling on (the default) the chart sets no replica count, so a later upgrade would not bring the pods back.
- While no pod is left, block client requests and retries on every path to the Service: callers inside the cluster, such as the Console, as well as the ingress or gateway. The Service sends traffic to the new pods as soon as they are ready, so the block must outlast the upgrade: use a control outside this release, or put the ingress restriction in the values of the upgrade. Deleting the live Ingress is not enough, because the upgrade creates it again. Keep a separate route for the operator's checks, and confirm that the block holds when the new pods become ready.
- Do what those notes ask for while the app is stopped. In multi-tenant, apply the new migrations through the Tenant Manager and confirm that every tenant is at the newest migration of that version. Apply the PostgreSQL entry of the module, by the name the migration status shows for it, with that migration as `targetVersion`, only for tenants below it: without it the apply stops at the last one the running version declared, and a lower target asks for a rollback. In single-tenant with `bankTransfer.migrations.enabled` (the default), the chart applies them during the next upgrade: if you pinned `bankTransfer.migrations.image`, move the pin to the target version or remove it (without a pin it follows the app tag), or the old runner applies nothing and the new pods do not become ready. With it off, apply them yourself before the next step.
- Upgrade to this chart and the new tag with your previous `autoscaling` and `replicaCount` values, then do what the notes ask for after it. Unblock client requests only when the checks they ask for before new transfers are done and, in single-tenant, the topics of step 2 below exist.

Single-tenant, in order:

1. Install the `audit-trail` chart with its consumer on. It creates the topic `lerian.streaming.audit.recorded`; confirm that the topic exists.
2. On a broker with permissions, give the app's Kafka user WRITE and DESCRIBE on that topic, on `lerian.streaming.plugin-br-bank-transfer` and on `lerian.streaming.plugin-br-bank-transfer.dlq`. The app creates the last two at startup if it may: give it CREATE on them, or create them yourself before step 4. If the app creates them, they exist only after the new pods start, and the app becomes ready even when that fails: confirm that both exist before you unblock client requests.
3. Set `global.streaming.enabled: true` and `global.streaming.brokers`. For TLS set `global.streaming.tlsEnabled: true`. For SASL set `global.streaming.saslMechanism` and `saslUsername`, and put the password in `bankTransfer.secrets.STREAMING_SASL_PASSWORD` (or under that key in your existing Secret).
4. Upgrade (from 3.x to 4.x, as above).

Multi-tenant, in order. Brokers and credentials come from the Tenant Manager, so set no broker:

1. Link each client to `audit-trail` in the Tenant Manager. Confirm that `audit-trail` runs in multi-tenant with its consumer on and that each client's audit database is migrated. Then read each client's module status: Kafka must show `provisioned: true` for `plugin-br-bank-transfer` (module `plugin-br-bank-transfer-api`) and for `audit-trail` (module `audit-trail`). The link alone does not prove it: a client provisioned while streaming was off may have only the database. Without the first, the app starts and sends nothing for that client; without the second, nothing reaches that client's audit trail. If either is missing, ask Lerian support before you go on.
2. Set `bankTransfer.extraEnvVars.STREAMING_TENANT_KAFKA: "true"`. 3.x versions from 3.7.0 need it to start with no broker set; `4.0.0-beta.3` and later ignore it. Versions before 3.7.0 do not start with streaming on and no broker set.
3. Set `global.streaming.enabled: true`. If the brokers use TLS (a private CA included), also set `bankTransfer.extraEnvVars.STREAMING_TLS_ENABLED: "true"`: it reaches every version, while `global.streaming.tlsEnabled` reaches a multi-tenant pod only from `4.0.0-beta.3`.
4. Upgrade (from 3.x to 4.x, as above). Keep `STREAMING_TENANT_KAFKA` until no 3.x version is a rollback target: without it a 3.x pod with no broker set does not start.

- **TLS:** `DEPLOYMENT_MODE=saas` needs TLS whenever streaming is on, 3.x included: `global.streaming.tlsEnabled: true`, or in multi-tenant before `4.0.0-beta.3` the variable of step 3. A private CA goes in `bankTransfer.secrets.STREAMING_TLS_CA_CERT`, or under that key in your existing Secret. The value is the base64 of the PEM file (`base64 -w0 ca.pem`); with TLS on, the app refuses a raw PEM. In a Secret manifest, put that output under `stringData`: Kubernetes decodes `data` once, and the pod would get the raw PEM.
- **Missing topic or grant:** the app still starts. Records wait in its database. A 3.x version gives up after at most 10 tries; from `4.0.0-beta.3`, with no 3.x pod left running, they are retried for 7 days. After that they stay there, marked `INVALID`, and are not sent.
- **Broker only in an existing Secret:** the chart cannot see it and stops the render, so set `global.streaming.brokers`. Set `tlsEnabled`, `saslMechanism` and `saslUsername` under `global.streaming` too: once a broker is in the values, the ConfigMap carries these keys and wins over the Secret. The password stays in the Secret. From `4.0.0-beta.3` this also holds for a broker set only in `bankTransfer.extraEnvVars`.
- **Rollback to 3.x:** going back from 4.x is not a tag change. The 3.x migration image may not know the newer database schema (from `4.0.0-beta.21` on, no 3.x does), and events still unpublished in the outbox need care. Talk to Lerian support before doing it.

---

## ConfigMap Environment Variables

Key environment variables configured via `bankTransfer.configmap`:

| Variable | Description | Default |
| --- | --- | --- |
| `ENVIRONMENT_NAME` | Environment name; `global.env.name` sets it env-wide. The chart also emits `ENV_NAME`, its deprecated alias, with the same value for app images that read only `ENV_NAME`. `configmap.ENV_NAME` is still honoured; setting both keys to different values fails the render. A blank, whitespace-only or null value at any level counts as unset | `production` |
| `SERVER_ADDRESS` | Server listen address | `:4027` |
| `POSTGRES_HOST` | PostgreSQL host | Dynamic based on release |
| `REDIS_HOST` | Redis/Valkey host | Dynamic based on release |
| `PLUGIN_AUTH_ENABLED` | Enable authentication | `true` |
| `AUTH_CACHE_TTL` | App v3.7.0+: lib-auth authorization decision cache, a Go duration (e.g. `30s`). Above 0 it caches ALLOW and DENY, so a partner suspended, narrowed or re-activated reaches the pod only after the TTL; rendered only when set | — (no cache) |
| `IDP_DECLARATION_ENABLED` | Publish the app's permission manifest to the Access Manager at boot (lib-auth `declaration.WireFromEnv`). Needs `IDP_HOST` and the `IDP_M2M_*` pair in `bankTransfer.secrets` (with `bankTransfer.useExistingSecret=true`, in that existing Secret). Resolved as `bankTransfer.configmap` > `bankTransfer.extraEnvVars` (legacy) > `global.idp.declarationEnabled`. `global.idp` is shared by every chart in the release that reads it (umbrella installs), so each of them needs its own `IDP_M2M_*` pair | `false` |
| `IDP_HOST` | Access Manager identity URL, e.g. `http://plugin-access-manager-identity.<namespace>.svc.cluster.local:4001`. Same precedence, with `global.idp.host`; rendered only when set | — |
| `JD_SANDBOX_MODE` | Enable JD sandbox mode (fake adapter) | `false` |
| `STREAMING_ENABLED` | Publish events and audit records; `global.streaming.enabled` sets it env-wide. **Required** `true` from app `4.0.0-beta.3`, see [Streaming](#streaming) | `false` |
| `STREAMING_BROKERS` | Broker list, normally `global.streaming.brokers`. **Required** single-tenant whenever streaming is on; multi-tenant sets none, see [Streaming](#streaming) for 3.x | — |
| `STREAMING_TLS_ENABLED` | TLS to the broker, normally `global.streaming.tlsEnabled`. **Required** `true` with `DEPLOYMENT_MODE=saas` whenever streaming is on, 3.x included | `false` |
| `MIDAZ_BASE_URL` | Midaz API base URL | **Required** |
| `MIDAZ_FEE_MODE` | Fee engine: `auto` (native on Midaz >= 4.1, legacy below), `legacy` (plugin-fees on `/v1`) or `native` (Midaz embedded fees on `/v2`) | `auto` |
| `MIDAZ_FEE_MODE_REFRESH` | How often `auto` re-reads the ledger version (positive Go duration) | `5m` |
| `CRM_BASE_URL` | CRM adapter base URL | **Required** |
| `FEES_BASE_URL` | Fees adapter base URL | **Required** |
| `JD_BASE_URL` | JD SPB SOAP API URL | **Required** (unless `JD_SANDBOX_MODE=true`) |
| `JD_LEGACY_CODE` | JD legacy code; `JD_USER_CODE`, `JD_PASSWORD`, `JD_PRIVATE_KEY_KEYINFO` and, in `local_pem` signing, `JD_PRIVATE_KEY_PEM` go in `bankTransfer.secrets`. The origin ISPB is the systemplane key `tenancy.ispb_organization_bindings`, not env | **Required** single-tenant (unless `JD_SANDBOX_MODE=true`) |
| `ANTIFRAUD_ALLOWED_PRIVATE_HOSTS` | App v3.7.0+: antifraud destination hosts (comma-separated) reachable over http or a private address, e.g. an in-cluster Flowker; from app v3.9.0-beta.2 the entry also approves the host as a destination. BYOC / Lerian operation only; leave unset on Lerian Cloud. Rendered only when set | — |
| `ANTIFRAUD_PARTNER_HOSTS` | App v3.9.0-beta.2+: approved antifraud route hosts (comma-separated). Rendered only when set | — |
| `ANTIFRAUD_PARTNER_TOKEN_URLS` | App v3.9.0-beta.2+: approved antifraud token URLs (comma-separated, exact match). Rendered only when set | — |
| `ANTIFRAUD_SECRETS_BACKEND` | App v3.7.0+: where the antifraud credentials live, `aws` or `vault`. No app default: unset means no backend, and an enabled antifraud flow denies with `INVALID_CONFIG`. The credentials are read from the secret manager only, never from env. Rendered only when set | — |
| `ORGANIZATION_IDS` | Organizations the licence is validated for (or set it under `bankTransfer.secrets`) | **Required** by newer app images, in every environment |
| `COURIER_ACCOUNT_CLAIMS_ENABLED` | App v3.2.0+: sweep that claims this engine's CRM accounts on the Courier. When `"true"`, single-tenant also needs `COURIER_BASE_URL`, the `COURIER_CLIENT_ID`/`COURIER_CLIENT_SECRET` pair and `ORGANIZATION_ID` (the render fails without the URL or the organization) | `false` |

The plugin sends a partner credential, a token minted with it, its signature and its headers only to destinations approved here.

| Env | Approves | Entry (comma-separated) |
|---|---|---|
| `ANTIFRAUD_PARTNER_HOSTS` | the host of a route's `endpoint` and `feedbackEndpoint` | `host` (a URL without an explicit port) or `host:port` |
| `ANTIFRAUD_PARTNER_TOKEN_URLS` | a route's `tokenUrl`, by exact match | absolute URL |
| `ANTIFRAUD_ALLOWED_PRIVATE_HOSTS` | the host of a route's `endpoint` and `feedbackEndpoint`, also exempt from https and the private-address check | host or IP |

- Empty approves nothing, and every flow that is on denies. The first app tag that reads `ANTIFRAUD_PARTNER_HOSTS` and `ANTIFRAUD_PARTNER_TOKEN_URLS` is v3.9.0-beta.2; an older app ignores both and does not check destinations.
- What stops the boot: a host entry with `=`, `*`, a path or a bad port (`ANTIFRAUD_ALLOWED_PRIVATE_HOSTS` takes no port at all); a token URL that is not http(s), has no host, carries userinfo or has a bad port.
- Whoever guards the credential store sets them, before the image that reads them (in Lerian Cloud, Lerian). List a host only if every route on it authenticates the caller. A host is never approved because a stored route names it.
- A route naming an unlisted destination is refused on save (HTTP 400 `validation_error`, naming the field and the host) and denies every call (`INVALID_CONFIG`); outcome reports queued for it are dropped.
- See [Antifraud partner](https://docs.lerian.studio/en/interfaces/ted-jd/ted-environment-variables#antifraud-partner).

Under `ENVIRONMENT_NAME=production` (the default) the app refuses to boot unless `PLUGIN_AUTH_ADDRESS` (with `PLUGIN_AUTH_ENABLED=true`, the default), `MIDAZ_BASE_URL`, `MIDAZ_TRANSACTION_URL`, `CRM_BASE_URL`, `FEES_BASE_URL` and `JD_BASE_URL` use `https://`. The chart's in-cluster `http://` defaults boot only outside production.

For a complete list, see `values.yaml`.

---

## Secrets

Key secrets configured via `bankTransfer.secrets`:

| Secret | Description |
| --- | --- |
| `POSTGRES_PASSWORD` | PostgreSQL password. With the bundled subchart it is auto-generated and read via `secretKeyRef`. Set it for an external PostgreSQL: the migrations Job reads it even with `postgresql.auth.existingSecret`, unless the migrations read an existing Secret (`bankTransfer.migrations.useExistingSecret` or `bankTransfer.useExistingSecret`). |
| `REDIS_PASSWORD` | Redis/Valkey password. With the bundled subchart it is auto-generated and read via `secretKeyRef`; set only for an external Valkey without `valkey.auth.existingSecret`. |
| `MONGO_PASSWORD` | MongoDB password for an external MongoDB without `mongodb.auth.existingSecret`, written only when `MONGO_URI` references `$(MONGO_PASSWORD)`. |
| `MONGO_URI` | MongoDB connection URI. Assembled by the chart for the bundled subchart, except with `bankTransfer.useExistingSecret=true`: that Secret must then carry it. **Required** for an external MongoDB in single-tenant mode (the app reads only `MONGO_URI`). Delivered from the Secret, or as a deployment env when it references `$(MONGO_PASSWORD)` (kubelet expands only those). With `bankTransfer.useExistingSecret=true` nothing is expanded: the Secret must hold the URI with the URL-encoded password in place. |
| `LICENSE_KEY` | Lerian licence key. **Required** by newer app images, in every environment, unless `bankTransfer.licenseFile.existingSecret` mounts a signed licence file. The chart does not check it. The migrations Job receives it too: from the app Secret with `bankTransfer.useExistingSecret`, else from the `<fullname>-license-hook` PreSync Secret (rendered only for a key given in values). |
| `JD_INCOMING_RAW_XML_ENCRYPTION_KEY` | Encryption key (hex-encoded 32-byte AES-256, 64 hex chars). **Required.** |
| `RECIPIENT_DETAILS_ENCRYPTION_KEY` | Encryption key (hex-encoded 32-byte AES-256, 64 hex chars). **Required.** |
| `IDP_M2M_CLIENT_ID` / `IDP_M2M_CLIENT_SECRET` | Access Manager client pair the app uses to publish its permission manifest (RI) at boot. Read only when `IDP_DECLARATION_ENABLED="true"` (see the ConfigMap table); with the flag on, the app refuses to boot without the pair. Each is rendered only when set. With `bankTransfer.useExistingSecret=true` the chart renders neither key: the existing Secret must carry both. |

---

## Development Mode

For local development/testing, you can disable authentication and use sandbox mode:

```yaml
bankTransfer:
  configmap:
    ENVIRONMENT_NAME: "development"
    PLUGIN_AUTH_ENABLED: "false"
    JD_SANDBOX_MODE: "true"  # Uses fake JD adapter (no real bank calls)
```

> **Note:** Newer app images never skip the licence: in every environment, development included, they refuse to boot without `bankTransfer.secrets.LICENSE_KEY` and `ORGANIZATION_IDS`.
>
> `bankTransfer.licenseFile.existingSecret` (a Secret holding the file under the key `license`; only that key is mounted) mounts a signed licence file at `/etc/lerian/license` on the app and the migrations runner and sets `LICENSE_FILE_PATH`; file mode needs an image on lib-license-go v5. The external-Postgres migrations Job (PreSync) mounts it too, so that Secret must exist before the sync.

---

## Support

For more information, see the [Lerian Studio Documentation](https://docs.lerian.studio/) or contact the maintainers.
