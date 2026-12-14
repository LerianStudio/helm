<!-- {% raw %} -->
# Helm Upgrade from v3.1.0 to v3.2.0

## Topics

- **[Overview](#overview)**
- **[Features](#features)**
  - [1. Webhook ingress route authentication keys](#1-webhook-ingress-route-authentication-keys)
- **[Configuration Changes](#configuration-changes)**
- **[Migration Steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This guide covers the `plugin-br-payments` chart upgrade from `3.1.0` to `3.2.0`. The application version remains `1.8.0`; the chart bump to `3.2.0` is a minor release that adds support for two new secret keys used to authenticate webhook ingress routes: `WEBHOOK_INGRESS_ROUTE_KEY` and `WEBHOOK_INGRESS_ROUTE_KEY_PREVIOUS`.

This upgrade requires no immediate operator action. The new secret keys are optional and will only be included in the rendered Secret resource if you provide values for them. Existing deployments will continue to work without setting these keys.

## Features

### 1. Webhook ingress route authentication keys

The chart now supports two new secret keys for webhook ingress route authentication: `WEBHOOK_INGRESS_ROUTE_KEY` and `WEBHOOK_INGRESS_ROUTE_KEY_PREVIOUS`. These keys follow the same rotation pattern as other credential pairs in the chart (e.g., `INTERNAL_API_KEY` / `INTERNAL_API_KEY_PREVIOUS`), allowing operators to rotate webhook authentication keys without downtime.

**Before (v3.1.0):**

The `templates/secrets.yaml` template included a fixed list of 29 secret keys:

```yaml
stringData:
  {{- range $key := list "POSTGRES_PASSWORD" "POSTGRES_REPLICA_PASSWORD" "PROVIDER_CLIENT_ID" "PROVIDER_CLIENT_SECRET" "BTG_WEBHOOK_HMAC_SECRET" "INTERNAL_API_KEY" "INTERNAL_API_KEY_PREVIOUS" "CREDENTIAL_ENCRYPTION_KEY" "CREDENTIAL_ENCRYPTION_KEY_PREVIOUS" "LICENSE_KEY" "PLUGIN_AUTH_CLIENT_ID" "PLUGIN_AUTH_CLIENT_SECRET" "MULTI_TENANT_SERVICE_API_KEY" "CONSULT_AUDIT_HMAC_KEY" "IDP_M2M_CLIENT_ID" "IDP_M2M_CLIENT_SECRET" "SANDBOX_FAKEBTG_ADMIN_KEY" "COLLECTIONS_POSTGRES_PASSWORD" "COLLECTIONS_PCR_CLIENT_ID" "COLLECTIONS_PCR_CLIENT_SECRET" "COLLECTIONS_CURSOR_HMAC_KEY" "COLLECTIONS_SILOC_CLIENT_ID" "COLLECTIONS_SILOC_CLIENT_SECRET" "CNAB_FILE_ENCRYPTION_KEYS" "PAYMENT_PII_ENCRYPTION_KEY" "PAYMENT_PII_ENCRYPTION_KEY_PREVIOUS" "REDIS_PASSWORD" "STREAMING_SASL_USERNAME" "STREAMING_SASL_PASSWORD" "STREAMING_TLS_CA_CERT" }}
  {{- with (index $sec $key) }}
  {{ $key }}: {{ . | toString | quote }}
  {{- end }}
  {{- end }}
```

**After (v3.2.0):**

The list now includes 31 keys, with `WEBHOOK_INGRESS_ROUTE_KEY` and `WEBHOOK_INGRESS_ROUTE_KEY_PREVIOUS` appended to the end:

```yaml
stringData:
  {{- range $key := list "POSTGRES_PASSWORD" "POSTGRES_REPLICA_PASSWORD" "PROVIDER_CLIENT_ID" "PROVIDER_CLIENT_SECRET" "BTG_WEBHOOK_HMAC_SECRET" "INTERNAL_API_KEY" "INTERNAL_API_KEY_PREVIOUS" "CREDENTIAL_ENCRYPTION_KEY" "CREDENTIAL_ENCRYPTION_KEY_PREVIOUS" "LICENSE_KEY" "PLUGIN_AUTH_CLIENT_ID" "PLUGIN_AUTH_CLIENT_SECRET" "MULTI_TENANT_SERVICE_API_KEY" "CONSULT_AUDIT_HMAC_KEY" "IDP_M2M_CLIENT_ID" "IDP_M2M_CLIENT_SECRET" "SANDBOX_FAKEBTG_ADMIN_KEY" "COLLECTIONS_POSTGRES_PASSWORD" "COLLECTIONS_PCR_CLIENT_ID" "COLLECTIONS_PCR_CLIENT_SECRET" "COLLECTIONS_CURSOR_HMAC_KEY" "COLLECTIONS_SILOC_CLIENT_ID" "COLLECTIONS_SILOC_CLIENT_SECRET" "CNAB_FILE_ENCRYPTION_KEYS" "PAYMENT_PII_ENCRYPTION_KEY" "PAYMENT_PII_ENCRYPTION_KEY_PREVIOUS" "REDIS_PASSWORD" "STREAMING_SASL_USERNAME" "STREAMING_SASL_PASSWORD" "STREAMING_TLS_CA_CERT" "WEBHOOK_INGRESS_ROUTE_KEY" "WEBHOOK_INGRESS_ROUTE_KEY_PREVIOUS" }}
  {{- with (index $sec $key) }}
  {{ $key }}: {{ . | toString | quote }}
  {{- end }}
  {{- end }}
```

**Operational impact:**

The new keys are optional. If you do not set them in your values overlay, they will not appear in the rendered Secret resource (the `{{- with (index $sec $key) }}` guard ensures only non-empty values are included). The application will continue to function without these keys if webhook ingress route authentication is not required in your environment.

If your deployment requires webhook ingress route authentication, you can now provide these keys via `app.secrets` in your values overlay:

```yaml
app:
  secrets:
    WEBHOOK_INGRESS_ROUTE_KEY: "your-current-webhook-key"
    WEBHOOK_INGRESS_ROUTE_KEY_PREVIOUS: "your-previous-webhook-key"
```

The `_PREVIOUS` key allows you to rotate the webhook authentication key without downtime: set the new key in `WEBHOOK_INGRESS_ROUTE_KEY` and keep the old key in `WEBHOOK_INGRESS_ROUTE_KEY_PREVIOUS` until all webhook clients have migrated to the new key.

> **Note:** The chart does not validate or require these keys. If your webhook ingress route configuration does not use authentication, you can safely ignore this feature.

> **Important:** If you store secrets in an external secret management system (e.g., HashiCorp Vault, AWS Secrets Manager, Azure Key Vault), ensure you add `WEBHOOK_INGRESS_ROUTE_KEY` and `WEBHOOK_INGRESS_ROUTE_KEY_PREVIOUS` to your external secret store before setting them in your values overlay. The chart expects these values to be provided as plain strings in `app.secrets`.

## Configuration Changes

| Setting | v3.1.0 | v3.2.0 |
|---------|--------|--------|
| `app.secrets.WEBHOOK_INGRESS_ROUTE_KEY` | not available | optional (no default) |
| `app.secrets.WEBHOOK_INGRESS_ROUTE_KEY_PREVIOUS` | not available | optional (no default) |

No other configuration values were added, removed, or changed. The chart version was incremented from `3.1.0` to `3.2.0`; the application version remains `1.8.0`.

### New secret keys

| Key | Default | Description |
|-----|---------|-------------|
| `WEBHOOK_INGRESS_ROUTE_KEY` | (none) | Current authentication key for webhook ingress routes. Optional; only included in the Secret if set. |
| `WEBHOOK_INGRESS_ROUTE_KEY_PREVIOUS` | (none) | Previous authentication key for webhook ingress routes. Used during key rotation to allow both old and new keys to be valid simultaneously. Optional; only included in the Secret if set. |

## Migration Steps

1. **(Optional)** If your deployment requires webhook ingress route authentication, add the new secret keys to your values overlay:

```yaml
app:
  secrets:
    WEBHOOK_INGRESS_ROUTE_KEY: "your-webhook-key"
    WEBHOOK_INGRESS_ROUTE_KEY_PREVIOUS: ""
```

2. **(Optional)** If you manage secrets externally (e.g., via an external secret operator or secret management system), ensure the new keys are available in your external store before upgrading.

3. Run the upgrade command during a maintenance window (see [Command to upgrade](#command-to-upgrade)).

4. Verify all pods are running and healthy after the upgrade:

```bash
kubectl get pods -n <namespace>
```

5. **(Optional)** If you set the new webhook keys, verify they are present in the Secret resource:

```bash
kubectl get secret -n <namespace> -l app.kubernetes.io/name=plugin-br-payments-helm -o jsonpath='{.items[0].data}' | jq 'keys'
```

Expected output should include `WEBHOOK_INGRESS_ROUTE_KEY` and `WEBHOOK_INGRESS_ROUTE_KEY_PREVIOUS` if you provided values for them.

> **Note:** The upgrade does not trigger a rolling restart of the plugin pods unless you change other values (e.g., image tag, environment variables, resource limits). If you add the new webhook keys in the same upgrade, the pods will restart to pick up the updated Secret.

## Preview changes before upgrading

```bash
helm diff upgrade my-payments oci://ghcr.io/lerianstudio/plugin-br-payments-helm --namespace midaz-plugins --version 3.2.0
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade my-payments oci://ghcr.io/lerianstudio/plugin-br-payments-helm --namespace midaz-plugins --version 3.2.0
```
<!-- {% endraw %} -->
