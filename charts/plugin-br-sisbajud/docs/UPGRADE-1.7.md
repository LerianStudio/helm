# Helm Upgrade from v1.6.1 to v1.7.0

`plugin-br-sisbajud-helm` 1.7.0 follows the multi-tenant executor of the application (`v2.0.0-beta.26` and later). `appVersion` is unchanged (`1.5.0`): set `sisbajud.image.tag` to a multi-tenant build to use it.

| Change | Effect |
|---|---|
| `sisbajud.kms.awsKeyNamespace`, `awsKeyRoleArn` (or `global.kms.*`) | New. Emit `KMS_AWS_KEY_NAMESPACE` and `KMS_AWS_KEY_ROLE_ARN` when set. |
| `KMS_PROVIDER=aws` with multi-tenant | No longer refused. Requires `awsKeyMode: managed` plus both keys above (the app's `validateAWSKeyScope`). Formats are checked by the app. |
| Multi-tenant, Mensageria mode | `EXECUTOR_HUB_WEBHOOK_SECRET`, `MENSAGERIA_CLIENT_ID/SECRET` and `STREAMING_HUB_TENANT_ID` are no longer required: each tenant's come from its Tenant Manager bundle. |
| Multi-tenant with `EXECUTOR_TRANSPORT=sqs` | Refused at render, as the app does. |

Single-tenant installs are unchanged. A multi-tenant install must serve the Hub webhook under the `/v1/webhooks/hub` path prefix (the route is `/v1/webhooks/hub/<tenantId>`).
