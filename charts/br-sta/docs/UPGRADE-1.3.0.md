# Helm Upgrade from v1.2.2 to v1.3.0

`MASTER_KEY_PROVIDER` now accepts `aws-kms` besides `envvar` (or blank). The image that reads it is the one that ships the AWS KMS provider; keep `envvar` on earlier images.

| Mode | Required | Not required |
|---|---|---|
| `envvar` (default) | `MASTER_KEYS`, `MASTER_KEY_VERSION` | |
| `aws-kms` | `common.configmap.KMS_AWS_KEY_ROLE_ARN`, `common.configmap.KMS_AWS_KEY_NAMESPACE` (set `AWS_REGION` too) | `MASTER_KEYS`, `MASTER_KEY_VERSION`; a leftover `MASTER_KEYS` is inert |

Each render refusal names the missing key. Renders with `envvar` or blank are unchanged.
