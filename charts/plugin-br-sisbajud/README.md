# plugin-br-sisbajud (Helm chart)

## Chart Contract

- Chart type: `single-service`
- Required secrets: `LICENSE_KEY` (unless `sisbajud.licenseFile.existingSecret` mounts a signed licence file; the migrations runner receives it too, from the app Secret or the `<fullname>-license-hook` PreSync Secret), `MENSAGERIA_CLIENT_ID`, `MENSAGERIA_CLIENT_SECRET`, `EXECUTOR_HUB_WEBHOOK_SECRET` (webhook transport), the KMS credential (`VAULT_TOKEN` or `VAULT_APPROLE_SECRET_ID`; none for AWS KMS), `POSTGRES_PASSWORD` / `REDIS_PASSWORD` for external infra, plus, as existing Secrets, the Mensageria server CA (`ca.crt`; optional in one-way TLS) and, with mTLS only, the executor client pair (`tls.crt`, `tls.key`). The default render fails on purpose and names the first missing value.
- Dependency notes: PostgreSQL and Valkey ship as Bitnami subcharts, **disabled by default** and development-only. Production uses external, managed PostgreSQL and Redis/Valkey, a Vault Transit or AWS KMS, plugin-access-manager and the Sisbajud Mensageria (br-sfn).
- Production overrides: `global.datastores`, `global.kms`, `global.auth.host`, `sisbajud.mensageria.*`, `sisbajud.executor.*`, and `sisbajud.useExistingSecret` + `existingSecretName` (an existing Secret **replaces** the chart Secret; it is not merged).
- Source/license: chart source in [github.com/LerianStudio/helm](https://github.com/LerianStudio/helm) (Elastic License 2.0); application in `LerianStudio/plugin-br-sisbajud`.

## Overview

The SISBAJUD **executor**. One process that:

1. pulls judicial orders from the **Sisbajud Mensageria** over the execution contract (HTTPS always; **mTLS optional** via `sisbajud.mensageria.mtlsEnabled`, which must match the Mensageria's `SISBAJUD_EXECUTION_MTLS_ENABLED`);
2. executes them on **Midaz** (block, unblock, transfer, information) using each institution's connector configuration, stored sealed in its database;
3. posts the results back to the Mensageria.

Notices arrive through the Streaming Hub **webhook** (default, own listener on `:9082`) or an **SQS** queue. The regulatory side (STA intake, return files, BACEN) is the Sisbajud Mensageria, a br-sfn rail — it is not part of this chart. The `br-sisbajud` chart deploys it.

| Resource | Notes |
|---|---|
| Deployment | `ghcr.io/lerianstudio/plugin-br-sisbajud`, HTTP API `:4029` (liveness `/version`), health port `:8099` (`HEALTH_PORT`: readiness `/readyz`, also `/health` and `/metrics`; not exposed by the Service), webhook `:9082` |
| Service / Service `-webhook` | ClusterIP; the webhook Service exposes only the listener |
| Ingress / Ingress `-webhook` | both optional; expose only the webhook path to the Streaming Hub |
| Job `-migrations` | `ghcr.io/lerianstudio/plugin-br-sisbajud-migrations`, pre-install/pre-upgrade hook (ArgoCD PreSync, wave -5) |
| ConfigMap / Secret | env; no credential is ever rendered in the ConfigMap |

## Install

```bash
kubectl create namespace sisbajud
kubectl create secret generic sisbajud-mensageria-ca -n sisbajud --from-file=ca.crt=mensageria-ca.pem
# mTLS only (sisbajud.mensageria.mtlsEnabled: true):
kubectl create secret tls sisbajud-mensageria-client -n sisbajud --cert=client.pem --key=client-key.pem

helm install plugin-br-sisbajud oci://ghcr.io/lerianstudio/plugin-br-sisbajud-helm \
  -n sisbajud -f my-values.yaml      # start from values-template.yaml
```

See [docs/00-getting-start.md](docs/00-getting-start.md) (pt-BR) / [docs/00-getting-start.en.md](docs/00-getting-start.en.md).

## Configuration

Precedence per env key: `sisbajud.configmap.<KEY>` > `sisbajud.<group>.<field>` > `sisbajud.datastores` / `sisbajud.kms` > `global.<block>` > `global.cloud` preset > chart default.

| Values | Env | Notes |
|---|---|---|
| `sisbajud.mensageria.baseUrl` | `MENSAGERIA_BASE_URL` | https; turns the process into the executor (Mensageria mode) |
| `sisbajud.ted.baseUrl` | `TED_BASE_URL` | https; the TED plugin of the external judicial transfer (multi-tenant). Blank (default) is not emitted; app images without the feature ignore it |
| `sisbajud.executor.enabled` | `EXECUTOR_ENABLED` | `""` (default, not emitted) \| `true` \| `false`. `true` without `mensageria.baseUrl` = DIRECT-only executor (see below); `false` never turns a configured Mensageria off |
| `sisbajud.mensageria.mtlsEnabled` | `MENSAGERIA_MTLS_ENABLED` | `false` (one-way TLS). `true` requires the CA and the client pair. Must match the Mensageria |
| `sisbajud.mensageria.permanentBlockEnabled` | `MENSAGERIA_PERMANENT_BLOCK_ENABLED` | `false` (default) \| `true`. Permanent block through the Mensageria; needs `global.streaming.enabled: true` written (see the stream paragraph). Multi-tenant: one switch for every client (see its section) |
| `sisbajud.mensageria.ca.existingSecret` (+ `key`, `mountPath`) | `MENSAGERIA_TLS_CA_FILE` | server CA, mounted at `<mountPath>/ca.crt`. Optional in one-way TLS (empty = system trust store); empty falls back to `tls.existingSecret` + `tls.caKey` |
| `sisbajud.mensageria.tls.existingSecret` (+ `certKey`, `keyKey`, `mountPath`) | `MENSAGERIA_TLS_CLIENT_CERT_FILE`, `MENSAGERIA_TLS_CLIENT_KEY_FILE` | client pair, mounted (at `<mountPath>/tls.crt`, `tls.key`) and emitted **only with mTLS** |
| `sisbajud.executor.m2mSubject` | `EXECUTOR_M2M_SUBJECT` | `sub` of the executor M2M token |
| `sisbajud.executor.streamingHubTenantId` | `STREAMING_HUB_TENANT_ID` | required; same value as the Streaming Hub deployment |
| `sisbajud.secrets.MENSAGERIA_CLIENT_ID/SECRET` | same | minted at `PLUGIN_AUTH_HOST` |
| `sisbajud.executor.heartbeatEvery` / `responseDeadlineMargin` | `EXECUTOR_HEARTBEAT_EVERY` / `RESPONSE_DEADLINE_MARGIN` | required; margin = same value as the Mensageria |
| `sisbajud.executor.transport` | `EXECUTOR_TRANSPORT` | `webhook` (default) or `sqs` |
| `sisbajud.executor.webhook.*` | `EXECUTOR_HUB_WEBHOOK_*` | outside `DEPLOYMENT_MODE=local`: `tls.existingSecret` or `upstreamTlsValidated: true` |
| `sisbajud.executor.sqs.*` | `EXECUTOR_SQS_*` | needs AWS credentials (IRSA annotation or `aws.rolesAnywhere`) |
| `sisbajud.executor.webhook.maxHandleAttempts` | `EXECUTOR_HUB_WEBHOOK_MAX_HANDLE_ATTEMPTS` | `5`; also the direct drainer's attempt cap in every executor mode (>= 1 + ceil(settleWindow / tickEvery)) |
| `sisbajud.executor.resultMaxAttempts` | `EXECUTOR_RESULT_MAX_ATTEMPTS` | `12`; result drainer cap per row (`0` = app default) |
| `sisbajud.executor.orderSweepEnabled` | `EXECUTOR_ORDER_SWEEP_ENABLED` | `false`; only `true`/`false`: the sweep that closes done execution_order revisions |
| `sisbajud.executor.direct.drainerInfraAlarmThreshold` | `EXECUTOR_DIRECT_DRAINER_INFRA_ALARM_THRESHOLD` | `3`; integer >= 1 |
| `sisbajud.executor.direct.purgeEligibleAlarmAfter` | `EXECUTOR_DIRECT_PURGE_ELIGIBLE_ALARM_AFTER` | `168h`; Go duration > 0. No AUTOMATIC purge: a person decides. A direct order is eligible once it is closed and, for a BLOCK order, one CALENDAR year has passed since its first ledger effect (its receipt when none; a 29/02 start waits until 01/03); an ACTIVE permanent block is never eligible. The audited erase lists the eligible orders (`POST /v1/admin/direct/purge`, dry run) and crypto-shreds one (`POST /v1/admin/direct/orders/{orderId}/erase`): human `platform-admin` only, single-tenant |
| `sisbajud.executor.direct.purgeRefreshEvery` | `EXECUTOR_DIRECT_PURGE_REFRESH_EVERY` | `15m`; Go duration > 0: how often the purge-eligible count is refreshed |
| `sisbajud.direct.permanentBlockEnabled` | `DIRECT_PERMANENT_BLOCK_ENABLED` | **`true`**: the direct POST takes permanent blocks (SISBAJUD "P"/"D"); needs `global.streaming.brokers` (the render fails without them). `false` refuses them with 422 SBJ-0027: set it on an install without brokers (e.g. Mensageria-only). Only `true`/`false` |
| `sisbajud.direct.permanentRefreshEvery` | `DIRECT_PERMANENT_REFRESH_EVERY` | `15m`; Go duration from `1m` to `15m` (the app refuses the boot outside): refresh of the ACTIVE permanents' accounts |
| `sisbajud.direct.permanentResultEmitterEnabled` | `EXECUTOR_PERMANENT_RESULT_EMITTER_ENABLED` | `""`: follows `STREAMING_ENABLED`, so `true` by default (without it the captures of a permanent are never published, also those of ACTIVE permanents after the switch is turned off); or `true`/`false`. `true` needs the stream on (the render and the app refuse it otherwise) |
| `global.kms.*` | `KMS_PROVIDER`, `VAULT_*`, `AWS_REGION`, `KMS_AWS_KEY_MODE`, `KMS_AWS_KEY_ARN`, `KMS_AWS_CREDENTIALS_KEY_ARN` | `vault` or `aws`; the app has no in-memory provider. With `aws`: `awsRegion`, `awsKeyMode`, `awsKeyArn`, `awsCredentialsKeyArn` |
| `sisbajud.kms.awsKeyMode` | `KMS_AWS_KEY_MODE` | `managed` or `provided`; required with `KMS_PROVIDER=aws` |
| `sisbajud.kms.awsKeyNamespace` / `awsKeyRoleArn` | `KMS_AWS_KEY_NAMESPACE` / `KMS_AWS_KEY_ROLE_ARN` | optional single-tenant; both required with multi-tenant (which takes `managed` only) |
| `sisbajud.kms.awsKeyArn` | `KMS_AWS_KEY_ARN` | `provided`: required; `managed`: must be empty |
| `sisbajud.kms.awsCredentialsKeyArn` | `KMS_AWS_CREDENTIALS_KEY_ARN` | `provided`: required and distinct from `awsKeyArn`; `managed`: must be empty |
| `sisbajud.kms.allowUnverifiableImageTag` | none (render-time acknowledgement) | unset (`true` confirms an `image.tag` the chart cannot verify (any tag outside the canonical form `vX.Y.Z[-(alpha|beta|rc).N]`) is `>= 1.1.0-beta.1`) |
| `sisbajud.vault.awsKmsTimeoutSec` | `KMS_AWS_TIMEOUT_SEC` | optional; whole seconds, 1..600; emitted only with `KMS_PROVIDER=aws` |
| `sisbajud.vault.awsKmsRotationCheckIntervalSec` | `KMS_AWS_ROTATION_CHECK_INTERVAL_SEC` | optional; whole seconds, 1..86400; emitted only with `KMS_PROVIDER=aws` |
| `global.datastores.postgres/redis` | `POSTGRES_*`, `REDIS_*` | `REDIS_HOST` is rendered as `host:port` |
| `sisbajud.app.defaultTenantId` | `DEFAULT_TENANT_ID` | must be a UUID |
| `sisbajud.license.organizationIds` | `ORGANIZATION_IDS` | must be `global` |
| `sisbajud.licenseFile.existingSecret` | `LICENSE_FILE_PATH` | optional signed licence file (key `license`), mounted at `/etc/lerian/license` on the app and the migrations runner; replaces `LICENSE_KEY`. Needs an image on lib-license-go v5. The external-Postgres migrations Job (PreSync) mounts it too, so that Secret must exist before the sync |
| `global.auth.*` | `PLUGIN_AUTH_ENABLED`, `PLUGIN_AUTH_HOST` | |

Liveness probes `/version` on the HTTP port (static build info, always 200): the app's `/health` stays 503 until its startup self-probe passes. Readiness probes `/readyz` on the health port (`sisbajud.healthPort`, default 8099, rendered as `HEALTH_PORT`): the app serves `/health`, `/readyz` and `/metrics` only there, and opens no health listener without `HEALTH_PORT`. `SHUTDOWN_TIMEOUT` (`sisbajud.shutdownTimeout`, default `80s`) is the shutdown budget after the 15s drain delay; `terminationGracePeriodSeconds` (105) covers both plus 10s.

`VAULT_ADDR`, `MENSAGERIA_BASE_URL` and a set `TED_BASE_URL` must be https (`VAULT_ADDR` may be http only for a loopback host or `ENVIRONMENT_NAME` `local|development|test`); argocd-vault-plugin placeholders (`<path:...>`) are not checked at render.

`STREAMING_ENABLED` follows the DIRECT permanent block, which is on by default: a DIRECT executor without the permanent block starts no producer or consumer. The permanent block (`sisbajud.direct.permanentBlockEnabled: true`, the default) reads the balance-change stream: set `global.streaming.brokers` (plus `tlsEnabled`, required in a production-like environment, and `saslMechanism`/`saslUsername` as the brokers need; `STREAMING_SASL_PASSWORD` and `STREAMING_TLS_CA_CERT` in `sisbajud.secrets`). the stream is on whenever the permanent block is, unless `global.streaming.enabled` is explicitly `false`; with the permanent block off it is on only when `global.streaming.enabled` is explicitly `true` (a brokers block alone never starts one); `sisbajud.configmap.STREAMING_ENABLED` overrides both, and `sisbajud.configmap.STREAMING_*` overrides the global transport values. The render fails with the permanent block on and no streaming. `sisbajud.mensageria.permanentBlockEnabled` never turns the stream on: it requires `global.streaming.enabled: true` written, and the render fails without it. `STREAMING_CLOUDEVENTS_SOURCE` is pinned to `plugin-br-sisbajud` (the app refuses any other). `sisbajud.configmap` accepts only the executor's non-credential keys (`values.schema.json`); credentials go in `sisbajud.secrets` (emitted only when set) or the existing Secret.

**AWS KMS key mode.** With `KMS_PROVIDER=aws` the key mode is now required: set `sisbajud.kms.awsKeyMode` (or `global.kms.awsKeyMode`); `provided` needs both `awsKeyArn` and `awsCredentialsKeyArn`, and they must differ; `managed` needs both empty (the app creates and owns the keys). `awsKmsTimeoutSec` and `awsKmsRotationCheckIntervalSec` are validated in every aws mode. The mode and both ARNs are trimmed both for validation and in the ConfigMap; `awsKmsTimeoutSec` and `awsKmsRotationCheckIntervalSec` are validated after trimming but rendered as set (the app trims them at boot). `"+30"` is refused at render although the app accepts it (deliberately stricter).

- `ALLOW_RATELIMIT_DISABLED` is accepted in `sisbajud.configmap` for compatibility; the plugin ignores it.
- `KMS_AWS_*` enter only via `sisbajud.kms.*` / `sisbajud.vault.*` (or `global.kms.*`); the `sisbajud.configmap` key enum (`values.schema.json`) rejects them.
- `aws` with multi-tenant needs `awsKeyMode: managed` plus `awsKeyNamespace` (`KMS_AWS_KEY_NAMESPACE`) and `awsKeyRoleArn` (`KMS_AWS_KEY_ROLE_ARN`); single-tenant takes them optionally. The render does not check their formats (the app does).
- `sisbajud.extraEnvVars` entries are container env and override the ConfigMap, but they are not validated at render: a `MULTI_TENANT_ENABLED` or `KMS_AWS_*` set there (including `KMS_PROVIDER=aws`, or an image whose tag the gate never sees) bypasses the checks above, and only the app's boot validation refuses an invalid combination.
- The distinct-ARN check is a textual comparison: an alias and the ARN of the same key pass the render and are only caught by the app.
- Minimum image: `plugin-br-sisbajud-v1.1.0-beta.1` (chart value `sisbajud.image.tag >= 1.1.0-beta.1`). Older images (such as `1.0.0`) ignore the key mode and create their own KMS key, so the chart fails the render on them.
- Only a tag in the canonical form `^v?X.Y.Z(-(alpha|beta|rc).N)?$` is verifiable (e.g. `1.1.0-beta.1`, `v1.2.0`, `1.2.0-rc.2`); it is compared with the minimum. Every other tag fails closed unless `sisbajud.kms.allowUnverifiableImageTag: true`: non-SemVer (`latest`, mirror tags), other suffixes such as arch tags (`1.1.0-beta.1-amd64`, `1.2.0-beta1`) and build metadata (`1.2.0+build.5`), even when the version part is above the minimum. With the flag set such a tag passes without any version check, even one whose label is below the minimum (e.g. `1.1.0-beta.0-amd64`): the chart does not read the label of a non-canonical tag, so the acknowledgement is the operator's word that the image has key modes. This flag is per chart only: setting it under `global.kms` has no effect.
- A tag containing `@` (`tag@digest` or digest-only) also requires `sisbajud.kms.allowUnverifiableImageTag: true`, even when the tag part is canonical: the kubelet pulls by digest, so the label cannot be verified against the minimum. With the flag set no version check is made. A canonical tag below the minimum fails even with the flag.
- A digest-only tag (`image.tag: "@sha256:…"`) is not supported by this chart's image template: it renders `repo:@sha256:…`, which the kubelet rejects.
- This is the first gate in this repo that treats `@` as a signal: other charts' minimum-version gates strip the digest or fail open on it. The deviation is deliberate.
- Residual: a mutable SemVer tag re-pushed in a mirror is still only a label; the chart cannot detect it.
- AWS credentials come via IRSA (`serviceAccount` annotations) or this chart's `aws.rolesAnywhere` block; this chart has no `secretRefs`.

## Plaintext OTEL to the node-local collector (`ALLOW_INSECURE_OTEL`)

With telemetry on and no explicit endpoint, the pod ships telemetry to the collector on its own node at `http://$(HOST_IP):4317`, in plaintext. lib-observability refuses a plaintext exporter in production unless `ALLOW_INSECURE_OTEL` carries a reason, so the chart sets that variable on the container. The value resolves in this order:

1. `sisbajud.configmap.ALLOW_INSECURE_OTEL`
2. `global.observability.allowInsecureOtel`, one value for the whole environment
3. the default reason, `node-local collector on the pod's own node`

`null` counts as unset. An empty string is an explicit refusal, and the app then refuses the plaintext exporter in production. The configmap value also lands in the ConfigMap, so it also reaches the app when you point at an explicit plaintext endpoint.

A key in `sisbajud.extraEnvVars` or a non-empty `sisbajud.secrets.ALLOW_INSECURE_OTEL` in the chart's own Secret is the legacy route, and the chart then adds no entry of its own. The Secret counts only while nothing in the order above is set: a configmap, knob or global value, a refusal included, keeps the chart's entry, which wins over the Secret. With `useExistingSecret: true` the chart cannot see the Secret, so the container entry overrides any `ALLOW_INSECURE_OTEL` held there; set `sisbajud.configmap.ALLOW_INSECURE_OTEL` instead. This needs `lerian-common-helm` 2.7.0 or later, which the chart depends on.

## DIRECT-only executor (no Mensageria)

`sisbajud.executor.enabled: "true"` with an empty `sisbajud.mensageria.baseUrl` boots the executor without the Sisbajud Mensageria. The chart then requires only `executor.m2mSubject`, `responseDeadlineMargin`, `heartbeatEvery`, `tickEvery` (plus the license, KMS, PostgreSQL, Redis, `PLUGIN_AUTH_HOST` and `global.auth.enabled: true`: the direct channel is served only with inbound auth on, and the render fails without it). It emits no `EXECUTOR_TRANSPORT` / Hub webhook / SQS keys except `EXECUTOR_HUB_WEBHOOK_MAX_HANDLE_ATTEMPTS` (the direct drainer cap), renders no webhook Service, Ingress or container port, and does not require `MENSAGERIA_CLIENT_ID/SECRET`, `EXECUTOR_HUB_WEBHOOK_SECRET` or `STREAMING_HUB_TENANT_ID`. Direct orders arrive on `POST /v1/institutions/{institutionId}/executor/...` (opt-in per institution).

Existing Mensageria installs are unchanged: with `executor.enabled` unset the `EXECUTOR_ENABLED` key is not emitted; the chart adds only the four direct-channel knobs above at the app defaults.

## DIRECT permanent block switch (`DIRECT_PERMANENT_BLOCK_ENABLED`)

**Upgrade note:** the permanent block and its result emitter are ON by default, and they need the balance-change stream. An install without brokers (Mensageria-only, or DIRECT without permanent blocks) must set `sisbajud.direct.permanentBlockEnabled: false` before upgrading; otherwise the render fails naming both ways out (brokers, or the switch off). The DIRECT permanent block is also served only single-tenant with inbound auth on: an install with `global.auth.enabled: false` or `global.multiTenant.enabled: true` must set `permanentBlockEnabled: false` too (the render fails otherwise, as the app's boot does).

`sisbajud.direct.permanentBlockEnabled: false` stops only NEW permanent blocks: the direct POST refuses them (422 SBJ-0027) and no new permanent opens. Permanents already ACTIVE keep their capture of credits, expiry, retry and result republish while the app can serve that path (inbound auth on, `STREAMING_ENABLED=true` with `STREAMING_BROKERS`).

- While the switch is off and ACTIVE permanents exist, the app sets the gauge `sisbajud_executor_permanent_active_with_switch_off` (and logs an ERROR once per episode). Alert on `> 0`: turn the switch back on, or let those permanents close.
- Turning the switch off (a rollback) with ACTIVE permanents is REFUSED at boot when that path cannot be served (`DIRECT_PERMANENT_BLOCK_ENABLED=false with ACTIVE permanents whose maintenance cannot run`): their capture, expiry and retry would stop silently. So with ACTIVE permanents, roll back by setting `permanentBlockEnabled: false` AND `global.streaming.enabled: true` (keeping `global.streaming.brokers` and its TLS/SASL): the stream and the result emitter (which follows it) stay on, so the ACTIVE permanents keep capturing and publishing. A rollback that also turns streaming off (or drops the brokers) does not boot.

## Mensageria permanent block switch (`MENSAGERIA_PERMANENT_BLOCK_ENABLED`)

`sisbajud.mensageria.permanentBlockEnabled` (default `false`) turns the permanent block on for the Mensageria channel. Turn it on only after the installation's Mensageria accepts the final contract. It needs `global.streaming.enabled: true` (written) with `global.streaming.brokers`, `global.auth.enabled: true` and the result emitter not set to `false`; the render fails naming the value to set otherwise. Because the stream is written, switching the key off later keeps the stream and the maintenance of ACTIVE permanents.

**Multi-tenant.** The switch arms every client of the installation at once. Before it goes on, do steps 2 to 4 of section 2 of the app's `docs/runbooks/mensageria-permanent-block.md`, at the app release you deploy, for every institution of every client: one institution that is not ready keeps the switch off for all. Follow the other rules of that section too (suspending or renaming a client, the shared ledger topic, the Kafka permissions): without them court-ordered captures are lost while the pods read Ready. A client activated or reactivated later: keep its judicial orders out until those steps are done, 5 minutes have passed since the activation (the Tenant Manager caches its client list that long), and then the pods were restarted and the rollout has finished. A running pod may still hold the older list, and the credits of a client it does not list are not captured. It needs `sisbajud.image.tag >= 1.6.0` (stable) or `>= 2.0.0-beta.32` (pre-release, not `2.0.0-rc.1`; the render fails otherwise, and an empty tag means the chart's `appVersion`). The same floor applies with the stream on and the switch off: to roll back to an older image, the stream has to go off too, only once the runbook's turning-off conditions hold (no `ACTIVE` permanent, nothing owed to the court); multi-tenant, neither the render nor the boot checks them. Set `sisbajud.deploymentStrategy.type: Recreate`, so two versions or two switch values never run together (the render does not check it). The stream is the usual block: `global.streaming.enabled`, `brokers`, `tlsEnabled`, `saslMechanism`, `saslUsername`, and, as keys of `sisbajud.secrets` or the existing Secret, `STREAMING_SASL_PASSWORD` and `STREAMING_TLS_CA_CERT` (base64 PEM, required with TLS even when the brokers use a public CA such as MSK's: without it the pod stays Ready and captures no credit, and only the multi-tenant render refuses it; the consumer reads only the first certificate, so put the root of the broker chain there, not a bundle). `DIRECT_PERMANENT_BLOCK_ENABLED` stays `false`.

## Midaz CRM mode

`sisbajud.midaz.crmMode` (`MIDAZ_CRM_MODE`) must match the Midaz the institutions use; set it explicitly. The default is `embedded` (Midaz v4). An install on Midaz v3 must set `legacy`, also on upgrade: a v3 install that relied on the old `legacy` default switches to `embedded` and every holder read fails.

| Midaz | `crmMode` |
|-------|-----------|
| v4 (CRM embedded in the ledger, no legacy `/v1/holders`) | `embedded` |
| v3 | `legacy` |

With the wrong mode every holder read fails.

## Midaz connection (single tenant)

In single tenant (multi-tenant: `baseUrl` only, see Multi-tenant) the executor reaches Midaz through the environment, not through each institution's row (plugin v1.3.0). The render fails naming the key:

| Value | Env | Where | Rule |
|-------|-----|-------|------|
| `sisbajud.midaz.baseUrl` | `MIDAZ_BASE_URL` | ConfigMap | **Required** in executor mode |
| `sisbajud.midaz.authAddress` | `MIDAZ_AUTH_ADDRESS` | ConfigMap | Auth group: optional, all-or-nothing |
| `sisbajud.secrets.MIDAZ_LEDGER_CLIENT_ID` / `MIDAZ_LEDGER_CLIENT_SECRET` | same | Secret (or the existing Secret) | Auth group: optional, all-or-nothing |
| `sisbajud.secrets.MIDAZ_CRM_CLIENT_ID` / `MIDAZ_CRM_CLIENT_SECRET` | same | Secret (or the existing Secret) | Required with `crmMode: legacy` when the auth group is set; needs `authAddress` and `crmBaseUrl` in either mode |
| `sisbajud.midaz.crmBaseUrl` | `MIDAZ_CRM_BASE_URL` | ConfigMap | The standalone CRM root (Midaz v3) of a legacy institution (`crmMode: legacy`, or a row overriding legacy under `embedded`); with the auth group set it requires the CRM pair |

A Midaz without auth needs only `baseUrl`. With auth, set `authAddress` and the ledger client pair together; a partial group is refused. The URLs are https (http only to a loopback host, or outside production), and each client pair is set whole. With `useExistingSecret: true` the chart cannot read the Secret: the group is decided by `authAddress`, and the Secret must carry the client pairs.

**Upgrade note (plugin v1.3.0):** a single-tenant install must set `sisbajud.midaz.baseUrl` (and the auth group when its Midaz requires auth; with `crmMode: legacy`, or any institution row overriding `legacy`, also the CRM pair and `sisbajud.midaz.crmBaseUrl`, since a row's own CRM URL is no longer used) before upgrading; the render fails without `baseUrl`. Multi-tenant has its own rules (see Multi-tenant below).

**Upgrade note (plugin v1.3.0, health port):** the app serves `/readyz` only on `HEALTH_PORT`. This chart sets it (8099) and moves the readiness probe there; an older chart with the v1.3.0 image never becomes Ready, so upgrade chart and image together. A scrape of `/metrics` must target the pod's `health` port, not the Service.

## Development profile

`postgresql.enabled=true` and `valkey.enabled=true` bundle plaintext infra for development: set `sisbajud.app.environmentName=development`; the app reads the subchart passwords via `secretKeyRef` and the schema is applied by a `migrations` initContainer in the app pod.

## Multi-tenant

`global.multiTenant.enabled=true` emits the `MULTI_TENANT_*` group and skips the migrations (per-tenant schemas are migrated outside the chart). One release serves every active tenant of the Tenant Manager. The Hub webhook route is per tenant (`/v1/webhooks/hub/<tenantId>`), so an ingress path prefix `/v1/webhooks/hub` covers all of them. Each tenant's webhook secret and Mensageria client pair come from its Tenant Manager bundle, and the hub tenant is the one the webhook verified on each request, so `EXECUTOR_HUB_WEBHOOK_SECRET`, `MENSAGERIA_CLIENT_ID/SECRET` and `STREAMING_HUB_TENANT_ID` are not required (the app ignores the first three if set). The Midaz connection is one address per installation: `sisbajud.midaz.baseUrl` (`MIDAZ_BASE_URL`) is required and `crmMode` must be `embedded` (the default). Each client's Midaz credential comes from the Tenant Manager, so the render refuses `midaz.authAddress`, `midaz.crmBaseUrl` and the `MIDAZ_LEDGER_CLIENT_*` / `MIDAZ_CRM_CLIENT_*` secrets there. `EXECUTOR_TRANSPORT=sqs` and the DIRECT permanent block are single-tenant and refused (the Mensageria permanent block is served, see its section). KMS is `vault`, or `aws` in `managed` mode with `sisbajud.kms.awsKeyNamespace` and `awsKeyRoleArn` both set.
