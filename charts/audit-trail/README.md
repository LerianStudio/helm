# audit-trail-helm

## Chart Contract

- Chart type: `single-service`
- Required secrets: `audit-trail.secrets.POSTGRES_PASSWORD` (no default; production refuses to boot without it). `audit-trail.secrets.REDIS_PASSWORD` only when Redis/Valkey auth is on. `audit-trail.secrets.STREAMING_SASL_PASSWORD` when a broker SASL mechanism is set. `audit-trail.secrets.MULTI_TENANT_SERVICE_API_KEY` and `audit-trail.secrets.MULTI_TENANT_REDIS_PASSWORD` only when `audit-trail.configmap.MULTI_TENANT_ENABLED` is `"true"`. Credentials never reach the ConfigMap; `audit-trail.useExistingSecret=true` with `audit-trail.existingSecretName` reads them from a Secret you manage.
- Dependency notes: `lerian-common-helm` (library, no objects of its own) plus PostgreSQL and Valkey, both condition-gated and **disabled by default**: production installs use external ones. Archives are not vendored in git; `helm dependency update` resolves them from `Chart.lock`.
- Production overrides: the boot requirements below, image tag and pull secrets, ingress host/TLS, resources, replicas, `global.datastores` hosts, `global.streaming` broker, and every credential above.
- Source/license: Source is in `github.com/LerianStudio/helm/tree/main/charts/audit-trail`. audit-trail is a Lerian platform service: every installation has it, with no license key of its own.

Helm chart for audit-trail, the Lerian audit trail service. It ingests the audit events the Lerian products publish, stores them per client and serves them read-only under `/v1/audit-events`.

## Install

From the OCI registry:

```sh
helm upgrade --install audit-trail \
  oci://ghcr.io/lerianstudio/audit-trail-helm \
  --namespace audit-trail --create-namespace \
  --values my-values.yaml
```

From a working copy of this repository:

```sh
helm dependency update ./charts/audit-trail
helm upgrade --install audit-trail ./charts/audit-trail \
  --namespace audit-trail --create-namespace \
  --values ./charts/audit-trail/values-template.yaml
```

`values-template.yaml` carries only the keys a single-tenant install has to decide. The images (`audit-trail` and `audit-trail-migrations`) are internal to `ghcr.io/lerianstudio`: set `audit-trail.imagePullSecrets` to a secret that can read them.

## Production boot requirements

The chart defaults `ENV_NAME` to `production`. The production guards read `ENV_NAME` only: setting `ENVIRONMENT_NAME` alone runs production without them. In that posture the service refuses to start unless:

1. Postgres and Redis connections use TLS (the tenant-events Redis is checked only with `DEPLOYMENT_MODE: "saas"`): set `global.datastores.postgres.ssl` (never `disable`) and `global.datastores.redis.tls`. The chart renders `require` for an external Postgres and `disable` only for the bundled one.
2. `audit-trail.secrets.POSTGRES_PASSWORD` is set.

The service does not check that auth is on. Keep `global.auth.enabled` at its default `"true"` and point `global.auth.host` at the Access Manager: with auth off every route is open and, in multi-tenant mode, an unsigned token selects any client's records. Turn it off only in a development install.

Set `audit-trail.configmap.TRUSTED_PROXIES` to the CIDRs of the proxies in front of the service (none broader than a /8). The service boots without it, but the client address is then not forwarded and an IP allow list matches nothing.

The chart does not repeat these checks: the service names the missing one in its log and the pod does not become Ready.

## Single-tenant

Set the datastore hosts, the secrets, the broker and the pull secret. The role and the database `audit-trail` must already exist, the role owning the database (the first migration creates the `uuid-ossp` extension); `global.externalPostgresDefinitions` creates both with a bootstrap Job, and its role password must equal `audit-trail.secrets.POSTGRES_PASSWORD`. The Job connects with the ssl mode the application resolves and has no root certificate, so with `verify-ca` or `verify-full` it fails: create the role and database yourself. The consumer is on by default (`AUDIT_CONSUMER_ENABLED`): off, the service ingests nothing and still reports healthy, and on with no broker it refuses to boot.

```yaml
global:
  streaming:
    brokers: broker-1:9093,broker-2:9093
    tlsEnabled: true
    saslMechanism: SCRAM-SHA-512
    saslUsername: audit-trail
audit-trail:
  secrets:
    STREAMING_SASL_PASSWORD: <password>
    STREAMING_TLS_CA_CERT: <base64 PEM of a private CA, when the broker uses one>
```

Grants the broker must give the `audit-trail` user: READ, CREATE and DESCRIBE on `lerian.streaming.audit.recorded`; WRITE, CREATE and DESCRIBE on `lerian.streaming.audit-trail.dlq`; READ on the consumer group `audit-trail`. Each product that publishes needs WRITE and DESCRIBE on the first topic. Topic partitions limit how many replicas read: with one partition one replica reads and the other stands by.

`AUDIT_CONSUMER_SOURCES` (comma-separated product names) restricts ingestion to those products. `STREAMING_ENABLED` and `OUTBOX_ENABLED`, both `"true"`, make the service record who read the trail. That also needs WRITE on `lerian.streaming.audit.recorded` and WRITE, CREATE and DESCRIBE on `lerian.streaming.audit-trail`, or those records are refused and lost after the outbox retries. `STREAMING_ENABLED` without `OUTBOX_ENABLED` refuses to boot.

A single-tenant Access Manager does not receive this service's permissions: register the resource `audit` of the application `audit-trail` with the actions `read` and `export`.

## Multi-tenant

```yaml
global:
  multiTenant:
    url: https://<tenant-manager>   # https only
    redisHost: <tenant-events-redis>   # no port
    redisTls: true
audit-trail:
  configmap:
    MULTI_TENANT_ENABLED: "true"
    POSTGRES_MAX_OPEN_CONNS: "5"
  secrets:
    MULTI_TENANT_SERVICE_API_KEY: <key>
    MULTI_TENANT_REDIS_PASSWORD: <password>
```

Each client's records go to the client's own database and its audit events are read from the client's own broker, both named by the Tenant Manager: no broker is set here. `audit-trail.configmap.STREAMING_TLS_ENABLED: "true"` and `audit-trail.secrets.STREAMING_TLS_CA_CERT` give a private CA (`global.streaming.tlsEnabled` has no effect without a broker); `DEPLOYMENT_MODE: "saas"` refuses a connection without TLS. The installation database is still required at boot. `POSTGRES_MAX_OPEN_CONNS` is per client and per replica: lower it. The Tenant Manager creates each client's tables from the published migration files, not from this chart. Keep `STREAMING_ENABLED` `"false"`.

## Health and shutdown

`/health`, `/readyz` and `/metrics` answer on the API port (8080) and nowhere else. Never route `/metrics` or `/readyz` through the Ingress: the ingress path is `/v1`, and the Ingress is off by default. On SIGTERM the pod keeps serving for `health.drainSeconds` (15), then has `health.shutdownSeconds` (30) to finish its requests and the consumer; the grace period is their sum plus 10. Two fixed replicas are safe (one consumer group, and an insert that ignores a repeated event id). There is no autoscaler: ingestion is bounded by partitions and PostgreSQL, not by CPU.

## Migrations

`migrations.enabled` (default `true`) renders a Job that applies the installation schema with a dedicated runner image, `ghcr.io/lerianstudio/audit-trail-migrations`, because the service image has no shell and no `migrate`. The Job is an ArgoCD Sync hook and a helm `post-install,post-upgrade` hook, runs in single- and multi-tenant mode, and is safe to re-run with the same or a newer runner; when rolling back across a release that added a migration, set `migrations.enabled=false` (the schema stays ahead and is additive). A pod that consumes before the Job finishes retries the record: a missing table is not dead-lettered. The runner defaults to the service tag, so the schema and the service move together. `SYSTEMPLANE_ENABLED: "true"` needs the systemplane table at boot, which migration 000003 creates after the pods are ready: on a fresh database install with it off (or without `--wait`) and turn it on once the Job has run. It needs a Postgres host (`global.datastores.postgres.host` or `migrations.postgres.host`).

## Bundled datastores

`postgresql.enabled=true` with `postgresql.external=false` (and the same for `valkey`) deploys in-cluster Postgres and Valkey for evaluation, together with `audit-trail.configmap` `ENV_NAME: "development"`, `ALLOW_INSECURE_TLS: "true"`, `PLUGIN_AUTH_ENABLED: "false"` and `AUDIT_CONSUMER_ENABLED: "false"`; never use these in production. Their passwords are generated in the subchart Secrets and read from there.

## Limits

Exports (`/v1/audit-exports`) answer 501 in the release this chart pins. `CORS_*` variables have no effect: the API is server to server. Any other variable the service reads can be added under `audit-trail.configmap`; a variable that carries a credential goes under `audit-trail.secrets`.
