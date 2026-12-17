# br-sta Helm Chart

{% raw %}

## Chart Contract

- Chart type: `multi-component`
- Required secrets: `common.secrets.MASTER_KEYS` when `MASTER_KEY_PROVIDER` is `envvar` or blank (credential envelope-encryption key material; the manager aborts boot without it; `aws-kms` needs none). `REDIS_PASSWORD` always. `LICENSE_KEY` (or a signed license file in `common.licenseFile.existingSecret`) in every environment: the app refuses to boot without a license and there is no unlicensed mode. In `production` (the default environment): `POSTGRES_PASSWORD` (external Postgres). `STREAMING_SASL_PASSWORD` when a SASL mechanism is set (required outside development); `IDP_M2M_CLIENT_SECRET` when the access-manager declaration publisher is on; `MULTI_TENANT_SERVICE_API_KEY` when multi-tenancy is on. The chart fails the render with the exact key to set when one is missing. With `common.useExistingSecret`, the operator Secret must carry them. With the bundled `postgresql` / `valkey` subcharts, their passwords are single-sourced from the subchart Secrets (`secretKeyRef`). No credential is ever placed in a ConfigMap: the render refuses it.
- Dependency notes: `lerian-common-helm` (library, env contracts and masks). Bundled `postgresql` (16.3.5), `valkey` (2.4.7), `seaweedfs` (4.0.393) and `redpanda` (26.2.4, dev only) subcharts, plus an optional mock STA server (dev only), are declared but **disabled by default** (`values-dev.yaml` turns them all on). Bundled infrastructure is for development and quickstart only. Production installs must use external, managed infrastructure. External PostgreSQL, Valkey, S3 and Kafka are the production path; Redpanda and the mock STA are refused outside a development-class environment. plugin-access-manager, the tenant manager and BACEN STA itself are external services.
- Production overrides: `global.datastores` (postgres, redis), `global.objectStorage` (sta, staAuditExports, reporter), `global.auth`, `global.streaming`, `global.env`, the Secret keys above (or per-key `common.secretRefs`, `common.useExistingSecret`/`existingSecretName`, and `migrations.useExistingSecret`), `common.cors.allowedOrigins`, `common.bacen.environment`, ingress, resources and autoscaling.
- Source/license: Source is in `github.com/LerianStudio/helm`; chart license is Elastic License 2.0. The br-sta service itself is proprietary (Lerian Studio); its images are public on GHCR.

Deploys **br-sta**, the Lerian BACEN STA (Sistema de Transferência de Arquivos) service: file transfers to and from BACEN, the BACEN operator credentials (envelope-encrypted), and a hash-chained audit trail. It runs as two components from one release train:

| Component | Image | Role |
|-----------|-------|------|
| `manager` | `ghcr.io/lerianstudio/br-sta-manager` | HTTP API (`:4028`): transfers (`POST /v1/transfers`), inbound transfers, credentials, audit read API, connectivity probe |
| `worker` | `ghcr.io/lerianstudio/br-sta-worker` | Background process (main port `:4029`: `/health` and `/version`): the BACEN outbound scheduler (the **only** path that uploads to BACEN), inbound polling, audit verifier, export generator. Exactly one replica, `Recreate` |
| migrations | `ghcr.io/lerianstudio/br-sta-migrations` | Applies the SQL schema to the installation's database (both tenancy modes) |

The three images follow `appVersion` unless pinned.

---

## Required external components

| Component | Used for | Chart surface |
|-----------|----------|---------------|
| PostgreSQL | Transfers, credentials, audit trail, outbox: the installation's database in both tenancy modes | `global.datastores.postgres` + `secrets.POSTGRES_PASSWORD` |
| Valkey | Idempotency, scheduler leader election, wake-ups: the installation's Valkey in both tenancy modes (TLS unless `ALLOW_INSECURE_REDIS`) | `global.datastores.redis` + `secrets.REDIS_PASSWORD` |
| S3-compatible object storage | The transfer bucket (both directions), audit exports and the Reporter's artifact bucket (read side of the intake copy) | `global.objectStorage.sta` / `staAuditExports` / `reporter` + `secrets.AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY` (or IRSA) |
| Kafka / Redpanda | Business facts on `lerian.streaming.br-sta` (+ `.dlq`), the topic br-sisbajud consumes (no off switch; single-tenant needs the brokers) | `global.streaming` + `secrets.STREAMING_SASL_PASSWORD` / `STREAMING_TLS_CA_CERT` |
| plugin-access-manager | Inbound JWT validation (mandatory outside a development-class env), permission declaration | `global.auth`, `common.identity` |
| Lerian license | Runtime license validation (enforced in every environment; the app refuses to boot without it) | `secrets.LICENSE_KEY` |
| BACEN STA (RSFN) | The upstream: `sta-h.bcb.gov.br` (homologation) / `sta.bcb.gov.br` (production) | `common.bacen.environment` |
| Tenant manager (multi-tenant mode) | Each client's brokers, database and buckets | `global.multiTenant` + `secrets.MULTI_TENANT_SERVICE_API_KEY` |

The BACEN operator credentials and the inbound-source configs are **not** configured through this chart: they are registered through the API (`/v1/credentials`, the config API). The credentials are stored envelope-encrypted under `MASTER_KEYS`, or under a KMS key per institution with `MASTER_KEY_PROVIDER=aws-kms`. `aws-kms` needs a manager and worker image of `1.7.0-beta.8` or later (the render refuses an older one), and it cannot open credentials sealed under `MASTER_KEYS`: switch an install only while it holds no stored credentials (none registered through `/v1/credentials`), or re-create them after the switch. Until then keep `envvar` and `MASTER_KEYS`. Set `MASTER_KEY_PROVIDER`, `KMS_AWS_KEY_ROLE_ARN` and `KMS_AWS_KEY_NAMESPACE` only in `common.configmap`, so both pods agree; an operator Secret (`common.useExistingSecret`) must not carry them, the render cannot read it.

---

## Install

```console
$ helm install br-sta oci://ghcr.io/lerianstudio/br-sta-helm --version <version> -n br-sta --create-namespace -f my-values.yaml
```

For a step-by-step installation (dev bundle, pairing with br-sisbajud, production), validation and known errors, see the getting-started runbook: [English](docs/00-getting-start.en.md) · [Português](docs/00-getting-start.md).

Start `my-values.yaml` from [`values-template.yaml`](values-template.yaml). It is in the canonical global-first shape.

## Upgrading

```console
$ helm upgrade br-sta oci://ghcr.io/lerianstudio/br-sta-helm --version <new-version> -n br-sta -f my-values.yaml
```

Coming from a chart release that rendered the 1.4 image contract: the 1.5 image no longer reads RabbitMQ, the audit publisher/consumer/partition keys, `DEPLOYMENT_MODE`, the outbox, rate-limit, pagination, M2M, KMS, business-event and reporter-event keys, and the chart no longer renders them (nor the RabbitMQ dependency, `global.kms`, `global.streaming.enabled` and `common.license.organizationIds`). Remove them from your values; one left in `common.configmap`, `common.secrets` or `worker.configmap` is rendered as is and the image ignores it (see the escape hatches below; `extraEnvVars` too). The image now requires `REDIS_PASSWORD`, `TRANSFER_OBJECT_STORAGE_SSE_ALGORITHM` and `AUDIT_EXPORT_GENERATOR_S3_SSE_ALGORITHM` (default `AES256`) and a license (`LICENSE_KEY` or a license file), readiness moved to `HEALTH_PORT`, the Job of migrations runs in both tenancy modes, and credentials are refused in ConfigMaps.

### Coming from app 1.0.x: drain `audit_outbox` first

The 1.2.0 app (and every later one, 1.5 included) ships migration `000021_replace_audit_outbox_with_outbox_events`, which **drops the `audit_outbox` table** and moves audit and business facts onto `outbox_events`, drained by the lib-commons outbox dispatcher. No rows are copied: a fact still pending in `audit_outbox` when the migrations Job runs is lost, on both channels (`target` `audit`, the audit trail, and `business`, the outbound result delivery). Drain it before upgrading:

1. Stop new facts: set `manager.replicaCount: 0` (with `manager.autoscaling.enabled: false`; a `kubectl scale` alone is undone by the next `helm upgrade`) and, on the worker, pause the jobs that change transfer state (`common.transfer.schedulerEnabled: false`, `common.transfer.inboundEnabled: false`, `worker.scheduler.enabled: false`, and `common.reporterEvents.consumerEnabled: false`, since the Reporter bridge creates transfers), keeping RabbitMQ up and the 1.0.x audit and business publishers on. Apply these values with the chart version already installed (`helm upgrade ... --version <installed-version>`), not the new one: every `helm upgrade` runs the migrations Job as a pre-upgrade hook, and its image follows the chart's `appVersion` (or `migrations.image.tag`), not `manager.image.tag`, so the new chart would apply `000021` and drop `audit_outbox` before step 2 drains it.
2. Wait until nothing is pending:

   ```sql
   SELECT target, count(*) FROM audit_outbox WHERE published_at IS NULL GROUP BY target;
   ```

3. If rows stay pending, the 1.0.x drain has given up on them: it only selects rows with `attempts` below its retry limit. Fix what made the publishes fail (broker reachability, exchange), keep a copy of the rows, then make them eligible again and go back to step 2:

   ```sql
   \copy (SELECT * FROM audit_outbox WHERE published_at IS NULL) TO 'audit_outbox_pending.csv' CSV HEADER
   UPDATE audit_outbox SET attempts = 0 WHERE published_at IS NULL;
   ```

4. Only when the step 2 query returns no rows, upgrade the chart (the migrations Job applies `000021` before the app boots), then revert the pauses from step 1, including `manager.replicaCount`. Running the upgrade with rows still pending loses them.

The down migration recreates `audit_outbox` empty: facts pending in `outbox_events` are not moved back.

### Keeping an existing in-cluster address

The manager Service is `<fullname>-manager:4028` by default. To keep an address clients already call (e.g. `br-sta:8080` from the pre-release chart), set only values: the Service name and port change, the container keeps listening on the app's `4028`:

```yaml
manager:
  containerPort: 4028   # SERVER_ADDRESS / containerPort
  service:
    name: br-sta        # Service metadata.name
    port: 8080          # Service port -> targetPort http (4028)
```

The manager Ingress follows the Service name, so an existing Ingress is updated in place (no duplicate host). `manager.deploymentAnnotations` / `worker.deploymentAnnotations` annotate the Deployment objects, e.g. a one-off `argocd.argoproj.io/sync-options: Replace=true,Force=true` when an older release left a same-named Deployment with a different (immutable) selector.

## Uninstalling

```console
$ helm uninstall br-sta -n br-sta
```

---

## Configuration model

Both binaries read the SAME configuration, so the app environment is one shared ConfigMap and one shared Secret (the `common` block, named `<fullname>`), loaded by the manager and the worker via `envFrom`. The worker adds a small ConfigMap of worker-only keys (`<fullname>-worker`, loaded last, so it wins for the worker).

Every application env key is resolved with this precedence (lerian-common):

1. `common.configmap.<KEY>` (or `worker.configmap.<KEY>` for a worker-only key): the native env key, the escape hatch. It wins over everything. Keys the chart does not model are emitted verbatim.
2. `common.<group>.<field>` / `worker.<group>.<field>`: grouped chart parameters (`lerian-common.cfgValue`).
3. `common.datastores` / `common.objectStorage`: dedicated connection masks for this release.
4. `global.<block>.<field>`: the env-wide contract, set once per environment.
5. `global.cloud`: managed-cloud topology preset (`aws` | `gcp` | `azure`).
6. The chart default (in `templates/_helpers.tpl`).

`common.configmap`, `common.secrets` and `worker.configmap` are empty by default. Pinning a native key there shadows the grouped/global parameter for that key.

`manager.extraVolumes`/`extraVolumeMounts` and the `worker.*` equivalents add pod volumes and container mounts, e.g. a private CA bundle for the broker: the app trusts the system certificate pool (there is no CA key for it), so a private CA is supplied as a bundle file plus `SSL_CERT_FILE` in `extraEnvVars`. `manager.extraEnvVars` / `worker.extraEnvVars` (lists of `{name, value|valueFrom}`) are rendered as explicit pod `env:` and win over the ConfigMaps and the Secret. The fail-fast gates count an `extraEnvVars` entry only when it reaches every enabled app pod (set on both `manager` and `worker`), since both binaries need the same configuration.

### Global contract

| Block | Fields | Env keys |
|-------|--------|----------|
| `global.env` | `name` | `ENV_NAME`, default of `OTEL_RESOURCE_DEPLOYMENT_ENVIRONMENT` |
| `global.datastores.postgres` | `host`, `port`, `user`, `name`, `ssl`, `replicaHost` | `POSTGRES_HOST/PORT/USER/NAME/SSLMODE`, `POSTGRES_REPLICA_*` |
| `global.datastores.redis` | `host` (`host:port`) | `REDIS_HOST` |
| `global.objectStorage.sta` | `endpoint`, `region`, `bucket`, `usePathStyle` | `TRANSFER_S3_ENDPOINT`, `TRANSFER_S3_REGION`, `TRANSFER_OBJECT_STORAGE_BUCKET`, `TRANSFER_S3_PATH_STYLE` |
| `global.objectStorage.staAuditExports` | `endpoint`, `region`, `bucket`, `usePathStyle` (default to `sta`, except the bucket) | `AUDIT_EXPORT_GENERATOR_S3_*` |
| `global.objectStorage.reporter` | `bucket` (required when the worker is enabled; same store as `sta`; read-only `s3:GetObject` on the Reporter's report objects: `reports/*` in single-tenant, `*/reports/*` in multi-tenant) | `REPORTER_OBJECT_STORAGE_BUCKET` |
| `global.auth` | `enabled`, `host` | `PLUGIN_AUTH_ENABLED`, `PLUGIN_AUTH_HOST` |
| `global.streaming` | `brokers`, `tlsEnabled`, `saslMechanism`, `saslUsername`, `saslAllowPlaintext`, `compression`, `requiredAcks`, `batchLingerMs`, `importantEmitTimeoutMs`, `topicAutoProvision` | `STREAMING_*` transport keys + `STREAMING_TOPIC_AUTO_PROVISION` |
| `global.multiTenant` | `enabled`, `url`, `redisHost`, `redisPort`, `redisTls`, `redisCaCert` | `MULTI_TENANT_*` |
| `global.observability` | `enabled`, `otlpEndpoint`, `deploymentEnvironment`, `allowInsecureOtel` | `ENABLE_TELEMETRY`, `OTEL_EXPORTER_OTLP_ENDPOINT`, `OTEL_RESOURCE_DEPLOYMENT_ENVIRONMENT`, `ALLOW_INSECURE_OTEL` |
| `global.cloud` | `aws` \| `gcp` \| `azure` | TLS/ssl defaults for the masks above |

### Plaintext OTEL to the node-local collector (`ALLOW_INSECURE_OTEL`)

With telemetry on and no explicit endpoint, the pod ships telemetry to the collector on its own node at `http://$(HOST_IP):4317`, in plaintext. lib-observability refuses a plaintext exporter in production unless `ALLOW_INSECURE_OTEL` carries a reason, so the chart sets that variable on the container. The value resolves in this order:

1. `worker.configmap.ALLOW_INSECURE_OTEL` (worker pod only), then `common.configmap.ALLOW_INSECURE_OTEL`
2. `common.security.allowInsecureOtel`
3. `global.observability.allowInsecureOtel`, one value for the whole environment
4. the default reason, `node-local collector on the pod's own node`

`null` counts as unset. An empty string is an explicit refusal, and the app then refuses the plaintext exporter in production. The configmap value also lands in the ConfigMap, so it also reaches the app when you point at an explicit plaintext endpoint.

A key in the pod's `extraEnvVars` or a non-empty `common.secrets.ALLOW_INSECURE_OTEL` in the chart's own Secret is the legacy route, and the chart then adds no entry of its own. The Secret counts only while nothing in the order above is set: a configmap, knob or global value, a refusal included, keeps the chart's entry, which wins over the Secret. With `useExistingSecret: true` the chart cannot see the Secret, so the container entry overrides any `ALLOW_INSECURE_OTEL` held there; set `common.configmap.ALLOW_INSECURE_OTEL` instead. This needs `lerian-common-helm` 2.7.0 or later, which the chart depends on.

### Environment classes

| `ENV_NAME` | Effect |
|------------|--------|
| `production` (default) | The app's production gates: `POSTGRES_PASSWORD`, no `sslmode=disable`, transfer bucket; Swagger forced off. The chart mirrors them as render failures. |
| `development`, `develop`, `dev`, `local`, `test` | Development class: `PLUGIN_AUTH_ENABLED=false` is accepted (it is the chart default there), object-storage encryption may be `none`, dev-only bundles allowed. The license is still required. |
| anything else (e.g. `staging`) | Not production (no production gates; the license is still required), but inbound auth stays mandatory (`PLUGIN_AUTH_ENABLED` defaults to `true`), streaming needs TLS + SASL, `none` encryption is refused, and dev-only bundles are refused. In multi-tenant mode `ENV_NAME` must be `development`, `staging` or `production`. |

### Grouped parameters and defaults

Shared (`common.*`):

| Parameter | Env key | Default |
|-----------|---------|---------|
| `app.logLevel` / `configApiEnabled` | `LOG_LEVEL` / `CONFIG_API_ENABLED` | `info` / unset (app: `true`) |
| `app.systemplaneEnabled` / `circuitBreakerEnabled` | `SYSTEMPLANE_ENABLED` / `CIRCUIT_BREAKER_ENABLED` | `false` / `false` |
| `app.infraConnectTimeoutSec` | `INFRA_CONNECT_TIMEOUT_SEC` | `30` |
| `server.address` | `SERVER_ADDRESS` | `0.0.0.0:<manager.containerPort>` (worker: `0.0.0.0:<worker.port>`) |
| `server.bodyLimitBytes` / `tlsTerminatedUpstream` | `HTTP_BODY_LIMIT_BYTES` / `TLS_TERMINATED_UPSTREAM` | `104857600` / `false` |
| `server.tlsCertFile` / `tlsKeyFile` | `SERVER_TLS_CERT_FILE` / `SERVER_TLS_KEY_FILE` | unset (both or neither) |
| `server.trustedProxies` | `SERVER_TRUSTED_PROXIES` | `""` (trust no proxy) |
| `cors.allowedOrigins` / `allowedMethods` / `allowedHeaders` | `CORS_ALLOWED_ORIGINS` / `CORS_ALLOWED_METHODS` / `CORS_ALLOWED_HEADERS` | `""` / `GET,POST,PUT,PATCH,DELETE,OPTIONS` / `Origin,Content-Type,Accept,Authorization,X-Request-ID,X-Idempotency` |
| `cors.exposeHeaders` / `allowCredentials` | `CORS_EXPOSE_HEADERS` / `CORS_ALLOW_CREDENTIALS` | `""` / `false` |
| `security.allowInsecureTls` | `ALLOW_INSECURE_TLS` (Postgres) | `true` only with the bundled Postgres, else `false` |
| `security.allowInsecureRedis` | `ALLOW_INSECURE_REDIS` (the installation's Valkey) | `true` only with the bundled Valkey, else `false` |
| `security.allowCorsWildcard` | `ALLOW_CORS_WILDCARD` | unset (an origin `*` is refused at render without it) |
| `security.allowInsecureOtel` | `ALLOW_INSECURE_OTEL` | unset |
| `licenseFile.existingSecret` | `LICENSE_FILE_PATH` (`/etc/lerian/license/license`) | unset (then `LICENSE_KEY`) |
| `objectStorageSse.transfer` / `auditExports` | `TRANSFER_OBJECT_STORAGE_SSE_ALGORITHM` / `AUDIT_EXPORT_GENERATOR_S3_SSE_ALGORITHM` | `AES256` / `AES256` (`none` only in a development-class environment) |
| `postgres.maxOpenConns` / `maxIdleConns` / `connMaxLifetimeMins` / `connMaxIdleTimeMins` / `connectTimeoutSec` | `POSTGRES_MAX_OPEN_CONNS` / `..._MAX_IDLE_CONNS` / `..._CONN_MAX_LIFETIME_MINS` / `..._CONN_MAX_IDLE_TIME_MINS` / `..._CONNECT_TIMEOUT_SEC` | `25` / `5` / `30` / `5` / `10` |
| `redis.caSecret` `{name, key}` | the file `/etc/br-sta/tls/valkey-ca.pem` | unset (system trust) |
| (global.streaming.topicAutoProvision) | `STREAMING_TOPIC_AUTO_PROVISION` | `true` (lib-streaming: both binaries create `lerian.streaming.br-sta` + `.dlq` at boot when the principal has CreateTopics; a denied create is a WARN, not a boot failure. `false` for IaC-provisioned topics, which must then exist first) |
| `streaming.cloudeventsSource` / `clientId` | `STREAMING_CLOUDEVENTS_SOURCE` / `STREAMING_CLIENT_ID` | unset (the app pins `br-sta`; any other ce-source is refused) |
| `streaming.cbFailureRatio` / `cbMinRequests` / `cbTimeoutSec` / `closeTimeoutSec` | `STREAMING_CB_FAILURE_RATIO` / `STREAMING_CB_MIN_REQUESTS` / `STREAMING_CB_TIMEOUT_S` / `STREAMING_CLOSE_TIMEOUT_S` | unset (app defaults) |
| (global.auth.enabled) | `PLUGIN_AUTH_ENABLED` | `false` in a development-class env, `true` elsewhere |
| `auth.trustedProxies` | `TRUSTED_PROXIES` (lib-auth client-IP forwarding) | `""` |
| `identity.declarationEnabled` / `host` / `m2mClientId` | `IDP_DECLARATION_ENABLED` / `IDP_HOST` / `IDP_M2M_CLIENT_ID` | `false` / unset / unset |
| `multiTenant.maxTenantPools` / `idleTimeoutSec` / `timeoutSec` / `cacheTtlSec` / `connectionsCheckIntervalSec` | `MULTI_TENANT_MAX_TENANT_POOLS` / `..._IDLE_TIMEOUT_SEC` / `MULTI_TENANT_TIMEOUT` / `..._CACHE_TTL_SEC` / `..._CONNECTIONS_CHECK_INTERVAL_SEC` | `100` / `300` / `30` / `120` / `30` (only with multi-tenancy) |
| `multiTenant.circuitBreakerThreshold` / `circuitBreakerTimeoutSec` / `allowInsecureHttp` | `MULTI_TENANT_CIRCUIT_BREAKER_THRESHOLD` / `..._TIMEOUT_SEC` / `MULTI_TENANT_ALLOW_INSECURE_HTTP` | `5` / `30` / `false` (only with multi-tenancy; `true` only in a development-class environment) |
| `observability.serviceName` / `libraryName` | `OTEL_RESOURCE_SERVICE_NAME` / `OTEL_LIBRARY_NAME` | unset (each binary seeds `br-sta-manager` / `br-sta-worker`) |
| `swagger.enabled` / `host` / `schemes` | `SWAGGER_ENABLED` / `SWAGGER_HOST` / `SWAGGER_SCHEMES` | `false` / unset / unset |
| `credentials.masterKeyVersion` | `MASTER_KEY_VERSION` | `v1` |
| `bacen.environment` | `BACEN_ENVIRONMENT` | `homologation` |
| `sta.scheme` / `fileHost` / `passwordHost` | `STA_SCHEME` / `STA_FILE_HOST` / `STA_PASSWORD_HOST` | unset (the bundled mock when `mockSta.enabled`); dev/test only |
| `transfer.schedulerEnabled` / `inboundEnabled` | `TRANSFER_SCHEDULER_ENABLED` / `TRANSFER_INBOUND_ENABLED` | `true` / `false` |
| `transfer.maxFileSizeBytes` / `inboundMaxFileSizeBytes` / `inboundExtractMaxExpansionRatio` / `inboundExtractMaxExtractedBytes` | `TRANSFER_MAX_FILE_SIZE_BYTES` / `TRANSFER_INBOUND_MAX_FILE_SIZE_BYTES` / `TRANSFER_INBOUND_EXTRACT_*` | unset (app defaults: 5 GiB / 5 GiB / 100 / 5 GiB) |
| `transfer.chunkSizeBytes` / `maxAttempts` / `ttlHours` / `pollIntervalSeconds` / `workerConcurrency` | `TRANSFER_CHUNK_SIZE_BYTES` / `TRANSFER_MAX_ATTEMPTS` / `TRANSFER_TTL_HOURS` / `TRANSFER_POLL_INTERVAL_SECONDS` / `TRANSFER_WORKER_CONCURRENCY` | unset (app defaults) |

The `cors` group renders the `CORS_*` keys the image reads. An empty origin list is the chart default; set `cors.allowedOrigins` to the real UI origins in production.

Worker-only (`worker.*`, rendered into the worker ConfigMap):

| Parameter | Env key | Default |
|-----------|---------|---------|
| `scheduler.enabled` | `SCHEDULER_ENABLED` | `true` (BACEN verdict polling + maintenance jobs) |
| `scheduler.filingSweepEnabled` | `SCHEDULER_FILING_SWEEP_ENABLED` | `false` (a deliberate decision: it auto-closes stranded reporter filings) |
| `scheduler.filingSweepAgeMinutes` | `SCHEDULER_FILING_SWEEP_AGE_MINUTES` | unset (app: `120`). A **safety** knob: do not tune it down to make the sweep responsive |
| `scheduler.{leaderTtlSeconds,heartbeatSeconds,retentionIntervalHours,quarantineRetentionDays,filingSweepIntervalMinutes,filingSweepBatchLimit}` | `SCHEDULER_*` | unset (app defaults) |
| `credentials.recoveryOnBoot` | `CREDENTIALS_RECOVERY_ON_BOOT` | `true` |
| `auditVerifier.enabled` / `intervalHours` / `sampleRows` | `AUDIT_VERIFIER_ENABLED` / `AUDIT_VERIFIER_INTERVAL_HOURS` / `AUDIT_VERIFIER_SAMPLE_ROWS` | `true` / unset / unset |
| `auditExportGenerator.intervalSec` / `batchSize` / `objectPrefix` | `AUDIT_EXPORT_GENERATOR_*` | unset (app defaults) |

A key the image does not read is not modeled. The `common.configmap`, `common.secrets` and `worker.configmap` escape hatches render any other key verbatim, and a retired key left there is inert: the image ignores it. Not rendered either: the composite DSN forms (`DB_CONNECTION_STRING`, `REDIS_URL`), `LICENSE_SERVICE_ADDRESS` (reserved, not consumed) and `MIGRATIONS_PATH` (the Job sets it).

### Secrets

| Key | Required when |
|-----|---------------|
| `MASTER_KEYS` | With `MASTER_KEY_PROVIDER` `envvar` or blank (not `aws-kms`). Comma-separated `version:<hex AES key>` (32 bytes: `openssl rand -hex 32`). `MASTER_KEY_VERSION` must name one of the versions. Replacing a key makes every stored credential undecryptable: add a new version instead |
| `POSTGRES_PASSWORD` | External Postgres in production, and always for the migrations Job |
| `POSTGRES_REPLICA_PASSWORD` | Optional (replica with its own password) |
| `REDIS_PASSWORD` | Always (the installation's Valkey; the image refuses a blank password) |
| `LICENSE_KEY` | Every environment, unless `common.licenseFile.existingSecret` is set |
| `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY` | The object store needs static credentials (not with IRSA / workload identity) |
| `STREAMING_SASL_PASSWORD` / `STREAMING_TLS_CA_CERT` | SASL mechanism set / broker CA not in the system pool |
| `IDP_M2M_CLIENT_SECRET` | `identity.declarationEnabled` |

`common.secrets` builds a Secret from values: it is for development. In production keep every credential in a Secret the chart does not own (`common.secretRefs` or `common.useExistingSecret`); the render refuses a credential in a ConfigMap or as a literal `extraEnvVars` value.

The Deployments list the shared ConfigMap before the Secret in `envFrom`, so a Secret key wins over a shared ConfigMap key of the same name.

To take a single key from a Secret the chart does not manage (ESO/Vault), use `common.secretRefs.<KEY>: {name, key[, optional]}` instead of `common.secrets.<KEY>`: it renders a `secretKeyRef` env entry on the manager and worker pods (a component's own `extraEnvVars` entry of the same name wins), counts as set for the fail-fast gates, and `common.secretRefs.POSTGRES_PASSWORD` also feeds the migrations Job (the Secret must exist before the hook runs).

### Fail-fast gates

The render fails with the exact value to set (mirroring the image's boot validation) when:

- `MASTER_KEYS` is missing, malformed (not `version:key`, or not hex), or `MASTER_KEY_VERSION` is not one of its versions; `MASTER_KEY_PROVIDER` is set to anything but `envvar`, `aws-kms` or blank; with `aws-kms`, `KMS_AWS_KEY_ROLE_ARN` or `KMS_AWS_KEY_NAMESPACE` is missing from `common.configmap` (set them, and `AWS_REGION`, in `common.configmap`), or the manager or worker image is below `1.7.0-beta.8`; `MASTER_KEY_PROVIDER`, `KMS_AWS_KEY_ROLE_ARN` or `KMS_AWS_KEY_NAMESPACE` is set anywhere but `common.configmap` (`worker.configmap`, either pod's `extraEnvVars`, `common.secretRefs`, `common.secrets`); a `@digest` suffix on a tag is ignored by the image check;
- `PLUGIN_AUTH_ENABLED` is `false` outside a development-class environment, or `true` without `PLUGIN_AUTH_HOST`;
- `POSTGRES_HOST`, `REDIS_HOST` or `REDIS_PASSWORD` are empty (both tenancy modes: the installation's Postgres and Valkey);
- neither `LICENSE_KEY` nor `common.licenseFile.existingSecret` is set (every environment);
- an object-storage encryption value is not `AES256` or `none`, or is `none` outside a development-class environment;
- production lacks `POSTGRES_PASSWORD` or the transfer bucket, or uses `sslmode=disable`; the worker lacks the transfer bucket in any environment;
- single-tenant has no `STREAMING_BROKERS`; outside a development-class environment the broker leg lacks TLS or a SASL mechanism, or `STREAMING_SASL_ALLOW_PLAINTEXT` is `true`; `STREAMING_CLOUDEVENTS_SOURCE` is anything but `br-sta`;
- multi-tenancy is on without the Tenant Manager URL, its Redis host, the service API key or inbound auth; `ENV_NAME` is not `development`, `staging` or `production`; outside a development-class environment, Postgres is not on TLS (`require`, `verify-ca` or `verify-full`), an S3 endpoint is not `https://`, `MULTI_TENANT_REDIS_TLS` is not `true`, or `ALLOW_INSECURE_REDIS` is `true`; the manager or worker image is below `1.5.0-rc.10`, the first that isolates tenants;
- the declaration publisher is on without its host / client id / client secret, or the server TLS cert/key are not set together;
- a credential is set in `common.configmap`, `worker.configmap` or as a literal `extraEnvVars` value: credentials come from a Secret (`common.secretRefs`, `common.useExistingSecret`, or `common.secrets` for development);
- a probe, the grace period, `HEALTH_PORT` or `SHUTDOWN_*` is set in the values (the health preset owns them), an explicit image tag is below `1.5.0-rc.6` (a beta compares below it); an explicit migrations tag is below the app image (the higher of the manager and worker tags); or a retired Valkey TLS key (`global.datastores.redis.tls`, `common.datastores.redis.tls`, `REDIS_TLS`) is set to anything but `true` while `ALLOW_INSECURE_REDIS` resolves false.

A value supplied through `extraEnvVars` (or `common.secretRefs`, which reaches both pods) satisfies the gate only when it is set, with the same value, on both `manager.extraEnvVars` and `worker.extraEnvVars` (or the worker is disabled). An empty literal for a required key in either pod's `extraEnvVars` fails the render, since it would override the ConfigMap/Secret for that pod. With `common.useExistingSecret`, the gates skip the Secret keys.

### Health, rollout and tenancy

Probes, `HEALTH_PORT` (8099), the drain and the grace period come from the `lerian-common` health preset: the image serves readiness only on `HEALTH_PORT` (`/health`, `/readyz`) and, on the main port, only `/health` and `/version`. The `health` port is a ClusterIP Service port of the manager and is never an Ingress backend; the worker has no Service. The manager rolls with `RollingUpdate`; `manager.health.singleton: true` gives it `Recreate`, one replica and no HPA or PDB. The worker is a singleton: one replica, `Recreate`. Tune only `health.drainSeconds` and `health.shutdownSeconds`.

One image serves both tenancy modes (`global.multiTenant.enabled` → `MULTI_TENANT_ENABLED`). Multi-tenant mode takes each client's brokers, database and buckets from the Tenant Manager and still uses the installation's Postgres and Valkey. The init container waits only for Postgres, the one startup dependency; Valkey, the broker and the buckets are reported by the pod, never awaited.

A signed license file is mounted as a directory at `/etc/lerian/license` from `common.licenseFile.existingSecret` (key `license`) and wins over `LICENSE_KEY`. The Valkey CA is mounted from `common.redis.caSecret` at `/etc/br-sta/tls/valkey-ca.pem`, the path the image reads; the image dials Valkey over TLS unless `ALLOW_INSECURE_REDIS` is `true`.

---

## Integration with br-sisbajud

br-sisbajud is an STA client: it submits its return files through `POST /v1/transfers`, reads the inbound files br-sta downloads into the transfer bucket, and consumes br-sta's business facts on `lerian.streaming.br-sta`. Wire the two charts with the same values:

| br-sisbajud | br-sta |
|-------------|--------|
| `global.objectStorage.sta.bucket` (→ `STA_INBOUND_BUCKET` / `TRANSFER_OBJECT_STORAGE_BUCKET`) | `global.objectStorage.sta.bucket` (→ `TRANSFER_OBJECT_STORAGE_BUCKET`) — the same bucket |
| `STA_OBJECT_STORAGE_ENDPOINT` (defaults to its S3 endpoint) | `global.objectStorage.sta.endpoint` — the same S3 backend |
| `brSisbajud.sta.transfersBaseUrl` | `http://<fullname>-manager.<namespace>.svc.cluster.local:4028` (printed in NOTES) |
| `brSisbajud.sta.consumerEnabled` + `brSisbajud.sta.stream` (it never falls back to `global.streaming`) | the same brokers in `global.streaming` (delivery has no off switch); the topics `lerian.streaming.br-sta` and `.dlq` must exist (br-sta creates them when `topicAutoProvision` is on and its principal has CreateTopics) |
| `STA_CLIENT_ID` / `STA_CLIENT_SECRET` (m2m bearer from `global.auth.host`) | the same plugin-access-manager (`global.auth.host`) |

---

## Detached migrations

`migrations.enabled` (default `true`) runs `ghcr.io/lerianstudio/br-sta-migrations` (golang-migrate) in **both** tenancy modes, against the installation's database (leases, systemplane and the boot checks live there). In multi-tenant mode the Tenant Manager applies each client's schema from the migrations bucket; this chart does not. The Job follows the app's resolved Postgres connection; `migrations.postgres.*` overrides it field by field.

- **External Postgres**: a Helm **pre-install/pre-upgrade** + ArgoCD **PreSync** hook Secret (`hook-weight: -2`) and Job (`-1`), so the app never boots unmigrated under either tool. Helm deletes both after the hook phase succeeds; ArgoCD keeps the Secret until the next hook run (`BeforeHookCreation`). The password comes from that Secret, `migrations.useExistingSecret`, or the app's existing Secret (`common.useExistingSecret`).
- **Bundled Postgres**: the database is created in the same sync, so the Job is a regular resource created with the release; its initContainer waits for Postgres and the password comes from the subchart Secret.

The Job is named after a hash of its spec (`<fullname>-migrations-<hash>`): a new image tag is a new Job, so the immutable `spec.template` never blocks an upgrade under Helm or ArgoCD. The pod is hardened (non-root, read-only rootfs, drop ALL, no service-account token) and carries native-sidecar mesh annotations.

## Bundled infrastructure (development only)

> **Bundled infrastructure is for development and quickstart only. Production installs must use external, managed infrastructure.** Production means external, managed infrastructure: PostgreSQL with TLS, Valkey, Kafka/Redpanda with TLS, S3 object storage and the real BACEN/Nuclea STA upstream. The bundled `postgresql`, `valkey`, `seaweedfs` and `redpanda` subcharts and `mockSta` exist for development, POC and quickstart. The render refuses Redpanda and the mock STA in a production-like environment and only warns (NOTES) for the others, but none of them is supported in production.

`values-dev.yaml` is a self-contained dev / evaluation install:

```console
$ kubectl create namespace sta-dev
$ kubectl create secret generic br-sta-license -n sta-dev --from-file=LICENSE_KEY=./br-sta.license
$ helm dependency update charts/br-sta
$ helm install br-sta charts/br-sta -f charts/br-sta/values-dev.yaml -n sta-dev \
    --set-json 'common.secretRefs={"LICENSE_KEY":{"name":"br-sta-license","key":"LICENSE_KEY"}}'
```

The key is read from a file into a Secret, so it never lands in shell history or process arguments; `common.secretRefs.LICENSE_KEY` overrides the dev placeholder.

`values-dev.yaml` carries a placeholder license key so it renders; the pods do not boot until a real `LICENSE_KEY` is set.

It bundles, in the release namespace:

| Bundle | Version | Toggle | Mode |
|--------|---------|--------|------|
| postgresql (Bitnami) | 16.3.5 | `postgresql.enabled` + `external: false` | standalone, creates role/db `br_sta` |
| valkey (Bitnami) | 2.4.7 | `valkey.enabled` + `external: false` | standalone |
| seaweedfs | 4.0.393 | `seaweedfs.enabled` | master/volume/filer + S3, **no S3 auth** |
| redpanda | 26.2.4 | `redpandaBundle.enabled` | 1 broker, no TLS, no SASL, no external listener |
| mock STA server | app tag | `mockSta.enabled` | BACEN STA simulator over HTTP; every upload ends in `defaultTerminalStatus` |

It runs with `ENV_NAME=development`: inbound auth off, license still enforced, plaintext datastores and broker allowed, object-storage encryption `none`, streaming on. The declaration publisher and multi-tenancy are off.

### Derived connections

With a bundle enabled and no explicit value (`configmap` > dedicated mask > `global.*` still wins):

| Key | Derived from |
|-----|--------------|
| `POSTGRES_HOST` / `REDIS_HOST` | Bitnami Services; passwords via `secretKeyRef` to the subchart Secrets |
| `TRANSFER_S3_ENDPOINT` (+ audit exports) | `http://<seaweedfs.nameOverride\|seaweedfs>-s3.<release ns>.svc.cluster.local:<s3.port>`, path-style |
| `STREAMING_BROKERS` | `<redpanda.fullnameOverride\|release>.<release ns>.svc.cluster.local.:9093`, injected at the `global.streaming` tier |
| `STA_SCHEME` / `STA_FILE_HOST` / `STA_PASSWORD_HOST` | `http` / `<fullname>-mock-sta.<ns>.svc.cluster.local` (activates the app's mock profile) |

`POSTGRES_SSLMODE` defaults to `disable`, `ALLOW_INSECURE_TLS` to `true` with the bundled Postgres, and `ALLOW_INSECURE_REDIS` to `true` with the bundled Valkey.

### Bootstrap Jobs

- **Buckets** (`<fullname>-seaweedfs-buckets-<hash>`): creates `TRANSFER_OBJECT_STORAGE_BUCKET`, `AUDIT_EXPORT_GENERATOR_S3_BUCKET` and `seaweedfsBuckets.extraBuckets` with `weed shell` (list, create the missing ones, verify).
- **Topics** (`<fullname>-redpanda-topics-<hash>`): creates `redpandaTopics.list` (`lerian.streaming.br-sta`, `.dlq`) with `rpk`. The app also tries to create them at boot while `global.streaming.topicAutoProvision` is on (the default); an existing topic is a silent success.
- **Migrations**: see above.

They are **regular Jobs, not hooks**: the transfer bucket must exist before the pods report ready, so a post-install hook (which `helm install --wait` runs only after the release is Ready) or an ArgoCD PostSync hook would never run. Each is named after a hash of its spec, so a changed spec is a new Job and an unchanged one is not re-run. All are idempotent, non-root with a read-only rootfs (PSS restricted), and carry native-sidecar mesh annotations.

### Production guard

The render **fails** when `redpandaBundle` or `mockSta` is enabled outside a development-class environment: the Redpanda bundle is a single plaintext broker, and with the mock nothing reaches BACEN. The postgresql / valkey / seaweedfs bundles are allowed in any environment, as in the sibling charts, but NOTES.txt warns.

### Caveats

- **Every credential in `values-dev.yaml` is a public dev-only value** (including an all-zero `MASTER_KEYS`). The explicit Postgres/Valkey passwords keep a GitOps render (no Helm `lookup`) stable.
- **S3 auth is OFF** (`seaweedfs.s3.enableAuth: false`). The AWS SDK still signs requests, so `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY` are set to dummy values.
- **Images.** The `bitnami/*` tags that postgresql 16.3.5 / valkey 2.4.7 default to were removed from Docker Hub. The chart pins the same tags from `bitnamilegacy/*` (`postgresql:17.2.0-debian-12-r5`, `valkey:8.0.2-debian-12-r6`) by tag, with `global.security.allowInsecureImages: true`. SeaweedFS and the bucket Job run `chrislusf/seaweedfs:3.93`; Redpanda and the topics Job run `docker.redpanda.com/redpandadata/redpanda:v26.2.3`.
- **The app, worker and migrations images** (`ghcr.io/lerianstudio/br-sta-*`) are public on GHCR: no pull secret is needed. `imagePullSecrets` (default `[]`) is only for a private mirror or registry. **The mock STA image** (`ghcr.io/lerianstudio/mock-sta-server`) is not public: to enable `mockSta`, ask Lerian for read access and name a ghcr.io pull secret in `imagePullSecrets` (or `mockSta.imagePullSecrets`).

{% endraw %}
