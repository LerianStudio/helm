# Helm Upgrade from v1.6.1 to v1.7.0

`plugin-br-sisbajud-helm` 1.7.0 follows the multi-tenant executor of the application. `appVersion` is unchanged (`1.5.0`). A multi-tenant install needs the first app release after `2.0.0-beta.26` (the one that takes each client's Midaz credential from the Tenant Manager): `2.0.0-beta.26` and `1.5.0` refuse `MIDAZ_BASE_URL` in multi-tenant and cannot boot on this chart. An existing 1.6.x multi-tenant install must move `sisbajud.image.tag` together with the chart. Single-tenant works with any 2.x image.

| Change | Effect |
|---|---|
| `sisbajud.kms.awsKeyNamespace`, `awsKeyRoleArn` (or `global.kms.*`) | New. Emit `KMS_AWS_KEY_NAMESPACE` and `KMS_AWS_KEY_ROLE_ARN` when set. |
| `KMS_PROVIDER=aws` with multi-tenant | No longer refused. Requires `awsKeyMode: managed` plus both keys above (the app's `validateAWSKeyScope`). Formats are checked by the app. |
| Multi-tenant, Mensageria mode | `EXECUTOR_HUB_WEBHOOK_SECRET`, `MENSAGERIA_CLIENT_ID/SECRET` and `STREAMING_HUB_TENANT_ID` are no longer required: the webhook secret and the Mensageria pair come from each tenant's Tenant Manager bundle, and the hub tenant is the one the webhook verified on each request. |
| Multi-tenant, Midaz connection | `sisbajud.midaz.baseUrl` (`MIDAZ_BASE_URL`) is now required (one Midaz address per installation) and `crmMode` must be `embedded` (the default). The render refuses `midaz.authAddress`, `midaz.crmBaseUrl`, the `MIDAZ_LEDGER_CLIENT_*` / `MIDAZ_CRM_CLIENT_*` secrets and `crmMode: legacy`: each client's Midaz credential comes from the Tenant Manager. |
| Multi-tenant with `EXECUTOR_TRANSPORT=sqs` | Refused at render, as the app does. |

Single-tenant installs are unchanged, except that a missing `MIDAZ_BASE_URL` now reports the shared message. A multi-tenant install must serve the Hub webhook under the `/v1/webhooks/hub` path prefix (the route is `/v1/webhooks/hub/<tenantId>`).

1.7.0 also ships the `ALLOW_INSECURE_OTEL` fixes merged since 1.6.1: the modeled setting (`global.observability.allowInsecureOtel`) is emitted and wins over a value in `sisbajud.secrets`, so a node-local OTEL hop can boot in production.
