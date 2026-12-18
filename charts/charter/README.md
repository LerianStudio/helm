# charter-helm

## Chart Contract

- Chart type: `single-service`
- Required secrets: `charter.secrets.POSTGRES_PASSWORD` (no default; production refuses to boot without it). `charter.secrets.REDIS_PASSWORD` only when Redis/Valkey auth is on. `charter.secrets.MULTI_TENANT_SERVICE_API_KEY` and `charter.secrets.MULTI_TENANT_REDIS_PASSWORD` only when `charter.multiTenant.enabled=true`. Credentials never reach the ConfigMap; `charter.useExistingSecret=true` with `charter.existingSecretName` reads them from a Secret you manage.
- Dependency notes: `lerian-common-helm` (library, no objects of its own) plus PostgreSQL and Valkey, both condition-gated and **disabled by default**: production installs use external ones. Archives are not vendored in git; `helm dependency update` resolves them from `Chart.lock`.
- Production overrides: the three boot requirements below, image tag and pull secrets, ingress host/TLS, resources, autoscaling, `global.datastores` hosts, and every credential above.
- Source/license: Source is in `github.com/LerianStudio/helm/tree/main/charts/charter`. The Charter is a Lerian platform service: every installation has it, with no license key of its own.

Helm chart for the Charter, the service of the Lerian accounting module.

## Install

From the OCI registry:

```sh
helm upgrade --install charter \
  oci://ghcr.io/lerianstudio/charter-helm \
  --namespace charter --create-namespace \
  --values my-values.yaml
```

From a working copy of this repository:

```sh
helm dependency update ./charts/charter
helm upgrade --install charter ./charts/charter \
  --namespace charter --create-namespace \
  --values ./charts/charter/values-template.yaml
```

`values-template.yaml` carries only the keys an install has to decide.

## Production boot requirements

The chart defaults `ENVIRONMENT_NAME` to `production`. In that posture the service refuses to start unless:

1. `charter.trustedProxies` (`TRUSTED_PROXIES`) lists the CIDRs of the proxies in front of it, none broader than a /8.
2. Postgres and Redis connections use TLS: set `global.datastores.postgres.ssl` (never `disable`) and `global.datastores.redis.tls`. The chart renders `require` for an external Postgres and `disable` only for the bundled one. A Redis with a private CA takes its base64 PEM in `charter.configmap.REDIS_CA_CERT` (a certificate is public, so it is not a secret).
3. `charter.secrets.POSTGRES_PASSWORD` is set.
4. Access Manager auth stays on (`global.auth.enabled`, default `"true"`) and `global.auth.host` points at it. With auth off every route is open and, in multi-tenant mode, an unsigned token selects any tenant. Turn it off only in a development install.

In every environment the service also refuses to start without `charter.configmap.MIDAZ_LEDGER_URL` and `charter.configmap.MIDAZ_TRACER_URL`, the absolute http(s) base URLs of the Midaz ledger and of the Tracer it reads. Where the service enforces TLS (the SaaS deployment mode), both must be `https://` unless `ALLOW_INSECURE_TLS` is `true`.

The chart does not repeat these checks: the service names the missing one in its log and the pod does not become Ready.

## Single-tenant (BYOC)

Set the datastore hosts, the secrets and `charter.trustedProxies`. Multi-tenant stays off. Health answers on the internal `health` port (8099): `/health` for liveness and `/readyz` for readiness, never routed by the Ingress.

### Permissions manifest

With no Tenant Manager, a single-tenant Access Manager learns the Charter's permissions only when the service publishes its manifest at boot (lib-auth permission declaration). Turn it on with the Access Manager identity URL and an M2M client pair created for the Charter:

```yaml
global:
  idp:
    host: http://<access-manager-identity>:4001   # IDP_HOST
charter:
  configmap:
    IDP_DECLARATION_ENABLED: "true"
  secrets:
    IDP_M2M_CLIENT_ID: <client-id>
    IDP_M2M_CLIENT_SECRET: <client-secret>
```

`IDP_DECLARATION_ENABLED` defaults to `"false"`; with it on, the service refuses to boot without the pair. Multi-tenant installs leave it off: the Tenant Manager reconciles the manifest into every tenant.

## Multi-tenant (Lerian Cloud)

```yaml
charter:
  multiTenant:
    enabled: true
global:
  multiTenant:
    url: https://<tenant-manager>   # https only
    redisHost: <tenant-events-redis>
  auth:
    enabled: "true"   # the default; never turn it off here
    host: http://<access-manager-auth>:4000
```

Put `MULTI_TENANT_SERVICE_API_KEY` and `MULTI_TENANT_REDIS_PASSWORD` in `charter.secrets` (or the existing Secret). The pod becomes Ready only after one authenticated call to the Tenant Manager succeeds.

## Migrations

`migrations.enabled` (default `true`) renders a Job that applies the installation schema with a dedicated runner image, `ghcr.io/lerianstudio/charter-migrations`, because the service image has no shell and no `migrate`. The Job is an ArgoCD Sync hook and a helm `post-install,post-upgrade` hook, runs in single- and multi-tenant mode, and is safe to re-run. It needs a Postgres host (`global.datastores.postgres.host` or `migrations.postgres.host`).

## Bundled datastores

`postgresql.enabled=true` with `postgresql.external=false` (and the same for `valkey`) deploys in-cluster Postgres and Valkey for evaluation. Their passwords are generated in the subchart Secrets and read from there.
