# plugin-br-payments-helm

## Chart Contract

- Chart type: `single-service`
- Required secrets: `app.secrets.LICENSE_KEY` in every environment (unless `app.licenseFile.existingSecret` mounts a signed licence file); `PROVIDER_CLIENT_ID`, `PROVIDER_CLIENT_SECRET`, `INTERNAL_API_KEY`, `CREDENTIAL_ENCRYPTION_KEY` and `BTG_WEBHOOK_HMAC_SECRET` (at least 32 characters) for the default production worker-enabled render; `CONSULT_AUDIT_HMAC_KEY` wherever the API is served (`SERVICE_TYPE` `both`, the default, or `api`); and `PLUGIN_AUTH_CLIENT_ID` / `PLUGIN_AUTH_CLIENT_SECRET` in single-tenant while `MIDAZ_AUTH_ENABLED` is `"true"` (the default); and `SANDBOX_FAKEBTG_ADMIN_KEY` (at least 32 characters) when `SANDBOX_SIMULATION_ENABLED` is `"true"` under `ENV_NAME=production`. The `PROVIDER_CLIENT_*` pair is required in **single-tenant only**; in multi-tenant it is resolved per tenant and must be left empty. With the bundled PostgreSQL subchart the database password is auto-generated and read via `secretKeyRef` — only supply `POSTGRES_PASSWORD` for an external Postgres without `postgresql.auth.existingSecret`. With the bundled Valkey subchart the app reads the subchart's Secret; in production set `valkey.auth.existingSecret` or `valkey.auth.password` (see [Valkey](#valkey)); only supply `app.secrets.REDIS_PASSWORD` for an external Valkey.
- Dependency notes: Uses local PostgreSQL and Valkey dependency charts unless external ones are configured.
- Production overrides: Provide provider and database credentials through chart secrets or an existing Secret where supported; override BTG/Midaz URLs, image tags, ingress, resources, and persistence.
- Source/license: Source is in `github.com/LerianStudio/helm`; license is Elastic License 2.0.

A Helm chart for [plugin-br-payments](https://docs.lerian.studio/en/interfaces/payments-btg/boleto-and-bill-payment) — Lerian Studio's plugin for Brazilian payment operations: boleto issuance, bill payments (bankslip, utilities, DARF), settlement via webhooks, and periodic reconciliation.

## TL;DR

```bash
helm install my-payments oci://ghcr.io/lerianstudio/plugin-br-payments-helm \
  --version <chart version> \
  --namespace midaz-plugins --create-namespace \
  -f values-prod.yaml
```

The default image is the stable `1.2.0` release. The health-port compatibility floor remains `1.2.0-beta.1`. Pin `app.image.tag` explicitly in production values.

## Prerequisites

- Kubernetes 1.27+
- Helm 3.10+
- Either:
  - the in-cluster PostgreSQL subchart (default, `postgresql.enabled=true`), or
  - an externally managed PostgreSQL 16+ instance.
- Either the in-cluster Valkey subchart (default, `valkey.enabled=true`) or an external Valkey or Redis that the app can log in to. App versions that rate limit through Valkey refuse to boot in production without `REDIS_HOST`.
- A reachable `plugin-auth` (lib-auth) deployment when `PLUGIN_AUTH_ENABLED=true`.
- A reachable Midaz onboarding/transaction stack.
- A configured Brazilian payment provider (BTG is the first supported adapter).
- Pull access to the application image `ghcr.io/lerianstudio/plugin-br-payments`, which is not public: list a registry Secret in `app.imagePullSecrets` (the control-plane migrations Job uses the same list).

## Architecture

The chart deploys **one Deployment, one process** (`/app` with `SERVICE_TYPE=both`):

- HTTP API (boletos, payments, DARF, webhooks, dashboards)
- Reconciliation worker (in-process goroutine, period: `RECONCILIATION_INTERVAL`)
- Outbox dispatcher (in-process goroutine, polls every `OUTBOX_DISPATCH_INTERVAL_SEC`)
- Webhook delivery (in-process)

There is **no separate worker Deployment** — all background work runs inside the API pod. The Dockerfile also ships a standalone `/worker` binary for split deployments, but the chart does not use it; the unified `SERVICE_TYPE=both` mode is the operational model agreed with the plugin team.

## Storage

- PostgreSQL holds all state. Idempotency stays in PostgreSQL, and async events use the **outbox pattern** with PostgreSQL (no message broker, ADR-002).
- Valkey holds only the rate limiter's counters (ADR-003 as amended), shared by every replica. See [Valkey](#valkey).

## Valkey

The API counts its rate limits in Valkey through the lib-commons limiter. The limiter is fail-closed: with Valkey unreachable a limited request is refused with 503, and the readiness check `valkey` fails, so the pod leaves the Service. Under `ENV_NAME=production` the app does not boot without `REDIS_HOST`.

The bundled subchart (`valkey.enabled=true`, the default) is the Bitnami `valkey` chart, the same one midaz and matcher use:

- `architecture: standalone`, no replicas and no persistence. Counters expire with their window, so a restart only resets them.
- `--maxmemory 256mb` with `--maxmemory-policy volatile-ttl`: every counter has a TTL, so when Valkey is full the counters closest to expiry go first. `noeviction` would refuse writes and every route would answer 503.
- No TLS inside the cluster. The app accepts plaintext because the chart sets `ALLOW_INSECURE_TLS` to `"true"` by default; with that turned off, set `app.configmap.ALLOW_INSECURE_REDIS: "true"` or enable TLS.
- Auth as the `default` user with a password, as in the other Lerian charts. The app leaves `REDIS_USER` unset and reads `REDIS_PASSWORD` through a `secretKeyRef` on the subchart's Secret (`<release>-valkey`, key `valkey-password`), the way it reads `POSTGRES_PASSWORD` from the postgresql subchart.

The password comes from, in order:

1. `valkey.auth.existingSecret`: a Secret you create, holding the password under `valkey.auth.existingSecretPasswordKey` (default `valkey-password`). The subchart and the app both read it. This is the recommended way in production.
2. `valkey.auth.password`: the subchart writes it into `<release>-valkey`.
3. Neither: the subchart generates a random password on the first install and keeps it on upgrade by reading it back from the cluster. A renderer without cluster access, such as Argo CD, generates a new one on every sync: the Valkey Secret changes and Valkey restarts with it, while the app pods keep the old one and the limiter answers 503 until they restart. So every environment Argo CD renders, not only production, sets 1 or 2.

In production (`global.env.name`, or `app.configmap.ENV_NAME`, set to `"production"`, the default when unset) the render fails unless 1 or 2 is set. `app.secrets.REDIS_PASSWORD` is refused with the bundled Valkey, since the app would not read it.

Rotating the password: the app reads `REDIS_PASSWORD` once, when the container starts. A changed `valkey.auth.password` rolls both Valkey and the app pods (the Deployment carries a `checksum/valkey-password` annotation). A Secret named in `valkey.auth.existingSecret` is outside the chart: after rotating it in place, restart both workloads, or the app keeps the old password and the limiter answers 503. The Valkey primary's name follows the subchart's fullname (`<release>-valkey-primary` by default; `valkey.nameOverride`, `valkey.fullnameOverride` and a release name that already contains `valkey` change it), so find the one this release rendered (the `name` label is `valkey`, or `valkey.nameOverride` when set) and restart it with the app Deployment:

```bash
kubectl -n <namespace> get deploy,statefulset -l app.kubernetes.io/instance=<release>,app.kubernetes.io/name=valkey,app.kubernetes.io/component=primary
kubectl -n <namespace> rollout restart <kind>/<that-name>
kubectl -n <namespace> rollout restart deployment/<app-deployment>
```

The subchart renders its Secret and Service in the release namespace, so the render fails when `namespaceOverride` moves the app elsewhere while Valkey is bundled.

External Valkey: set `valkey.enabled=false`, `app.configmap.REDIS_HOST` (`host:port`; a comma list is a cluster, and with `REDIS_MASTER_NAME` the list is the sentinels), `REDIS_USER` only when the server has a user for the app other than `default`, `REDIS_TLS` and `REDIS_CA_CERT` (base64 PEM, empty uses the system trust). `REDIS_HOST` and `REDIS_TLS` also resolve through the datastore masks: `datastores.redis.host` / `.tls` (this chart), `global.datastores.redis.host` / `.tls`, and `global.cloud` (`aws` and `azure` turn `REDIS_TLS` on).

One mode decides host, TLS and password. While Valkey is bundled, `REDIS_HOST` is always the bundled Service and `REDIS_TLS` is `"false"` unless `app.configmap.REDIS_TLS` sets it; the datastore masks and `global.cloud` apply only with `valkey.enabled=false`. The env-wide `global.datastores.redis` is ignored while Valkey is bundled, and an explicit `app.configmap.REDIS_HOST` or `datastores.redis.host` fails the render (set `valkey.enabled=false` to use that host). The password comes from `valkey.auth.existingSecret` (preferred), `app.secrets.REDIS_PASSWORD`, or the `app.useExistingSecret` Secret carrying `REDIS_PASSWORD`; `valkey.auth.password` is not read for an external Valkey. When a `REDIS_HOST` resolves, production fails the render without one of them.

## Required configuration

The chart **fails fast** on `helm install` if any of the following are missing:

| Field | Description |
|-------|-------------|
| `app.configmap.BTG_API_BASE_URL` | BTG API base URL. |
| `app.configmap.BTG_AUTH_URL` | BTG OAuth2 token URL. |
| `app.configmap.MIDAZ_LEDGER_URL` | Midaz Ledger service URL: one URL serves onboarding and transaction. Must be `https://` under `ENV_NAME=production` (the default). The former `MIDAZ_ONBOARDING_URL` / `MIDAZ_TRANSACTION_URL` pair is refused at render with the rename named. |
| `app.configmap.ORGANIZATION_IDS` | `"global"` or the comma-separated organization UUIDs the license covers. The app validates its license at startup in every environment. |
| `app.secrets.LICENSE_KEY` | License key. Required in every environment unless `app.licenseFile.existingSecret` is set. The control-plane migrations Job receives it too. |
| `app.licenseFile.existingSecret` | Optional Secret holding a signed licence file under the key `license`, mounted read-only as the directory `/etc/lerian/license` on the app and the control-plane migrations Job; sets `LICENSE_FILE_PATH`. Replaces `LICENSE_KEY`. The Secret must exist before the sync: the PreSync migrations Job mounts it. File mode needs an image on lib-license-go v5. |
| `app.secrets.PLUGIN_AUTH_CLIENT_ID` / `PLUGIN_AUTH_CLIENT_SECRET` | Access Manager client credentials of the Midaz client. Single-tenant, while `MIDAZ_AUTH_ENABLED` is `"true"` (the default). |
| `app.secrets.PROVIDER_CLIENT_ID` | Provider OAuth2 client ID. **Single-tenant only** — in multi-tenant it is resolved per tenant and must be left empty. Named for the role rather than the vendor; renamed from `BTG_CLIENT_ID`. |
| `app.secrets.PROVIDER_CLIENT_SECRET` | Provider OAuth2 client secret. Same conditionality as above; renamed from `BTG_CLIENT_SECRET`. |
| `app.secrets.INTERNAL_API_KEY` | At least 32 characters. Required when `SERVICE_TYPE` includes worker (default `both`). Generate with `openssl rand -hex 32`. |
| `app.secrets.CREDENTIAL_ENCRYPTION_KEY` | Base64-encoded AES-256 key. Required when `SERVICE_TYPE` includes worker, when multi-tenant serves the API, or when `ENV_NAME=production` (the default). Generate with `openssl rand -base64 32`. |
| `app.secrets.BTG_WEBHOOK_HMAC_SECRET` | HMAC-SHA256 secret of the provider webhook subscription. Required wherever the API is served (`SERVICE_TYPE` `both`, the default, or `api`) and on every pod when `ENV_NAME=production` (the default), in every tenancy mode; at least 32 characters whenever set. Generate with `openssl rand -hex 32`. |
| `app.secrets.CONSULT_AUDIT_HMAC_KEY` | HMAC key of the bill consult audit's line fingerprint (`line_fp`). Required when `SERVICE_TYPE` serves the API (`both`, the default, or `api`); the app refuses to boot without it. At least 32 characters, no leading or trailing whitespace; with `ENV_NAME=production` the app also refuses the published example placeholders. Generate with `openssl rand -hex 32` and, outside local, source it from the platform secret manager. Rotating it is a restart, but older `line_fp` values stop correlating (there is no `_PREVIOUS` key). Not checked at render when `app.useExistingSecret=true`. |
| `valkey.auth.existingSecret` / `valkey.auth.password` | Valkey password (the app logs in as the `default` user). Required when `ENV_NAME=production` (the default). Bundled Valkey: `existingSecret` or `password`. External Valkey with a `REDIS_HOST`: `existingSecret`, `app.secrets.REDIS_PASSWORD` or `app.useExistingSecret`; `valkey.auth.password` does not count there. Prefer `existingSecret`, holding the password under `valkey.auth.existingSecretPasswordKey` (default `valkey-password`). See [Valkey](#valkey). |

Secret keys are not checked at render with `app.useExistingSecret=true`; the Secret named by `app.existingSecretName` must carry them.

When `app.configmap.MULTI_TENANT_ENABLED=true`, the `PROVIDER_CLIENT_*` and `PLUGIN_AUTH_CLIENT_*` pairs above stop being required — the app resolves them per tenant — and the following are additionally required, with an external Postgres (`postgresql.enabled=false`) so the control-plane migrations Job can run:

| Field | Description |
|-------|-------------|
| `app.configmap.MULTI_TENANT_URL` | Tenant Manager service URL (or env-wide `global.multiTenant.url`). |
| `app.secrets.MULTI_TENANT_SERVICE_API_KEY` | Tenant Manager service API key. |
| `app.configmap.MULTI_TENANT_CREDENTIAL_SOURCE` | Must be `"vault"` — the only accepted value. The app fails closed at boot for any other value (empty, a typo, or the retired `"tenant_manager"` spelling). |
| `app.configmap.AWS_REGION` | Standard AWS SDK region variable, read directly by the AWS SDK when building the Secrets Manager client for the per-tenant integrations bundle. |
| `app.configmap.WEBHOOK_PUBLIC_BASE_URL` | Public base URL the connect flow composes each tenant's webhook URL from. Required where the API is served. |

> **Database password:** with the bundled PostgreSQL subchart (default), the password is auto-generated into the subchart's own Secret and read by the app via `secretKeyRef` — leave `app.secrets.POSTGRES_PASSWORD` empty. Only set it for an external Postgres that has no `postgresql.auth.existingSecret`.

## Upgrading to the Valkey rate limiter (breaking change)

This release adds a bundled Valkey (`valkey.enabled=true` by default) for the rate
limiter, and in production the render **fails** while no Valkey password is defined. An
existing production overlay therefore stops rendering on `helm upgrade`, whatever app
image it pins. The default also adds a Valkey Deployment, Service, Secret, NetworkPolicy
and PodDisruptionBudget to every existing release, in every environment, even where the
pinned app image does not use Valkey yet: decide per environment before the version bump.
Before upgrading, in your overlay, do one of these:

1. **Provide the password:** create a Secret holding it under `valkey-password` (or the key
   you set in `valkey.auth.existingSecretPasswordKey`) and set `valkey.auth.existingSecret`
   to its name. Deliver it the way you already deliver the PostgreSQL password; do not put
   it in plain text in the overlay.
2. **Defer Valkey:** while the app image you pin does not use Valkey yet, set
   `valkey.enabled=false` and leave `REDIS_HOST` and every Valkey password unset.
   Before moving to an image that counts its limits in Valkey, leave the deferral: set
   `valkey.enabled=true` again and provide the password as in step 1 (or point
   `REDIS_HOST` at an external Valkey, see [Valkey](#valkey)). In production that image
   refuses to boot without `REDIS_HOST`, so the render fails while a Valkey password is set
   with Valkey disabled and no `REDIS_HOST`.

For an external Valkey, see [Valkey](#valkey).

## Upgrading to the template-owned configuration

The ConfigMap and Secret no longer echo every key of `app.configmap` / `app.secrets`:
they render the application contract listed in [Configuration keys](#configuration-keys),
and the render **fails** on a key the application renamed or stopped reading, naming the fix.
Before upgrading, in your overlay:

1. **Rename** `BTG_CLIENT_ID` / `BTG_CLIENT_SECRET` to `PROVIDER_CLIENT_ID` /
   `PROVIDER_CLIENT_SECRET`, `BTG_WEBHOOK_SECRET` to `BTG_WEBHOOK_HMAC_SECRET`,
   `MIDAZ_ONBOARDING_URL` + `MIDAZ_TRANSACTION_URL` to one `MIDAZ_LEDGER_URL`, and the
   deprecated multi-tenant names (`MULTI_TENANCY_ENABLED`, `MULTI_TENANT_MANAGER_URL`,
   `MULTI_TENANT_CLIENT_TIMEOUT_SEC`, `MULTI_TENANT_CACHE_TTL_MINUTES` in minutes to
   `MULTI_TENANT_CACHE_TTL_SEC` in seconds, `MULTI_TENANT_CB_*`) to their canonical names.
2. **Remove** keys the application no longer reads: `OUTBOX_ENABLED`, `OUTBOX_TABLE_NAME`,
   `CIRCUIT_BREAKER_ENABLED`, `RATE_LIMIT_READ`, `RATE_LIMIT_WRITE`,
   `RECONCILIATION_LOOKBACK_HOURS`, `RECONCILIATION_MAX_PROVIDER_PAGES`,
   `EXAMPLE_STATUS_PROVIDER_MODE`.
3. **Drop the `null` workarounds** for `OUTBOX_PUBLISH_MAX_ATTEMPTS`,
   `OUTBOX_RETRY_WINDOW_SEC`, `OUTBOX_PROCESSING_TIMEOUT_SEC` and `RECONCILIATION_INTERVAL`:
   the chart no longer ships defaults for them, so the application applies its own. A
   `null` still works (it counts as unset).
4. **Multi-tenant**: `MULTI_TENANT_CREDENTIAL_SOURCE` defaults to `"vault"`, the only value
   the application accepts; `AWS_REGION` is required.
5. **Bill consult**: set `app.secrets.CONSULT_AUDIT_HMAC_KEY` (at least 32 characters,
   `openssl rand -hex 32`, from the platform secret manager) for `SERVICE_TYPE` `both` or
   `api`, or add it to the Secret named by `app.existingSecretName`. Without it the render
   fails, and the application would refuse to boot.
6. **HTTP edge**: `TRUSTED_PROXIES` is read by the application again (it is no longer
   refused at render). Set `app.configmap.TRUSTED_PROXIES` to the CIDRs of the proxies or
   load balancers in front of the service, comma separated (for example
   `"10.123.0.0/16,10.42.0.0/16"`). Only CIDR notation is accepted, and nothing broader
   than `/8` (IPv4) or `/48` (IPv6). It is the platform-wide variable: the auth library
   uses the same value for the client IP it sends to the Access Manager. Unset, the
   application warns at boot and uses the socket peer. `HTTP_RECEIVE_TIMEOUT_SEC` and
   `HTTP_IDLE_TIMEOUT_SEC` render only when set. The `HTTP_BODY_LIMIT_BYTES` chart
   default drops from `"104857600"` to `"4194304"` (4 MiB), which is also the
   application's ceiling: an overlay that sets a larger value is clamped to 4 MiB and
   logs a `SECURITY:` warning on every boot, so remove it or set it at or below 4 MiB.

Optionally move connection endpoints to the `global:` block (see `values-template.yaml`);
native `app.configmap.<KEY>` values keep working and win over it. Pods now roll on a
ConfigMap or Secret change (`checksum/*` annotations), so a `restartedAt` annotation bump
is no longer needed.

## Configuration keys

The ConfigMap and Secret are **template-owned**: they render exactly the keys below, and `values.schema.json` refuses any other key under
`app.configmap` / `app.secrets`. Set `app.configmap.<KEY>` to override a key; a key marked
*unset* is rendered only when you set it, so the application default applies otherwise. A
`null` counts as unset. Connection endpoints resolve through the lerian-common masks, native
key first: `app.configmap.<KEY>` > `datastores.*` > `global.datastores.*` > `global.cloud`
preset > chart default. `app.extraEnvVars` stays a verbatim escape hatch.

<details><summary><b>APPLICATION</b></summary>

| Key | Default |
|-----|---------|
| `ENV_NAME` | `global.env.name`, else `"production"` |
| `LOG_LEVEL` | `"info"` |
| `DEPLOYMENT_MODE` | `"byoc"` |
| `SERVICE_TYPE` | `"both"` |
| `ENABLED_PROVIDERS` | read only by app versions from 1.9.0; unset (app default: BTG only). Comma-separated providers this installation mounts; the binary carries `BTG` and `LERIAN`. `LERIAN` is the provider served by the collections module, and the app refuses it without that module |
| `SWAGGER_ENABLED` | `"false"` |
| `VERSION` | the image tag |
| `ALLOW_INSECURE_TLS` | `"true"` |

</details>

<details><summary><b>HTTP SERVER</b></summary>

| Key | Default |
|-----|---------|
| `SERVER_ADDRESS` | `"0.0.0.0:8080"` |
| `HTTP_BODY_LIMIT_BYTES` | `"4194304"` (4 MiB, also the application's ceiling: a larger value is clamped to 4 MiB and logs a `SECURITY:` warning on every boot) |
| `HTTP_READ_BUFFER_SIZE` | unset (app default) |
| `HTTP_RECEIVE_TIMEOUT_SEC` | unset (app default `30`) |
| `HTTP_IDLE_TIMEOUT_SEC` | unset (app default `120`) |
| `TRUSTED_PROXIES` | unset (app default: no proxy is trusted, `X-Forwarded-For` is ignored and the socket peer is used, with a warning at boot) |
| `INTERNAL_WORKER_URL` | `""` |

</details>

<details><summary><b>CORS</b></summary>

| Key | Default |
|-----|---------|
| `ACCESS_CONTROL_ALLOW_ORIGIN` | `""` (deny every browser origin) |
| `ACCESS_CONTROL_ALLOW_METHODS` | `"GET,POST,PUT,PATCH,DELETE,OPTIONS"` |
| `ACCESS_CONTROL_ALLOW_HEADERS` | `"Origin,Content-Type,Accept,Authorization,X-Request-ID"` |
| `ACCESS_CONTROL_EXPOSE_HEADERS` | `""` |
| `ACCESS_CONTROL_ALLOW_CREDENTIALS` | `"false"` |

</details>

<details><summary><b>RATE LIMITING</b></summary>

| Key | Default |
|-----|---------|
| `RATE_LIMIT_ENABLED` | `"true"` |
| `RATE_LIMIT_MAX` | `"500"` |
| `RATE_LIMIT_WINDOW_SEC` | `"60"` |
| `AGGRESSIVE_RATE_LIMIT_MAX` | `"100"` |
| `AGGRESSIVE_RATE_LIMIT_WINDOW_SEC` | `"60"` |
| `RELAXED_RATE_LIMIT_MAX` | `"1000"` |
| `RELAXED_RATE_LIMIT_WINDOW_SEC` | `"60"` |
| `CONSULT_RATE_LIMIT_MAX` | unset (app default `100`) |
| `CONSULT_RATE_LIMIT_WINDOW_SEC` | unset (app default `60`) |
| `CNAB_RETURN_DOWNLOAD_RATE_LIMIT_MAX` | read only by app versions from 1.7.0; unset (app default `60` downloads of a CNAB return file per tenant per window; zero or negative stops the boot) |
| `CNAB_RETURN_DOWNLOAD_RATE_LIMIT_WINDOW_SEC` | read only by app versions from 1.7.0; unset (app default `60`; zero or negative stops the boot) |

`CONSULT_RATE_LIMIT_*` is the bill consult route's own in-process limit per (tenantId, sub). It is not the `AGGRESSIVE_*` tier, and `RATE_LIMIT_ENABLED` does not turn it off.

</details>

<details><summary><b>VALKEY</b></summary>

Read by the app versions that rate limit through Valkey; earlier versions ignore them.

| Key | Default |
|-----|---------|
| `REDIS_HOST` | `global.datastores.redis.host` when set, else the bundled Valkey's Service (`<release>-valkey-primary.<namespace>.svc.cluster.local:6379`); unset with `valkey.enabled=false` and no mask |
| `REDIS_USER` | unset: the app logs in as the `default` user; set it only for an external Valkey with a user of its own |
| `REDIS_PASSWORD` | `secretKeyRef` on `valkey.auth.existingSecret` (key `valkey.auth.existingSecretPasswordKey`) when set, else on the bundled subchart's `<release>-valkey` (key `valkey-password`); with an external Valkey and no existingSecret, the `app.secrets` key |
| `REDIS_TLS` | `global.datastores.redis.tls`, else the `global.cloud` preset (`"true"` on `aws` / `azure`), else `"false"` |
| `REDIS_CA_CERT` | unset (base64 PEM; empty uses the system trust) |
| `REDIS_MASTER_NAME` | unset (sentinel when set) |
| `REDIS_DB` | unset (app default `0`) |
| `REDIS_PROTOCOL` | unset (app default `3`) |
| `REDIS_POOL_SIZE` | unset (app default `10`) |
| `REDIS_MIN_IDLE_CONNS` | unset (app default `2`) |
| `REDIS_POOL_TIMEOUT` | unset (app default `2`, seconds) |
| `REDIS_READ_TIMEOUT` | unset (app default `3`, seconds) |
| `REDIS_WRITE_TIMEOUT` | unset (app default `3`, seconds) |
| `REDIS_DIAL_TIMEOUT` | unset (app default `5`, seconds) |
| `REDIS_MAX_RETRIES` | unset (app default `3`) |
| `RATE_LIMIT_REDIS_TIMEOUT_MS` | unset (app default `500`; past it the request is refused with 503) |
| `ALLOW_INSECURE_REDIS` | unset (plaintext Valkey is already accepted while `ALLOW_INSECURE_TLS` is `"true"`) |

</details>

<details><summary><b>MULTI-TENANCY</b></summary>

| Key | Default |
|-----|---------|
| `MULTI_TENANT_ENABLED` | `global.multiTenant.enabled`, else unset |
| `MULTI_TENANT_URL` | `global.multiTenant.url`, else `""` |
| `MULTI_TENANT_SERVICE_NAME` | `"plugin-br-payments"` |
| `MULTI_TENANT_POSTGRES_MODULE` | `""` |
| `MULTI_TENANT_COLLECTIONS_POSTGRES_MODULE` | unset (no app default; read only by app versions from 1.5.0). Names the Tenant Manager module that carries each tenant's collections database and turns the collections module on in multi-tenant; it must differ from `MULTI_TENANT_POSTGRES_MODULE` or the app refuses to boot. Set `MULTI_TENANT_POSTGRES_MODULE` too wherever the collections run |
| `MULTI_TENANT_ALLOW_INSECURE_HTTP` | `"false"` |
| `MULTI_TENANT_TIMEOUT` | `"10"` |
| `MULTI_TENANT_CACHE_TTL_SEC` | `"3600"` |
| `MULTI_TENANT_CIRCUIT_BREAKER_THRESHOLD` | `"5"` |
| `MULTI_TENANT_CIRCUIT_BREAKER_TIMEOUT_SEC` | `"30"` |
| `MULTI_TENANT_MAX_TENANT_POOLS` | `"100"` |
| `MULTI_TENANT_CREDENTIAL_SOURCE` | `"vault"` |
| `MULTI_TENANT_DISCOVERY_INTERVAL_SEC` | unset (app default) |
| `MULTI_TENANT_IDLE_TIMEOUT_SEC` | unset (app default) |
| `AWS_REGION` | unset (app default) |

</details>

<details><summary><b>POSTGRESQL</b></summary>

| Key | Default |
|-----|---------|
| `POSTGRES_HOST` | `datastores` / `global.datastores` `postgres.host`, else the bundled subchart |
| `POSTGRES_PORT` | `postgres.port` mask, else `"5432"` |
| `POSTGRES_USER` | `postgres.user` mask, else `"plugin_br_payments"` |
| `POSTGRES_DB` | `postgres.name` mask, else `"plugin_br_payments"` |
| `POSTGRES_SSLMODE` | `postgres.ssl` mask, else `"require"` |
| `POSTGRES_MAX_IDLE_CONNS` | `"15"` |
| `POSTGRES_MAX_OPEN_CONNS` | `"25"` |
| `POSTGRES_CONN_MAX_LIFETIME_MINS` | `"30"` |
| `POSTGRES_CONN_MAX_IDLE_TIME_MINS` | `"5"` |
| `POSTGRES_CONNECT_TIMEOUT_SEC` | `"10"` |
| `POSTGRES_REPLICA_HOST` | `postgres.replicaHost` mask, else unset |
| `POSTGRES_REPLICA_PORT` | unset (app default) |
| `POSTGRES_REPLICA_USER` | unset (app default) |
| `POSTGRES_REPLICA_DB` | unset (app default) |
| `POSTGRES_REPLICA_SSLMODE` | unset (app default) |
| `INFRA_CONNECT_TIMEOUT_SEC` | `"30"` |
| `MIGRATION_TIMEOUT_SEC` | `"300"` |
| `MIGRATION_LOCK_TIMEOUT_MS` | `"10000"` |
| `DB_METRICS_INTERVAL_SEC` | `"15"` |
| `IDEMPOTENCY_RECORD_TTL_HOURS` | `"48"` |

</details>

<details><summary><b>COLLECTIONS (Gestão de Cobrança)</b></summary>

Read only by app versions from 1.5.0. The module ships off: with neither `MULTI_TENANT_COLLECTIONS_POSTGRES_MODULE` nor `COLLECTIONS_POSTGRES_HOST` set, the app reads none of these keys. With the module on, a value outside its bounds stops the boot. `COLLECTIONS_POSTGRES_PASSWORD`, `COLLECTIONS_PCR_CLIENT_ID`, `COLLECTIONS_PCR_CLIENT_SECRET`, `COLLECTIONS_SILOC_CLIENT_ID`, `COLLECTIONS_SILOC_CLIENT_SECRET` and `COLLECTIONS_CURSOR_HMAC_KEY` are `app.secrets` keys: the cursor HMAC key (standard base64 of exactly 32 bytes) is required once the module is on, and the PCR and SILOC client credentials are single-tenant only, set both or neither (the SILOC pair from app 1.7.0).

| Key | Default |
|-----|---------|
| `COLLECTIONS_POSTGRES_HOST` | unset (no app default). Turns the collections module on in single-tenant; the app then refuses to boot without `COLLECTIONS_POSTGRES_USER` and `COLLECTIONS_POSTGRES_DB`, or when host:port/database is the main `POSTGRES_*` database. In production it also needs `COLLECTIONS_POSTGRES_PASSWORD` and an sslmode of `require`, `verify-ca` or `verify-full` |
| `COLLECTIONS_POSTGRES_PORT` | unset (app default `5432`) |
| `COLLECTIONS_POSTGRES_USER` | unset (no app default; required with `COLLECTIONS_POSTGRES_HOST`) |
| `COLLECTIONS_POSTGRES_DB` | unset (app default `plugin-br-payments-collections`) |
| `COLLECTIONS_POSTGRES_SSLMODE` | unset (app default `disable`; production and `DEPLOYMENT_MODE=saas` require `require`, `verify-ca` or `verify-full`) |
| `COLLECTIONS_POSTGRES_MAX_OPEN_CONNS` | unset (app default `10`; in multi-tenant, the pool limit of each tenant's collections database) |
| `COLLECTIONS_POSTGRES_MAX_IDLE_CONNS` | unset (app default `5`; in multi-tenant, the pool limit of each tenant's collections database) |
| `COLLECTIONS_COMMAND_RESEND_INTERVAL_SEC` | unset (app default `10`, bounds 1–3600) |
| `COLLECTIONS_COMMAND_PROCESSING_TIMEOUT_SEC` | unset (app default `300`, bounds 180–3600) |
| `COLLECTIONS_COMMAND_DISPATCH_CONCURRENCY` | unset (app default `4`, bounds 1–64) |
| `COLLECTIONS_SUBSCRIPTION_CHECK_INTERVAL_SEC` | unset (app default `300`, bounds 60–3600) |
| `COLLECTIONS_NOTICE_APPLY_INTERVAL_SEC` | unset (app default `5`, bounds 1–300) |
| `COLLECTIONS_BENEFICIARY_POLL_INTERVAL_SEC` | unset (app default `30`, bounds 5–3600) |
| `COLLECTIONS_AGREEMENT_BRANCH_SWEEP_INTERVAL_SEC` | unset (app default `3600`, bounds 60–86400) |
| `COLLECTIONS_INVENTORY_INTERVAL_SEC` | unset (app default `900`, bounds 60–86400) |
| `COLLECTIONS_ENABLEMENT_ITEM_INTERVAL_SEC` | unset (app default `5`, bounds 1–300) |
| `COLLECTIONS_TITLE_FACT_DISPATCH_INTERVAL_SEC` | unset (app default `5`, bounds 1–300) |
| `COLLECTIONS_PAYER_FACT_DISPATCH_INTERVAL_SEC` | read only by app versions from 1.8.0; unset (app default `5`) |
| `ELECTRONIC_PAYER_CONSENT_WINDOW` | read only by app versions from 1.8.0; unset (app default `24h`) |
| `COLLECTIONS_TITLE_OUTCOME_POLL_INTERVAL_SEC` | unset (app default `30`, bounds 5–3600) |
| `COLLECTIONS_CALENDAR_SYNC_INTERVAL_SEC` | read only by app versions from 1.7.0; unset (app default `3600`, bounds 60–86400) |
| `COLLECTIONS_OVERDUE_SWEEP_INTERVAL_SEC` | read only by app versions from 1.7.0; unset (app default `3600`, bounds 60–86400) |
| `COLLECTIONS_NOTICE_ASSOCIATION_INTERVAL_SEC` | read only by app versions from 1.7.0; unset (app default `60`, bounds 10–3600) |
| `COLLECTIONS_SETTLEMENT_FOLLOW_UP_INTERVAL_SEC` | read only by app versions from 1.7.0; unset (app default `300`, bounds 30–86400) |
| `COLLECTIONS_CREDIT_RELEASE_INTERVAL_SEC` | read only by app versions from 1.7.0; unset (app default `60`, bounds 10–900) |
| `COLLECTIONS_CREDIT_CONVERGENCE_INTERVAL_SEC` | read only by app versions from 1.7.0; unset (app default `30`, bounds 5–900) |
| `COLLECTIONS_ACCOUNT_SWEEP_INTERVAL_SEC` | read only by app versions from 1.7.0; unset (app default `3600`, bounds 60–86400) |
| `COLLECTIONS_MAINTENANCE_CONFERENCE_INTERVAL_SEC` | read only by app versions from 1.7.0; unset (app default `60`, bounds 10–3600) |
| `COLLECTIONS_QUEUE_WATCH_INTERVAL_SEC` | read only by app versions from 1.7.0; unset (app default `300`, bounds 10–3600) |
| `COLLECTIONS_RECEIVER_OUTCOME_DISPATCH_INTERVAL_SEC` | read only by app versions from 1.7.0; unset (app default `5`, bounds 1–300) |
| `COLLECTIONS_TECHNICAL_PURGE_INTERVAL_SEC` | read only by app versions from 1.7.0; unset (app default `3600`, bounds 300–86400) |
| `COLLECTIONS_SILOC_BASE_URL` | read only by app versions from 1.7.0; unset (no app default). Single-tenant only: the SILOC the business-day calendar is read from, an http or https `scheme://host[:port]` with no path; with authentication on, plain http only on loopback unless `MIDAZ_ALLOW_INSECURE_HTTP` is on. Unset still boots, and every calendar read answers that the SILOC is not configured. In multi-tenant the address comes from the tenant's `br-siloc` credential in the Tenant Manager |
| `COLLECTIONS_PCR_RAIL_BUNDLE_ENABLED` | read only by app versions from 1.9.0; unset (app default `"false"`; `"true"`/`"false"`; multi-tenant with `PLUGIN_AUTH_ENABLED` only: on, the collections PCR bearer is minted at the Access Manager of the tenant's br-sfn installation, from the Tenant Manager external credential `br-sfn`) |
| `COLLECTIONS_RECEIVER_PAYMENT_ENABLED` | read only by app versions from 1.9.0, and only when `LERIAN` is in `ENABLED_PROVIDERS`; unset (app default `"false"`; `"true"`/`"false"`; on, the LERIAN provider declares the bill-payment operation, so a tenant's BANKSLIP payment route may name LERIAN and the collections module pays a boleto as Recebedora at the PCR; off, a payment route to LERIAN is refused with 422 PBP-0702) |
| `COLLECTIONS_ELECTRONIC_PAYER_ENABLED` | read only by app versions from 1.9.0, and only when `LERIAN` is in `ENABLED_PROVIDERS`; unset (app default `"false"`; `"true"`/`"false"`; on, the LERIAN provider declares the electronic payer (DDA payer) operation; off, a new electronic payer route to LERIAN is refused with 422 PBP-0702) |
| `COLLECTIONS_DISABLED` | unset (app default `"false"`; single-tenant only: `"true"` refuses new issuances with 422 PBP-0833 while what was already issued keeps closing) |

</details>

<details><summary><b>OUTBOX</b></summary>

| Key | Default |
|-----|---------|
| `OUTBOX_DISPATCH_INTERVAL_SEC` | `"2"` |
| `OUTBOX_BATCH_SIZE` | `"50"` |
| `OUTBOX_PUBLISH_BACKOFF_MS` | `"200"` |
| `OUTBOX_MAX_DISPATCH_ATTEMPTS` | `"10"` |
| `OUTBOX_MAX_FAILED_PER_BATCH` | `"25"` |
| `OUTBOX_INCLUDE_TENANT_METRICS` | `"false"` |
| `OUTBOX_ALLOW_EMPTY_TENANT` | `"true"` |
| `OUTBOX_PRIORITY_EVENT_TYPES` | unset (app default) |
| `OUTBOX_PUBLISH_MAX_ATTEMPTS` | unset (app default) |
| `OUTBOX_RETRY_WINDOW_SEC` | unset (app default) |
| `OUTBOX_PROCESSING_TIMEOUT_SEC` | unset (app default) |

</details>

<details><summary><b>STREAMING HUB (lib-streaming)</b></summary>

Read only by app versions from 1.9.0. The app publishes its business events to the Streaming Hub through the outbox. `STREAMING_ENABLED` is off by default, and while it is off the app reads none of the other keys. With it on, the app refuses to boot when `STREAMING_CLOUDEVENTS_SOURCE` is not `plugin-br-payments`, when `STREAMING_DATASCHEMA_BASE_URL` is not a bare http(s) origin, when `STREAMING_BROKERS` is empty, or when `OUTBOX_PUBLISH_MAX_ATTEMPTS` x `STREAMING_RECORD_DELIVERY_TIMEOUT_S` plus the publish backoff does not fit under `OUTBOX_PROCESSING_TIMEOUT_SEC`. With `PLUGIN_AUTH_ENABLED` on, it also needs `AUTH_M2M_INVERSION_ENABLED` and `AUTH_M2M_PRODUCT_FORWARD_ENABLED` set to `"true"`. `STREAMING_SASL_USERNAME`, `STREAMING_SASL_PASSWORD` and `STREAMING_TLS_CA_CERT` are `app.secrets` keys.

| Key | Default |
|-----|---------|
| `STREAMING_ENABLED` | unset (app default `"false"`) |
| `STREAMING_HEALTH_CHECK_TIMEOUT` | unset (app default `2s`); bound of one broker probe of the readiness check |
| `STREAMING_DATASCHEMA_BASE_URL` | unset; required when enabled. The origin this deployment serves its event schemas under; `https` under `DEPLOYMENT_MODE=saas` |
| `STREAMING_BROKERS` | unset; required when enabled. The broker bootstrap list |
| `STREAMING_CLOUDEVENTS_SOURCE` | unset; must be `plugin-br-payments` when enabled |
| `STREAMING_CLIENT_ID` | unset (lib-streaming default) |
| `STREAMING_TOPIC_AUTO_PROVISION` | unset (lib-streaming default `true`); `"false"` when topics come from IaC |
| `STREAMING_TOPIC_PARTITIONS` | unset (lib-streaming default `-1`, the broker's `num.partitions`) |
| `STREAMING_TOPIC_REPLICATION_FACTOR` | unset (lib-streaming default `-1`, the broker's `default.replication.factor`) |
| `STREAMING_TLS_ENABLED` | unset (lib-streaming default `false`); required `"true"` under `DEPLOYMENT_MODE=saas` |
| `STREAMING_SASL_MECHANISM` | unset (no SASL); `PLAIN`, `SCRAM-SHA-256` or `SCRAM-SHA-512` |
| `STREAMING_SASL_ALLOW_PLAINTEXT` | unset (lib-streaming default `false`); SASL without TLS, local brokers only |
| `STREAMING_RECORD_DELIVERY_TIMEOUT_S` | unset (lib-streaming default `30`); the app's docs recommend `"5"` |
| `STREAMING_CLOSE_TIMEOUT_S` | unset (lib-streaming default `30`); the app's docs recommend `"5"` |
| `STREAMING_BATCH_LINGER_MS` | unset (lib-streaming default `5`) |
| `STREAMING_BATCH_MAX_BYTES` | unset (lib-streaming default `1048576`) |
| `STREAMING_MAX_BUFFERED_RECORDS` | unset (lib-streaming default `10000`) |
| `STREAMING_RECORD_RETRIES` | unset (lib-streaming default `10`) |
| `STREAMING_COMPRESSION` | unset (lib-streaming default `lz4`) |
| `STREAMING_REQUIRED_ACKS` | unset (lib-streaming default `all`) |
| `STREAMING_CB_FAILURE_RATIO` | unset (lib-streaming default `0.5`) |
| `STREAMING_CB_MIN_REQUESTS` | unset (lib-streaming default `10`) |
| `STREAMING_CB_TIMEOUT_S` | unset (lib-streaming default `30`) |
| `STREAMING_EVENT_POLICIES` | unset (no per-event delivery policy override) |

Read only by app versions from 1.9.0-beta.16. `WEBHOOK_INGRESS_ROUTE_KEY` and `WEBHOOK_INGRESS_ROUTE_KEY_PREVIOUS` are `app.secrets` keys (both optional): the HMAC key of the Streaming Hub ingress route token, and the previous key during a rotation. Each is rendered only when set.

</details>

<details><summary><b>AUTHENTICATION (plugin-access-manager)</b></summary>

| Key | Default |
|-----|---------|
| `PLUGIN_AUTH_ENABLED` | `global.auth.enabled`, else `"true"` |
| `PLUGIN_AUTH_ADDRESS` | `global.auth.host`, else the in-cluster plugin-access-manager |
| `PLUGIN_AUTH_HOST` | unset (lib-auth falls back to `PLUGIN_AUTH_ADDRESS`, with a warning) |
| `AUTH_M2M_INVERSION_ENABLED` | unset (lib-auth default `false`) |
| `AUTH_M2M_PRODUCT_FORWARD_ENABLED` | unset (lib-auth default `false`); with the key above, M2M callers are authorized on the responsibility-inversion (RI) path |
| `IDP_DECLARATION_ENABLED` | unset (off). When `"true"`, the app publishes its permission manifest to identity at boot and refuses to boot without `IDP_HOST` and the `IDP_M2M_CLIENT_ID` / `IDP_M2M_CLIENT_SECRET` secrets |
| `IDP_HOST` | unset; the identity URL the manifest is published to |

</details>

<details><summary><b>PROVIDER (BTG)</b></summary>

| Key | Default |
|-----|---------|
| `BTG_API_BASE_URL` | `""` |
| `BTG_AUTH_URL` | `""` |
| `BTG_COMMON_BASE_URL` | `""` |
| `BTG_TOKEN_REFRESH_INTERVAL` | `"4m"` |
| `BTG_HTTP_TIMEOUT` | unset (app default) |
| `REQUEST_TIMEOUT_SEC` | unset (app default; app 1.2.0 and later; must be at least four `BTG_HTTP_TIMEOUT`s) |
| `BTG_CREDENTIAL_SYNC_INTERVAL` | unset (app default) |
| `PROVIDER_CREDENTIAL_CLAIM_LEASE` | unset (app default) |
| `BTG_MTLS_OUTBOUND_ENABLED` | unset (app default) |
| `BTG_MTLS_OUTBOUND_CERT_FILE` | unset (app default) |
| `BTG_MTLS_OUTBOUND_KEY_FILE` | unset (app default) |
| `BTG_MTLS_OUTBOUND_CA_FILE` | unset (app default) |
| `BTG_MTLS_INBOUND_ENABLED` | unset (app default) |
| `BTG_MTLS_INBOUND_CERT_HEADER` | unset (app default) |
| `BTG_WEBHOOK_CERTIFICATE_URL` | unset (app default) |
| `BTG_BULK_MAX_BODY_BYTES` | read only by app versions after 1.0.2; unset (app default `7680` bytes; zero, negative or non-numeric stops the boot) |
| `SANDBOX_SIMULATION_ENABLED` | unset (app default `"false"`; `"true"` enables `POST /v1/sandbox/boletos/{id}/simulate-payment`, `POST /v1/sandbox/boletos/{id}/simulate-cancellation` and `POST /v1/sandbox/payments/{id}/simulate-status`; with it on, the app requires `BTG_API_BASE_URL`, `BTG_AUTH_URL`, `BTG_COMMON_BASE_URL` and `SANDBOX_FAKEBTG_ADMIN_URL` to share one origin, `scheme://host:port`, so no provider call can reach the real BTG. Allowed under `ENV_NAME=production` since app 1.5.0, for a BYOC or SaaS sandbox: the app logs a `SECURITY:` WARN at boot and requires `SANDBOX_FAKEBTG_ADMIN_KEY` of at least 32 characters) |
| `SANDBOX_FAKEBTG_ADMIN_URL` | unset (no app default; required when `SANDBOX_SIMULATION_ENABLED` is `"true"`) |
| `SANDBOX_FAKEBTG_ADMIN_KEY` | unset; an `app.secrets` key, rendered into the Secret (no app default; read only when `SANDBOX_SIMULATION_ENABLED` is `"true"`; sent as `X-Admin-Key` on the fakebtg `/admin/*` calls, for a keyed fakebtg such as the BYOC sandbox; empty means no header. Required, at least 32 characters, when `ENV_NAME=production`; the app refuses to boot otherwise. With `MULTI_TENANT_ENABLED=true` it also derives each tenant's synthetic BTG secret, `hex(HMAC-SHA256(key, tenantId))`, instead of the shared constant. The API and the worker both read it; this chart's single Deployment gets it through `envFrom`. Rotating it changes every tenant's derived secret: follow the fakebtg rotation procedure) |

</details>

<details><summary><b>BOLETO BATCH</b></summary>

| Key | Default |
|-----|---------|
| `BOLETO_BATCH_INLINE_SUBMIT_BUDGET` | read only by app versions after 1.0.2; unset (app default `8s`; bounds only the request's wait, never the provider call) |
| `BOLETO_BATCH_UNKNOWN_ATTEMPTS_BEFORE_SEARCH` | read only by app versions after 1.0.2; unset (app default `3`; non-numeric stops the boot) |
| `BOLETO_BATCH_ITEM_OVERDUE_AFTER` | read only by app versions after 1.0.2; unset (app default `30m`; an overdue item is reported, never failed) |
| `BOLETO_BATCH_CANCEL_CONCURRENCY` | read only by app versions after 1.0.2; unset (app default `5`; non-numeric stops the boot) |

</details>

<details><summary><b>BOLETO MAINTENANCE</b></summary>

How the app confers the cancellation and amendment requests a provider left without an answer.

| Key | Default |
|-----|---------|
| `BOLETO_CANCELLATION_PENDING_CHECK_AFTER` | read only by app versions from 1.7.0; unset (app default `2m`) |
| `BOLETO_CANCELLATION_ACCEPTED_CHECK_AFTER` | read only by app versions from 1.7.0; unset (app default `30m`) |
| `BOLETO_AMENDMENT_PENDING_CHECK_AFTER` | read only by app versions from 1.7.0; unset (app default `10m`) |
| `BOLETO_MAINTENANCE_CHECK_MAX_BACKOFF` | read only by app versions from 1.7.0; unset (app default `1h`) |
| `BOLETO_MAINTENANCE_CHECK_ERROR_AFTER` | read only by app versions from 1.7.0; unset (app default `3`) |
| `BOLETO_MAINTENANCE_PENDING_ALERT_AFTER` | read only by app versions from 1.7.0; unset (app default `24h`; past it a request still waiting is logged at ERROR on every tick) |

</details>

<details><summary><b>CNAB</b></summary>

Read only by app versions from 1.7.0. `CNAB_FILE_ENCRYPTION_KEYS` is an `app.secrets` key: a JSON object of key id to the standard base64 of a secret of at least 32 bytes. It and `CNAB_FILE_ENCRYPTION_KEY_ID` are set together or not at all, and the key id must be one of its keys. With neither set the app boots without CNAB files: new CNAB remittances answer 503 and the CNAB dispatch does not start. Anything else invalid stops the boot.

| Key | Default |
|-----|---------|
| `CNAB_FILE_ENCRYPTION_KEY_ID` | unset (no app default). The key of `CNAB_FILE_ENCRYPTION_KEYS` that seals new files, matching `^[a-z0-9_-]{1,32}$` |
| `CNAB_AMENDMENTS_ENABLED` | unset (app default `"false"`). The deployment's lock on the remittance's title amendments: off, every amendment is refused whatever the tenant's setting; on, each tenant releases them with its own `cnab_amendments_enabled` |

</details>

<details><summary><b>ANTIFRAUD</b></summary>

Read only by app versions from 1.7.0. The destinations a tenant's antifraud partner route may reach, comma-separated and set only by the deploy. With none set, every partner route is refused.

| Key | Default |
|-----|---------|
| `ANTIFRAUD_ALLOWED_PRIVATE_HOSTS` | unset. Exact hosts or IPs, any port, also reachable over http or a private address |
| `ANTIFRAUD_PARTNER_HOSTS` | unset. `host` or `host:port` of public https endpoints and feedback endpoints |
| `ANTIFRAUD_PARTNER_TOKEN_URLS` | unset. Exact token URLs, compared byte for byte |
| `ANTIFRAUD_SECRETS_BACKEND` | unset. Where the partner credentials live: `aws` or `vault`. Unset builds no credential reader, and a validation that is on denies with `INVALID_CONFIG` |

</details>

<details><summary><b>MIDAZ</b></summary>

| Key | Default |
|-----|---------|
| `MIDAZ_LEDGER_URL` | `""` |
| `MIDAZ_CRM_URL` | retired by app 1.0.2 (it only logs a warning); still rendered when set |
| `MIDAZ_AUTH_ENABLED` | `"true"` (the app refuses `false` under `ENV_NAME=production`) |
| `MIDAZ_ALLOW_INSECURE_HTTP` | `"true"` (lets the Midaz client reach an `http://` `PLUGIN_AUTH_ADDRESS`; `MIDAZ_LEDGER_URL` stays HTTPS-only under production) |
| `MIDAZ_DEFAULT_ORG_ID` | retired by app 1.0.2 (it only logs a warning); still rendered when set |
| `MIDAZ_DEFAULT_LEDGER_ID` | retired by app 1.0.2 (it only logs a warning); still rendered when set |
| `M2M_CRM_TARGET_SERVICE` | retired by app 1.0.2 (it only logs a warning); still rendered when set |
| `ORGANIZATION_IDS` | unset — **required** (`"global"` or organization UUIDs) |
| `ACCOUNT_VALIDATION_DISABLED` | unset (app default) |
| `ACCOUNTING_ROUTES_ENABLED` | unset (app default) |
| `ACCOUNTING_ROUTES_CACHE_TTL_SEC` | unset (app default) |
| `ACCOUNTING_ROUTES_FETCH_TIMEOUT_SEC` | unset (app default) |
| `ACCOUNTING_ROUTES_SOURCE` | unset (app default) |
| `SYSTEMPLANE_ENABLED` | unset (app default) |

</details>

<details><summary><b>RECONCILIATION</b></summary>

| Key | Default |
|-----|---------|
| `RECONCILIATION_INTERVAL` | unset (app default) |
| `RECONCILIATION_DELAY_MS` | unset (app default) |
| `RECONCILIATION_MAX_BOLETOS_PER_CYCLE` | unset (app default) |
| `RECONCILIATION_MAX_MONEY_ITEMS_PER_CYCLE` | unset (app default) |
| `RECONCILIATION_BOLETO_GRACE_PERIOD` | unset (app default) |
| `RECONCILIATION_BOLETO_PROCESSING_CEILING` | unset (app default `24h`; must exceed `RECONCILIATION_BOLETO_GRACE_PERIOD`, or the worker refuses to start) |
| `RECONCILIATION_BOLETO_RESERVATION_GRACE_PERIOD` | unset (app default `30m`; clamped to at least `15m` and to four `BTG_HTTP_TIMEOUT`s, no ceiling) |
| `RECONCILIATION_PAYMENT_GRACE_PERIOD` | unset (app default) |
| `PAYMENT_UNCONFIRMED_DISPATCH_GRACE` | unset (app default `5m`) |
| `PAYMENT_UNCONFIRMED_ABSENCE_WINDOW` | unset (app default `30m`) |
| `PAYMENT_UNCONFIRMED_BATCH_SIZE` | unset (app default `50`) |
| `RECONCILIATION_WEBHOOK_CLAIM_LEASE` | unset (app default) |
| `RECONCILIATION_WEBHOOK_SILENCE_WINDOW` | unset (app default) |
| `RECONCILIATION_BATCH_SUBMISSION_CLAIM_LEASE` | read only by app versions after 1.0.2; unset (app default `3m`; floored at `4 × BTG_HTTP_TIMEOUT + 1m`) |
| `RECONCILIATION_BATCH_SUBMISSIONS_PER_CYCLE` | read only by app versions after 1.0.2; unset (app default `10`; non-numeric stops the boot) |
| `RECONCILIATION_BATCH_RECOVERY_ALERT_AGE` | read only by app versions after 1.0.2; unset (app default `1h`; the alert never changes the item) |
| `RECONCILIATION_INSTALLMENT_ACCOUNT_DISCOVERY_ALERT_AGE` | read only by app versions after 1.0.2; unset (app default `1h`; the alert never changes the installment) |
| `RECONCILIATION_INSTALLMENT_CLAIM_LEASE` | read only by app versions after 1.0.2; unset (app default `10m`; floored at `4 × BTG_HTTP_TIMEOUT + 1m`) |
| `RECONCILIATION_INSTALLMENT_DISCOUNT_CUTOFF_MARGIN` | read only by app versions after 1.0.2; unset (app default `30m`; capped at `6h`; zero, negative or unparseable takes the default) |
| `RECONCILIATION_INSTALLMENT_RECOVERY_ALERT_AGE` | read only by app versions after 1.0.2; unset (app default `1h`; the alert never changes the installment) |
| `RECONCILIATION_INSTALLMENT_RECOVERY_ESCALATION_AGE` | read only by app versions after 1.0.2; unset (app default `24h`; an escalation not greater than the alert age is replaced at boot, with a warning) |
| `RECONCILIATION_OUTCOME_SOURCE_MIN_AGE` | read only by app versions from 1.7.0; unset (app default `30m`, bounds 5m–24h) |

</details>

<details><summary><b>LEDGER HELD</b></summary>

Read only by app versions from 1.8.0. How long the app waits for the provider to settle a boleto the ledger holds, and when a deferred PAID raises the `ledger_held_deferred_stale` alert.

| Key | Default |
|-----|---------|
| `LEDGER_HELD_SETTLEMENT_WINDOW_SEC` | unset (app default `900`) |
| `LEDGER_HELD_PRESENTATION_MARGIN_SEC` | unset (app default `3600`) |
| `LEDGER_HELD_DEFERRED_STALE_AFTER_SEC` | unset (app default `86400`) |

</details>

<details><summary><b>PAYMENT PII</b></summary>

Read only by app versions from 1.8.0. `PAYMENT_PII_ENCRYPTION_KEY` and `PAYMENT_PII_ENCRYPTION_KEY_PREVIOUS` are `app.secrets` keys: the key that seals the payment's effective payer and receipt identities, and the previous one during a rotation. Without `PAYMENT_PII_ENCRYPTION_KEY`, the app seals them under a key derived from `CREDENTIAL_ENCRYPTION_KEY` and logs a warning to provision the dedicated key before production. The app reports `PAYMENT_PII_ENCRYPTION_KEY_PREVIOUS` set without `PAYMENT_PII_ENCRYPTION_KEY` as a configuration error.

| Key | Default |
|-----|---------|
| `PAYMENT_PII_SEALED_WRITES_ENABLED` | unset (app default `"false"`). On, the app writes those identities as `sealed:v1:`, which no image older than the one that reads it opens, and the worker upgrades every legacy row. Turn it on only after every running image reads `sealed:v1:`: a rollback to an older image cannot read those rows |

</details>

<details><summary><b>WEBHOOKS</b></summary>

| Key | Default |
|-----|---------|
| `WEBHOOK_PUBLIC_BASE_URL` | unset (app default) |
| `WEBHOOK_PUBLIC_ALLOW_INSECURE_HTTP` | unset (app default `"false"`; development only: `"true"` acknowledges an `http://` `WEBHOOK_PUBLIC_BASE_URL`, and the app refuses it unless `ENV_NAME` is `local`, `development` or `test`) |
| `WEBHOOK_SKIP_URL_VALIDATION` | unset (app default) |
| `WEBHOOK_CONNECTION_GRACE_WINDOW_SEC` | unset (app default) |
| `WEBHOOK_DISPATCHER_INTERVAL` | unset (app default) |
| `WEBHOOK_DISPATCHER_BATCH_SIZE` | unset (app default) |
| `WEBHOOK_DISPATCHER_CLAIM_LEASE` | unset (app default) |
| `WEBHOOK_CONSUMER_INTERVAL` | unset (app default) |

</details>

<details><summary><b>TELEMETRY</b></summary>

| Key | Default |
|-----|---------|
| `ENABLE_TELEMETRY` | `global.observability.enabled`, else `"true"` when an OTLP endpoint is configured or `otel-collector-lerian.enabled=true`, else `"false"` |
| `OTEL_EXPORTER_OTLP_ENDPOINT` | `global.observability.otlpEndpoint`, else `""` |
| `OTEL_RESOURCE_DEPLOYMENT_ENVIRONMENT` | `global.observability.deploymentEnvironment`, else `"production"` |
| `OTEL_LIBRARY_NAME` | `"github.com/LerianStudio/plugin-br-payments"` |
| `OTEL_RESOURCE_SERVICE_NAME` | `"plugin-br-payments"` |
| `OTEL_RESOURCE_SERVICE_VERSION` | the image tag |

The chart injects `ALLOW_INSECURE_OTEL` only together with the node-local collector endpoint it sets itself (`otel-collector-lerian.enabled=true`, plaintext `$(HOST_IP):4317`); a plaintext endpoint you supply gets no automatic opt-out, so while `deploymentEnvironment` is `production` or `prod` (the chart default) either use `https://` or set `ALLOW_INSECURE_OTEL` yourself through `app.extraEnvVars`.

</details>

**Secret keys** (`app.secrets`, each rendered only when set): `POSTGRES_PASSWORD`, `POSTGRES_REPLICA_PASSWORD`, `PROVIDER_CLIENT_ID`, `PROVIDER_CLIENT_SECRET`, `BTG_WEBHOOK_HMAC_SECRET`, `INTERNAL_API_KEY`, `INTERNAL_API_KEY_PREVIOUS`, `CREDENTIAL_ENCRYPTION_KEY`, `CREDENTIAL_ENCRYPTION_KEY_PREVIOUS`, `LICENSE_KEY`, `PLUGIN_AUTH_CLIENT_ID`, `PLUGIN_AUTH_CLIENT_SECRET`, `MULTI_TENANT_SERVICE_API_KEY`, `CONSULT_AUDIT_HMAC_KEY`, `IDP_M2M_CLIENT_ID`, `IDP_M2M_CLIENT_SECRET`, `SANDBOX_FAKEBTG_ADMIN_KEY`, `COLLECTIONS_POSTGRES_PASSWORD`, `COLLECTIONS_PCR_CLIENT_ID`, `COLLECTIONS_PCR_CLIENT_SECRET`, `COLLECTIONS_CURSOR_HMAC_KEY`, `COLLECTIONS_SILOC_CLIENT_ID`, `COLLECTIONS_SILOC_CLIENT_SECRET`, `CNAB_FILE_ENCRYPTION_KEYS`, `PAYMENT_PII_ENCRYPTION_KEY`, `PAYMENT_PII_ENCRYPTION_KEY_PREVIOUS`, `STREAMING_SASL_USERNAME`, `STREAMING_SASL_PASSWORD`, `STREAMING_TLS_CA_CERT`, `WEBHOOK_INGRESS_ROUTE_KEY`, `WEBHOOK_INGRESS_ROUTE_KEY_PREVIOUS`.

**Refused at render**, with the replacement named: `MULTI_TENANCY_ENABLED`, `MULTI_TENANT_MANAGER_URL`, `MULTI_TENANT_CLIENT_TIMEOUT_SEC`, `MULTI_TENANT_CACHE_TTL_MINUTES`, `MULTI_TENANT_CB_THRESHOLD`, `MULTI_TENANT_CB_TIMEOUT_SEC`, `MIDAZ_ONBOARDING_URL`, `MIDAZ_TRANSACTION_URL`, `OUTBOX_ENABLED`, `OUTBOX_TABLE_NAME`, `CIRCUIT_BREAKER_ENABLED`, `RATE_LIMIT_READ`, `RATE_LIMIT_WRITE`, `RECONCILIATION_LOOKBACK_HOURS`, `EXAMPLE_STATUS_PROVIDER_MODE`, `RECONCILIATION_MAX_PROVIDER_PAGES` (`app.configmap`); `BTG_CLIENT_ID`, `BTG_CLIENT_SECRET`, `BTG_WEBHOOK_SECRET` (`app.secrets`). The retired ones are no longer read by the application.

Also refused at render (`app.configmap`): `SERVER_TLS_CERT_FILE`, `SERVER_TLS_KEY_FILE`. The main port serves plain HTTP; terminate TLS at the Ingress or mesh. `TLS_TERMINATED_UPSTREAM` is no longer rendered: the app stopped reading it.

## Probes

The `lerian-common.health` preset owns probes, ports, grace period, rollout strategy and PodDisruptionBudget; none is a value (the render refuses `readinessProbe`, `livenessProbe`, `startupProbe`, `terminationGracePeriodSeconds`, `HEALTH_PORT` and `SHUTDOWN_*` overrides). The app serves them on the internal port 8099 (`HEALTH_PORT`), never through the Ingress.

| Probe | Path (port 8099) | Notes |
|-------|------------------|-------|
| Startup | `/health` | Covers boot, including the migrations that now run behind readiness. |
| Liveness | `/health` | Process only. |
| Readiness | `/readyz` | The pod's own state: Postgres at boot, schema, boot credential, Tenant Manager. The provider and Midaz are not checks, and a later Postgres outage never pulls the pod. |
| Tenant readiness | `/readyz/tenant/:id` | Multi-tenant only, no JWT. Exposed on the Service as the internal `health` port. |

`app.health.shutdownSeconds` (default 35) is SHUTDOWN_TIMEOUT, one total budget; the grace period is drain (15s) + that + 10s. The preset refuses an image below `minImage`, the first one that serves the health port.

## Multi-tenancy

The plugin supports schema-per-tenant via Lerian's Tenant Manager. To enable:

```yaml
postgresql:
  enabled: false
app:
  controlplaneMigrations:
    enabled: true
  configmap:
    POSTGRES_HOST: "<external postgres host>"
    MULTI_TENANT_ENABLED: "true"
    MULTI_TENANT_URL: "https://tenant-manager.example.com"
    MULTI_TENANT_SERVICE_NAME: "plugin-br-payments"
    MULTI_TENANT_CREDENTIAL_SOURCE: "vault"
    AWS_REGION: "<aws-region>"
    WEBHOOK_PUBLIC_BASE_URL: "https://payments.example.com"
  secrets:
    MULTI_TENANT_SERVICE_API_KEY: "<api key>"
```

When enabled, `/readyz/tenant/:id` becomes available and the provider credential is read per tenant, so use the per-tenant probe for it. Do not set `app.secrets.PROVIDER_CLIENT_ID` or `app.secrets.PROVIDER_CLIENT_SECRET`; the application resolves those credentials per tenant. The control-plane migrations Job (`app.controlplaneMigrations.enabled`, required for multi-tenant) runs before each install and upgrade; the render fails if it cannot (bundled Postgres, or the Job disabled).

### AWS credentials for Secrets Manager (`aws.rolesAnywhere`)

Multi-tenant mode with `MULTI_TENANT_CREDENTIAL_SOURCE: "vault"` calls AWS Secrets
Manager to read each tenant's integrations bundle. On a cluster that already runs on
AWS (IRSA), annotate the ServiceAccount with the IAM role through `app.serviceAccount.annotations`. On a **non-AWS cluster** (on-prem,
Proxmox, another cloud) there is no such mechanism, so enable IAM Roles Anywhere: an
`aws-signing-helper` sidecar exchanges an X.509 client certificate for temporary AWS
credentials and serves them on a local metadata endpoint the app reads via the
standard AWS SDK credential chain.

```yaml
aws:
  rolesAnywhere:
    enabled: true
    trustAnchorArn: "arn:aws:rolesanywhere:<region>:<account>:trust-anchor/<id>"
    profileArn: "arn:aws:rolesanywhere:<region>:<account>:profile/<id>"
    roleArn: "arn:aws:iam::<account>:role/<role>"
    region: "<region>"  # MUST match the region trustAnchorArn/profileArn were created in — Roles Anywhere resources are regional; defaults to us-east-2
    certificateSecretName: "plugin-br-payments-iam-tls"  # cert-manager Secret the sidecar mounts
```

`trustAnchorArn`, `profileArn`, and `roleArn` are required once `enabled: true` — the
render fails closed otherwise. The `certificateSecretName` Secret (containing
`tls.crt`/`tls.key`) is provisioned by the GitOps deploy layer as a cert-manager
`Certificate`, not by this chart; see the Roles Anywhere deploy docs for that half.
Off by default — zero cost when unset.

## Accounting routes

The accounting-route resolver attaches a `routeId` to the plugin's Midaz transactions by resolving the tenant's operation and transaction routes. The chart renders these keys only when set under `app.configmap`: the app owns their defaults, and omitted, the resolver stays **off**, which is the behaviour the plugin had before the feature existed.

| Key | App default | Meaning |
|---|---|---|
| `ACCOUNTING_ROUTES_ENABLED` | `false` | Gates the resolver as a whole. |
| `ACCOUNTING_ROUTES_CACHE_TTL_SEC` | `900` | Per-tenant route inventory cache TTL, in seconds; `<= 0` disables the cache. |
| `ACCOUNTING_ROUTES_FETCH_TIMEOUT_SEC` | `60` | Budget for one full route resolution, in seconds; `<= 0` falls back to the default. |
| `ACCOUNTING_ROUTES_SOURCE` | `discovery` | Where the routes come from: `discovery` (route markers in Midaz), `shadow` (discovery answers, the tenant policy document is compared and measured) or `systemplane` (the tenant policy document `routing.organizations` answers). Any value other than `discovery` needs `ACCOUNTING_ROUTES_ENABLED` and `SYSTEMPLANE_ENABLED` set to `"true"`, or the pod does not start. |
| `SYSTEMPLANE_ENABLED` | `false` | Turns on the tenant policy plane: the `/tenant-system` admin API and the `routing.organizations` document. Needs the core migrations `000097` (`systemplane_entries`) and `000098` (`systemplane_history`), which the app applies at startup. |
| `RECONCILIATION_WEBHOOK_CLAIM_LEASE` | `2h` | How long one replica's claim on a webhook row stays exclusive. |

Turn it on per environment, one deployment at a time, after the per-tenant credentials exist — a tenant whose credential is not provisioned yet is taken down, not degraded, by the first request that reaches the resolver:

```yaml
app:
  configmap:
    ACCOUNTING_ROUTES_ENABLED: "true"
```

To take the routes from the tenant policy document instead of the Midaz markers, set all three keys. Write each tenant's document before switching the source: an organization the document does not enable posts without routes. The plugin's accounting-routes source cutover runbook has the full sequence, with the export of the discovered routes and the preflight check.

```yaml
app:
  configmap:
    ACCOUNTING_ROUTES_ENABLED: "true"
    SYSTEMPLANE_ENABLED: "true"
    ACCOUNTING_ROUTES_SOURCE: "systemplane"
```

If you also disable the routes cache (`ACCOUNTING_ROUTES_CACHE_TTL_SEC` `<= 0`), raise `RECONCILIATION_WEBHOOK_CLAIM_LEASE` first, to at least `RECONCILIATION_MAX_MONEY_ITEMS_PER_CYCLE x (65s + ACCOUNTING_ROUTES_FETCH_TIMEOUT_SEC)` — `3h30m` at the defaults. The lease is a fencing token's lifetime, not a timeout: shorter than the batch it covers, it lets a second replica take rows the first is still working. The full rollout sequence is the plugin's accounting-routes runbook.

## Common values

| Key | Default | Description |
|-----|---------|-------------|
| `app.replicaCount` | `2` | Number of replicas. |
| `app.image.repository` | `ghcr.io/lerianstudio/plugin-br-payments` | Container image. |
| `app.image.tag` | `""` (Chart `appVersion`) | Image tag. |
| `app.service.port` | `8080` | Service port. |
| `app.ingress.enabled` | `false` | Expose via Ingress. |
| `app.autoscaling.enabled` | `true` | Enable HPA. |
| `app.health.shutdownSeconds` | `35` | SHUTDOWN_TIMEOUT; the grace period is derived (drain 15s + this + 10s). |
| `app.configmap.SERVICE_TYPE` | `both` | Run API + worker in one process. |
| `app.configmap.MULTI_TENANT_ENABLED` | unset (app default `false`) | Toggle multi-tenant mode; env-wide via `global.multiTenant.enabled`. The deprecated `MULTI_TENANCY_ENABLED` is refused at render with the rename named. |
| `app.controlplaneMigrations.enabled` | `false` | Enable the control-plane migrations `PreSync` Job. Renders with `MULTI_TENANT_ENABLED=true` and the bundled PostgreSQL disabled; it does not require database bootstrap. |
| `app.controlplaneMigrations.resources` | requests `50m`/`64Mi`, limits `250m`/`256Mi` | Resources for the control-plane migrations Job. |
| `postgresql.enabled` | `true` | Deploy the in-cluster PostgreSQL subchart. |
| `postgresql.architecture` | `replication` | Primary + read replica. |
| `global.externalPostgresDefinitions.enabled` | `false` | Run a bootstrap Job against an external PostgreSQL. |
| `otel-collector-lerian.enabled` | `false` | Inject host-level OTLP endpoint env vars. |
| `aws.rolesAnywhere.enabled` | `false` | Enable the `aws-signing-helper` sidecar for AWS credentials on non-AWS clusters. |

See [`values.yaml`](./values.yaml) for the full list, and [`values-template.yaml`](./values-template.yaml) for a production-ready overlay starter.

## Production layout

In production, you typically:

1. **Disable the in-cluster PostgreSQL** and point at a managed service.
   `app.configmap.POSTGRES_HOST`/`POSTGRES_PORT` is the single source the
   app Deployment, the control-plane migrations Job, and the bootstrap Job
   all read to reach Postgres — set it to your real external host/port.
   `global.externalPostgresDefinitions.connection.host`/`.port` is no longer
   read by any template (kept only for backward compatibility with older
   overlays) — you do not need to set it, and setting it to a different
   value than `app.configmap.POSTGRES_HOST`/`.PORT` has no effect on where
   the bootstrap Job connects:
   ```yaml
   postgresql:
     enabled: false

   app:
     configmap:
       POSTGRES_HOST: my-rds-instance.example.com
       POSTGRES_PORT: "5432"
       POSTGRES_SSLMODE: require
   ```

2. **Use existing secrets** instead of inline values:
   ```yaml
   app:
     useExistingSecret: true
     existingSecretName: plugin-br-payments-secrets
   ```

3. **Optional bootstrap** for a fresh external Postgres (creates DB + role + grants, idempotent).
   It connects to the same `app.configmap.POSTGRES_HOST`/`POSTGRES_PORT` set in
   step 1 above — only the admin credentials it needs to create the role and
   database are configured here:
   ```yaml
   global:
     externalPostgresDefinitions:
       enabled: true
       postgresAdminLogin:
         username: postgres
         password: <admin password>
       paymentsCredentials:
         password: <plugin_br_payments role password>
   ```

4. **Enable control-plane migrations** for multi-tenant deployments after the
   external database already exists:
   ```yaml
   app:
     controlplaneMigrations:
       enabled: true
   ```
   This runs `/controlplane-migrate` as a `PreSync`/pre-upgrade Job against
   `app.configmap.POSTGRES_*`. It is independent of
   `global.externalPostgresDefinitions.enabled`; keep the bootstrap flag off
   when the database and role are already provisioned.

## Uninstall

```bash
helm uninstall my-payments -n midaz-plugins
```

If `postgresql.enabled=true` was used, the PVCs are NOT deleted automatically. Remove them manually if no longer needed:

```bash
kubectl delete pvc -n midaz-plugins -l app.kubernetes.io/instance=my-payments
```

## License

[Elastic License 2.0](https://github.com/LerianStudio/helm/blob/main/LICENSE) (chart). The `plugin-br-payments` application itself is proprietary to Lerian Studio Ltd.
