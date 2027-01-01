# br-ccs Helm Chart

Helm chart for **br-ccs** — Lerian's Go service for the BACEN **CCS (Cadastro de
Clientes do Sistema Financeiro Nacional)** regulatory integration. It computes the
daily delta of customer relationships, renders the BACEN XML layouts, transmits
via **STA**, and reconciles the responses, honoring judicial secrecy
(liminares / LC 105) and LGPD. The image runs in two tenancy modes, described
below.

- Chart name: `br-ccs-helm`
- Chart type: `single-service`

## Chart Contract

- Chart type: `single-service`
- Required secrets: `brCcs.secrets.CCS_CRYPTO_MASTER_KEY` (AES-256-GCM, 64 hex chars; refused with `MASTER_KEY_PROVIDER=aws-kms`), `brCcs.secrets.LICENSE_KEY` and, with auth on (the default), the Reporter and STA M2M client credentials. The chart refuses to render without them (see [Boot contract](#boot-contract)). The master key is a deploy secret in both modes: it reaches the container through the chart Secret, or through the Secret named by `brCcs.existingSecretName` with `brCcs.useExistingSecret: true`, never through the ConfigMap. `POSTGRES_PASSWORD` and `REDIS_PASSWORD` are single-sourced from the bundled `<release>-{postgresql,valkey}` Secrets via `secretKeyRef` when those subcharts are enabled; supply them (or `<subchart>.auth.existingSecret`) for external infra. See `docs/helm-chart-standard.md`.
- Dependency notes: Bundled PostgreSQL and Valkey subcharts are used unless external services are configured. No MongoDB.
- Production overrides: Disable the bundled subcharts (`<subchart>.enabled=false`, `.external=true`), set `POSTGRES_HOST`/`REDIS_HOST`, and supply secrets via a secrets manager or `brCcs.useExistingSecret`; override image tags, ingress, resources, and integration endpoints (STA/Reporter).
- Source/license: Source is in `github.com/LerianStudio/helm`; chart license is Elastic License 2.0. The br-ccs service itself is proprietary (Lerian Studio).

## TL;DR

The br-ccs image (`ghcr.io/lerianstudio/br-ccs`) is not public. Before installing, ask Lerian for read access,
create a ghcr.io pull secret in the namespace you install into and list it under `brCcs.imagePullSecrets` in
`my-values.yaml` (created by the first command below), or the pods stay in `ImagePullBackOff`. See
[Image registry and pull credential](docs/UPGRADE-1.1.2.md#image-registry-and-pull-credential).

```bash
cp charts/br-ccs/values-template.yaml my-values.yaml   # fill every REQUIRED field
helm dependency build charts/br-ccs
helm install br-ccs charts/br-ccs -f my-values.yaml \
  --set brCcs.secrets.CCS_CRYPTO_MASTER_KEY=$(openssl rand -hex 32)
```

The render fails, naming the variable, until every value the app needs at boot is set.

## Service topology

| Aspect | Value |
|--------|-------|
| Container port / Service port | `4030` (`SERVER_ADDRESS=:4030`) |
| Service type | `ClusterIP` |
| Run mode | Single Deployment, `CCS_RUN_MODE=all` (API + workers) |
| Health port | `8099`, an internal Service port named `health` (ClusterIP only: it is unauthenticated, so a LoadBalancer or NodePort Service omits it), never behind the Ingress |
| Startup / liveness probe | `GET /health` on the health port |
| Readiness probe | `GET /readyz` on the health port |
| Persistence | PostgreSQL (no MongoDB); none in multi-tenant mode |
| Cache / idempotency | Redis / Valkey |

The probes, `HEALTH_PORT`, the shutdown timings, the grace period, the rollout
strategy and the PodDisruptionBudget come from the `lerian-common` health preset
(`brCcs.health.stack: go`); they are not values, and the chart refuses
`brCcs.pdb`, `brCcs.deploymentUpdate` and any probe or grace-period override.
The chart requires an image that serves `/readyz` on the health port.

## Tenancy modes

One image, two modes, chosen by `brCcs.multiTenant.enabled`.

| | Single-tenant (default) | Multi-tenant |
|---|---|---|
| Who it serves | One client per installation | Each request's client, resolved by the Tenant Manager |
| Database | Installation PostgreSQL, opened at boot | None: each client's database comes from the Tenant Manager |
| Migrations | `brCcs.migrations` Job (hook) | No Job: the Tenant Manager applies each client's migrations |
| Init container | Waits for PostgreSQL | None |
| Streaming | `STREAMING_BROKERS` required (global.streaming or `brCcs.configmap`), source `br-ccs`; outside development the app also requires TLS and SASL, and the render refuses a broker leg without them (`STREAMING_TLS_ENABLED`, `STREAMING_SASL_MECHANISM`, `STREAMING_SASL_USERNAME`, `brCcs.secrets.STREAMING_SASL_PASSWORD`) | Rendered by none: each client brings its own brokers |
| Client credentials | `REPORTER_*`, `STA_*` and `CRM_*` pairs in `brCcs.secrets` | Read per client from the AWS Secrets Manager (`tenants/<env>/<client>/br-ccs/m2m/<target>/credentials`) |

Multi-tenant mode renders the whole `MULTI_TENANT_*` group and the render
refuses it without: `MULTI_TENANT_URL` and `MULTI_TENANT_REDIS_HOST` (or
`global.multiTenant.url` and `.redisHost`), `brCcs.secrets.MULTI_TENANT_SERVICE_API_KEY`,
`brCcs.configmap.AWS_REGION` (the Secrets Manager region), and an environment the
tenant lookup accepts: `ENVIRONMENT_NAME`, else `ENV_NAME`, must be `development`,
`staging` or `production` (set `ENVIRONMENT_NAME` when `ENV_NAME` is another name).
It also refuses `PLUGIN_AUTH_ENABLED=false` and fixed `REPORTER_TEMPLATE_ID_*`
values (use `REPORTER_TEMPLATE_NAME_*`). Disable the bundled PostgreSQL subchart
in this mode (`postgresql.enabled=false`): the image does not open it.
The bundled Valkey serves no TLS, and the app refuses plaintext Redis in multi-tenant mode outside a development `ENV_NAME` (`development`, `develop`, `dev`, `local`, `test`): the render refuses the bundled Valkey there, so set `valkey.enabled=false` and point `REDIS_HOST` at a Valkey with TLS. Outside development the buckets default to `OBJECT_STORAGE_STA_DISABLE_SSL` and `OBJECT_STORAGE_CCS_DISABLE_SSL` `"false"` and the tenant-event Redis to `MULTI_TENANT_REDIS_TLS` `"true"`; the render refuses the plaintext values, an `http://` `OBJECT_STORAGE_STA_ENDPOINT` or `OBJECT_STORAGE_CCS_ENDPOINT` on a bound bucket, and an `http://` `PLUGIN_AUTH_HOST`, which the app refuses at boot.

AWS credentials for the Secrets Manager come from IRSA on EKS
(`brCcs.serviceAccount.annotations`), or from the IAM Roles Anywhere sidecar
(`aws.rolesAnywhere.*`, off by default, the same block the other charts use).

## Dependencies

All bundled subcharts are `.enabled`-gated. For BYOC / production, disable them
and point the app at external infrastructure (see `values-template.yaml`).

| Subchart | Version | Repository |
|----------|---------|------------|
| postgresql | 16.3.5 | https://charts.bitnami.com/bitnami |
| valkey | 2.4.7 | oci://registry-1.docker.io/bitnamicharts |

## Configuration

Non-secret configuration lives under `brCcs.configmap`; credentials and keys
under `brCcs.secrets`. Optional knobs not modeled explicitly can be set via
`brCcs.extraEnvVars`. `LICENSE_FILE_PATH` is not modeled: the chart mounts no
license file, so use `LICENSE_KEY`.

### Boot contract

The app refuses to boot on a set of values. The chart runs the same
checks at render time (`templates/_validate.tpl`), so `helm template` and
`helm install` fail with the variable to fix instead of a pod that crash-loops.
A value in `brCcs.extraEnvVars` counts as set, except a credential the chart
Secret renders (passwords, `LICENSE_KEY`, `CCS_CRYPTO_MASTER_KEY`, `*_CLIENT_SECRET`,
`*_SECRET_KEY`, `STREAMING_SASL_PASSWORD`, …): set there, it fails the
render, because `extraEnvVars` is rendered into the ConfigMap in plaintext. Put it in
`brCcs.secrets`. Ids, access-key ids and CA certificates are not refused.

| Value | Rule |
|-------|------|
| `ENV_NAME` | `production`, `staging`, `uat` or `local` as written, or a development name in any case. Anything else (`homolog`, `Production`) is refused by the app logger. |
| `CIRCUIT_BREAKER_ENABLED`, `CCS_DETAIL_MESSAGE_EMIT_ENABLED` | Exactly `"true"` or `"false"`: the app refuses `"1"`, `"t"` or `"TRUE"`. |
| `PLUGIN_AUTH_ENABLED` | Default `"true"`. `"false"` only in single-tenant mode with a development `ENV_NAME` (`development`, `develop`, `dev`, `local`, `test`). |
| `PLUGIN_AUTH_HOST` (or `global.auth.host`) | Required with auth on. |
| `REPORTER_CLIENT_ID/SECRET`, `STA_CLIENT_ID/SECRET` | Required with auth on in single-tenant mode, even with `STA_ENABLED=false`. |
| `OBJECT_STORAGE_{STA,CCS}_SSE_ALGORITHM` | Required: both buckets are always bound. `AES256` (recommended) or `none` in development only; `aws:kms` is refused. |
| `LICENSE_KEY` | Required in every environment. The chart mounts no license file, so `LICENSE_FILE_PATH` does not count. |
| `CCS_CRYPTO_MASTER_KEY` | Required without `MASTER_KEY_PROVIDER=aws-kms`, 64 hex chars. An argocd-vault-plugin placeholder (`<path:...>`) passes the shape check; the plugin replaces it after the render. With `MASTER_KEY_PROVIDER=aws-kms` the render requires `KMS_AWS_KEY_NAMESPACE` (`[a-z0-9]{1,32}`), `KMS_AWS_KEY_ROLE_ARN`, `AWS_REGION` and image 1.4.0 or later (the default is 1.3.1; 1.4.0 cannot read data 1.3.1 wrote), and refuses the master key. |
| `TRUSTED_PROXIES`, `CORS_ALLOWED_ORIGINS` | Required with `ENV_NAME=production`; no `0.0.0.0/0` or `*`. |
| `REPORTER_TEMPLATE_{NAME,ID}_<t>` | One per template: `CCS0002`, `CCS0004` and `ACCS005`; only `ACCS005` with `CCS_DETAIL_MESSAGE_EMIT_ENABLED=false`. |
| `ALLOW_INSECURE_REDIS` | The app refuses plaintext Valkey unless it is `"true"`. The chart sets it only for the bundled valkey (it serves no TLS: `REDIS_HOST` empty or exactly its Service name), `"false"` for any other `REDIS_HOST`, a short Service name included, unless you set it yourself. The app reads only `REDIS_HOST` and `REDIS_PASSWORD`. A private CA mounts from the Secret named by `brCcs.valkeyCaSecret` (key `valkey-ca.pem`). |
| `STREAMING_BROKERS` | Single-tenant only: required (or `global.streaming.brokers`). The image has no streaming off switch. |
| `CRM_URL` | Required, absolute and https outside development. |
| `REPORTER_URL` | Required. The app always dials the Reporter; `REPORTER_ENABLED` is no longer read or rendered. |
| `CIRCUIT_BREAKER_ENABLED` | Default `"true"`; `"false"` is refused (the Reporter needs it). |

With `brCcs.useExistingSecret: true` the chart cannot read the Secret, so the
checks on secret values are skipped; the app still refuses to boot without them.

`CCS_BACEN_DESTINATARIO_CNPJ_BASE` is not checked: unset, the app sends its
placeholder `00000000` in the BACEN envelope. Set it to the real value.

### Required secrets

| Key | Required | Notes |
|-----|----------|-------|
| `POSTGRES_PASSWORD` | Single-tenant | Single-sourced from the bundled subchart Secret when `postgresql.enabled=true`; supply here for external Postgres. |
| `REDIS_PASSWORD` | Yes | Single-sourced from the bundled valkey Secret when `valkey.enabled=true`; supply here for external Redis. |
| `CCS_CRYPTO_MASTER_KEY` | Without `MASTER_KEY_PROVIDER=aws-kms` | AES-256-GCM master key, 64 hex chars (`openssl rand -hex 32`). The render fails without it, and refuses it with `aws-kms`. |
| `LICENSE_KEY` | Yes | Lerian license key, checked at boot in every environment. |
| `REPORTER_CLIENT_ID` / `REPORTER_CLIENT_SECRET` | With auth on, single-tenant | M2M credentials for the Reporter. |
| `STA_CLIENT_ID` / `STA_CLIENT_SECRET` | With auth on, single-tenant | M2M credentials for STA, required even with `STA_ENABLED=false`. |
| `MULTI_TENANT_SERVICE_API_KEY` | Multi-tenant | Tenant Manager service API key. |
| `STREAMING_SASL_PASSWORD` | With a SASL mechanism | Single-tenant streaming credential. |

### Plaintext OTEL to the node-local collector (`ALLOW_INSECURE_OTEL`)

With `brCcs.configmap.ENABLE_TELEMETRY: "true"`, the pod ships telemetry to the collector on its own node at `$(HOST_IP):4317`, in plaintext (no scheme). lib-observability refuses a plaintext exporter in production unless `ALLOW_INSECURE_OTEL` carries a reason, so the chart sets that variable on the container. The value resolves in this order:

1. `brCcs.configmap.ALLOW_INSECURE_OTEL`
2. `global.observability.allowInsecureOtel`, one value for the whole environment
3. the default reason, `node-local collector on the pod's own node`

`null` counts as unset. An empty string is an explicit refusal, and the app then refuses the plaintext exporter in production. Use `""` to refuse. The app's lib-observability also reads `false`, `0`, `no` and `off`, in any letter case, as a refusal, so `"false"` stops the chart's chain and refuses too. The library ignores spaces around the value, so a value of only spaces refuses too. Any other value counts as a reason and lets the plaintext exporter through. The ConfigMap carries the configmap value, or else the global one, so the setting also reaches the app when the node-local hop is off (telemetry enabled through `global.observability.enabled` with an explicit plaintext `otlpEndpoint`).

A key in `brCcs.extraEnvVars` is the legacy route, and the chart then adds no entry of its own. The chart's Secret renders only its own key list, so `brCcs.secrets.ALLOW_INSECURE_OTEL` is not a route. With `useExistingSecret: true` the chart cannot see the Secret, so the container entry overrides any `ALLOW_INSECURE_OTEL` held there; set `brCcs.configmap.ALLOW_INSECURE_OTEL` instead.

### Migrations

In single-tenant mode, `brCcs.migrations.enabled=true` (default) runs the dedicated
`br-ccs-migrations` image as a Helm/ArgoCD hook (multi-tenant mode renders no Job:
the Tenant Manager applies each client's migrations):

- **External Postgres** → PreSync (`pre-install,pre-upgrade`), backed by a
  migration-only Secret carrying just `POSTGRES_PASSWORD`.
- **Bundled Postgres subchart** → PostSync (`post-install,post-upgrade`), reading
  the app Secret after the database is provisioned.

## Security

All containers run non-root (`runAsUser: 1000`, `runAsNonRoot: true`), with
`readOnlyRootFilesystem: true`, `allowPrivilegeEscalation: false`,
`capabilities.drop: [ALL]`, and `seccompProfile: RuntimeDefault`.

## Prometheus alerts

The chart ships the br-ccs alert rules as a `PrometheusRule` with two groups, `br-ccs.regulatory` and `br-ccs.mes-gateway`. It is off by default.

```yaml
monitoring:
  prometheusRule:
    enabled: true
    labels:
      release: kube-prometheus-stack   # the label your Prometheus selects rules by
brCcs:
  configmap:
    ENABLE_TELEMETRY: "true"
```

What it needs:

- The Prometheus Operator, which provides the `PrometheusRule` kind. Your Prometheus has to select the object, by its labels and by its namespace.
- Telemetry on, with a collector endpoint that gets the metrics into that Prometheus. With `brCcs.configmap.ENABLE_TELEMETRY: "true"` the pod sends to the collector on its own node; with only `global.observability.enabled`, set `global.observability.otlpEndpoint`. When telemetry is turned on only through `brCcs.extraEnvVars.ENABLE_TELEMETRY`, set the collector endpoint too, in `global.observability.otlpEndpoint` or `brCcs.configmap.OTEL_EXPORTER_OTLP_ENDPOINT`. With telemetry off the render fails. With telemetry on but no collector endpoint set, the render fails too; the collector on the pod's own node counts as set.
- One metrics store per environment: the rules aggregate over every series they see.

Routing and recipients belong to whoever operates the installation: the chart writes no destination, and the rules carry only the `severity` and `rail` labels.

The full set of alerts needs br-ccs image 1.4.0-beta.33 or a later build, and no stable release carries all of them yet. Image 1.4.0-rc.1 is an older build, although its number sorts higher: it lacks the metrics of six rules. The default image (1.3.1) does not export the metrics of 14 rules, so they stay silent on it: the eight rules of the `br-ccs.mes-gateway` group, `CcsBatchRenderRefused`, `CcsDetailRequisitionRepeated`, `CcsReporterBatchDispatchInvalid`, `CcsReporterPollHeld`, `CcsReporterCatalogDispatchHeld` and `CcsReporterDetailDispatchInvalid`.

The alert texts were checked against the default image (1.3.1) and against 1.4.0-beta.33, the release the rule file is generated from. On another image, pre-releases included, a detail of a text may not hold. For example, images 1.4.0-beta.1 to 1.4.0-beta.7 match a declarant by the STA credential, which `CcsStaFactParked` says of 1.3.1 only. On such an image, go by its own error messages and logs, and ask the br-ccs maintainers when they do not match the text.

Images 1.3.1, 1.4.0-rc.1 and the 1.4.0 betas before beta.23 do not have the call `POST /v1/detail-requests/{id}/retry`. An alert that can fire on them and names that call also says what to do without it.

Before you turn them on:

- `CcsBatchPendingApprovalNearDeadline` assumes `BATCH_SCHEDULE_HUMAN_APPROVAL_MARGIN_MIN=60`, and `CcsBatchSchedulerStalled` assumes `BATCH_SCHEDULER_TICK_INTERVAL_SEC=60`. If you change either variable, silence the matching alert in Alertmanager and add your own rule.
- `CcsBatchSchedulerStalled` is rendered only when `BATCH_SCHEDULER_ENABLED` is `true`.
- With `BATCH_SCHEDULER_ENABLED` off, which is the chart default, `CcsBatchPendingApprovalNearDeadline` and `CcsBatchSchedulerNeedsHuman` have no data and stay silent, also for batches generated by hand.
- `CcsStaFactParked` and `CcsStaIntakeHalted` filter on `job="br-ccs"`, the value expected from the default `OTEL_RESOURCE_SERVICE_NAME`. If your br-ccs series carry another `job` label, these two stay silent.
- In an installation split by run mode, turn the alerts on only in the release that runs background work (`CCS_RUN_MODE` `worker` or `all`).
- `CcsMesUnknownOutcome` and `CcsMesIntakeParked` use `keep_firing_for`, which needs Prometheus 2.42.0 or later and Prometheus Operator 0.66.0 or later.

Known limits of the rule expressions:

- After a gap of more than five minutes in the metrics, a counter alert can fire once for an event that is already old. Do not dismiss it by the value of the counter alone. When the br-ccs container restarts or its pod is replaced, the counter starts again from zero. When a pod is removed, which autoscaling (on by default) can do, its count leaves the total. So a new event can show the same total as before the gap, or a lower one. There is no new event only when the same br-ccs pods ran during the whole gap, with none added, removed or replaced and no container restarted, and no single series of the counter grew and no new series appeared either: compare each series, not the sum. Otherwise look for the event itself (the dead letter topic, the outbox or the record that the alert names) before you dismiss the page. `CcsMesWebhookRefused`, `CcsMesRecipientUnknown` and `CcsMesContentMismatch` count deliveries that br-ccs can turn away without storing anything: read the delivery attempts and the subscription on the Hub, the service that sends these webhooks, and the br-ccs logs, which do not name every refusal. They do name every content mismatch: look for `mes gateway: content digest mismatch`, which carries the `message_id`. A missing local record does not show that the page is old. `CcsMesUnknownOutcome` and `CcsMesIntakeParked` keep such a page for 24 hours.
- Turn the alerts on after the br-ccs metrics are already in Prometheus. Otherwise `CcsReportRequisitionOverdue`, `CcsStaDeliveryUnknown`, `CcsDetailDeadlineGaugeAbsent` and, with the batch scheduler on, `CcsBatchSchedulerStalled` fire until the first metrics arrive.
- On Prometheus 2, `CcsStaIntakeHalted` can fire about one minute earlier than on Prometheus 3, and can fire for a hold that Prometheus 3 does not report.
- The rule tests have no case for a webhook delivery refused with reason `unavailable`, which the expression of `CcsMesWebhookRefused` leaves out on purpose.

The rules live in `files/alerts/ccs-rules.yaml`. That file is generated from the br-ccs release named in its first line and is not edited by hand in this chart: a test fails if you do. The expressions are the product's, unchanged. The summaries and descriptions are adapted for this chart, so a plain copy of the product file is not a regeneration. The list of those changes is not in this repository: ask the br-ccs maintainers for a new export.

## Validation

```bash
helm lint charts/br-ccs -f charts/br-ccs/tests/values/boot-contract.yaml
helm template charts/br-ccs -f charts/br-ccs/tests/values/boot-contract.yaml
helm template charts/br-ccs -f charts/br-ccs/tests/values/boot-contract.yaml \
  -f charts/br-ccs/tests/values/multi-tenant.yaml   # multi-tenant mode
helm unittest charts/br-ccs
python3 charts/br-ccs/tests/test_no_duplicate_env_keys.py
python3 charts/br-ccs/tests/test_alert_rules.py   # downloads promtool unless PROMTOOL is set
```
