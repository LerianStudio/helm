<!-- {% raw %} -->
# Helm Upgrade from v1.2.0 to v1.3.0

## Topics

- **[Overview](#overview)**
- **[MES gateway integration](#mes-gateway-integration)**
  - [1. New configuration surface](#1-new-configuration-surface)
  - [2. Single-client vs multi-client mode](#2-single-client-vs-multi-client-mode)
  - [3. Configuration precedence and validation](#3-configuration-precedence-and-validation)
  - [4. New environment variables](#4-new-environment-variables)
- **[Configuration reference](#configuration-reference)**
  - [ConfigMap variables](#configmap-variables)
  - [Secret variables](#secret-variables)
- **[Migration scenarios](#migration-scenarios)**
  - [Scenario 1: No MES gateway integration (default)](#scenario-1-no-mes-gateway-integration-default)
  - [Scenario 2: Enable MES gateway in single-client mode](#scenario-2-enable-mes-gateway-in-single-client-mode)
  - [Scenario 3: Multi-client mode with Tenant Manager](#scenario-3-multi-client-mode-with-tenant-manager)
  - [Scenario 4: Webhook secret rotation](#scenario-4-webhook-secret-rotation)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

Chart version 1.3.0 is a **minor release** that adds configuration support for MES gateway (br-mes) integration. The MES gateway is a message channel: an application version that supports it sends and receives CCS messages through the gateway, and gets the gateway's events on a webhook.

**No breaking changes.** Existing installations continue to work without modification. The MES gateway integration is opt-in and disabled by default. Multi-client deployments using Tenant Manager can configure MES gateway credentials per client via External Connections, while single-client deployments use the new chart configuration surface.

| Aspect | v1.2.0 | v1.3.0 |
|--------|--------|--------|
| Chart version | 1.2.0 | 1.3.0 |
| App version | 1.3.1 | 1.3.1 (unchanged) |
| Breaking changes | N/A | None |
| New configuration fields | N/A | `brCcs.configmap.MES_GATEWAY_BASE_URL`, `MES_GATEWAY_INSTITUTION_CNPJ_BASE`, `MES_GATEWAY_CLIENT_ID`, `MES_WEBHOOK_RATE_LIMIT_PER_MINUTE` |
| New secret fields | N/A | `brCcs.secrets.MES_GATEWAY_CLIENT_SECRET`, `MES_WEBHOOK_SECRET`, `MES_WEBHOOK_SECRET_PREVIOUS` |

## MES gateway integration

### 1. New configuration surface

Chart 1.3.0 introduces six new configuration keys for MES gateway integration in **single-client mode**. Multi-client deployments ignore these chart-level settings and read MES gateway configuration from each client's Tenant Manager External Connection named `br-mes`.

The MES gateway configuration consists of:

- **Base URL** — MES gateway API endpoint
- **Institution CNPJ base** — 8-character CNPJ base identifying the financial institution
- **Client ID** — OAuth2 client identifier for gateway authentication
- **Client secret** — OAuth2 client secret (stored in Secret)
- **Webhook secret** — HMAC secret for validating incoming webhook signatures (stored in Secret)
- **Webhook secret (previous)** — Optional previous webhook secret for rotation support (stored in Secret)
- **Webhook rate limit** — Maximum webhook requests per minute (default 3000)

**All-or-nothing validation:** The application enforces that the base URL, institution CNPJ base, client ID, client secret, and current webhook secret are either all set or all blank. Partial configuration causes application startup failure.

### 2. Single-client vs multi-client mode

**Single-client mode:**

The application serves a single tenant. MES gateway configuration is provided via chart values (`brCcs.configmap` and `brCcs.secrets`) and rendered into the ConfigMap and Secret.

**Multi-client mode:**

The application serves multiple tenants via Tenant Manager. Each client's MES gateway configuration is stored in Tenant Manager as an External Connection named `br-mes`. The chart-level MES gateway settings are ignored — the application reads credentials dynamically per client at runtime.

> **Important:** The `MES_WEBHOOK_RATE_LIMIT_PER_MINUTE` setting applies in both single-client and multi-client modes. It limits the webhook requests of each client separately: every client has its own count, and the same limit applies to all of them. The application image named in this guide (1.3.1) does not read this setting, so it has no effect on that image.

### 3. Configuration precedence and validation

The chart renders MES gateway environment variables using the following precedence:

1. **`brCcs.extraEnvVars.MES_GATEWAY_*`** — Direct environment variable override (highest priority; chart skips ConfigMap/Secret rendering for that key)
2. **`brCcs.configmap.MES_GATEWAY_*`** — Component-level ConfigMap configuration
3. **`brCcs.secrets.MES_GATEWAY_*`** — Component-level Secret configuration
4. **Chart default** — `MES_WEBHOOK_RATE_LIMIT_PER_MINUTE: "3000"` (only variable with a default)

**Validation rules:**

The chart's `_validate.tpl` template enforces that MES gateway secrets are not accidentally placed in `brCcs.extraEnvVars` (which renders into the ConfigMap in plaintext):

**Before (v1.2.0):**

```yaml
{{- $secretKeys := list "LICENSE_KEY" "CCS_CRYPTO_MASTER_KEY" "POSTGRES_PASSWORD" "POSTGRES_REPLICA_PASSWORD" "REDIS_PASSWORD" "MULTI_TENANT_REDIS_PASSWORD" "STREAMING_SASL_PASSWORD" "MULTI_TENANT_SERVICE_API_KEY" "OBJECT_STORAGE_STA_SECRET_KEY" "OBJECT_STORAGE_CCS_SECRET_KEY" "REPORTER_CLIENT_SECRET" "STA_CLIENT_SECRET" "CRM_CLIENT_SECRET" "IDP_M2M_CLIENT_SECRET" -}}
```

**After (v1.3.0):**

```yaml
{{- $secretKeys := list "LICENSE_KEY" "CCS_CRYPTO_MASTER_KEY" "POSTGRES_PASSWORD" "POSTGRES_REPLICA_PASSWORD" "REDIS_PASSWORD" "MULTI_TENANT_REDIS_PASSWORD" "STREAMING_SASL_PASSWORD" "MULTI_TENANT_SERVICE_API_KEY" "OBJECT_STORAGE_STA_SECRET_KEY" "OBJECT_STORAGE_CCS_SECRET_KEY" "REPORTER_CLIENT_SECRET" "STA_CLIENT_SECRET" "CRM_CLIENT_SECRET" "IDP_M2M_CLIENT_SECRET" "MES_GATEWAY_CLIENT_SECRET" "MES_WEBHOOK_SECRET" "MES_WEBHOOK_SECRET_PREVIOUS" -}}
```

If an operator accidentally sets `brCcs.extraEnvVars.MES_GATEWAY_CLIENT_SECRET`, the chart will fail rendering with an error message directing them to use `brCcs.secrets` instead.

### 4. New environment variables

Chart 1.3.0 adds the following environment variables to the ConfigMap and Secret:

**ConfigMap variables (rendered only when explicitly set):**

| Variable | Purpose | Default |
|----------|---------|---------|
| `MES_GATEWAY_BASE_URL` | MES gateway API endpoint (e.g., `https://mes-gateway.example.com`) | None (blank = gateway not configured) |
| `MES_GATEWAY_INSTITUTION_CNPJ_BASE` | 8-character CNPJ base identifying the institution | None (blank = gateway not configured) |
| `MES_GATEWAY_CLIENT_ID` | OAuth2 client ID for gateway authentication | None (blank = gateway not configured) |
| `MES_WEBHOOK_RATE_LIMIT_PER_MINUTE` | Maximum webhook requests per minute for each client | `"3000"` |

**Secret variables (rendered only when explicitly set):**

| Variable | Purpose | Default |
|----------|---------|---------|
| `MES_GATEWAY_CLIENT_SECRET` | OAuth2 client secret for gateway authentication | None (blank = gateway not configured) |
| `MES_WEBHOOK_SECRET` | Current HMAC secret for webhook signature validation | None (blank = gateway not configured) |
| `MES_WEBHOOK_SECRET_PREVIOUS` | Previous HMAC secret for webhook signature validation during rotation | None (optional) |

> **Note:** The `MES_WEBHOOK_SECRET_PREVIOUS` variable is optional and only required during webhook secret rotation. It allows the application to accept webhooks signed with either the current or previous secret during the rotation window.

## Configuration reference

### ConfigMap variables

The ConfigMap template (`templates/configmap.yaml`) now includes a dedicated section for MES gateway configuration:

**Before (v1.2.0):**

```yaml
  {{- /* OBJECT STORAGE (optional — unset = no object storage) */}}
  {{- range $k := (list "OBJECT_STORAGE_CCS_ENDPOINT" "OBJECT_STORAGE_CCS_REGION" "OBJECT_STORAGE_CCS_BUCKET_NAME" "OBJECT_STORAGE_CCS_ACCESS_KEY_ID" "OBJECT_STORAGE_CCS_MAX_OBJECT_BYTES" "OBJECT_STORAGE_CCS_SSE_ALGORITHM" "OBJECT_STORAGE_STA_ENDPOINT" "OBJECT_STORAGE_STA_REGION" "OBJECT_STORAGE_STA_BUCKET_NAME" "OBJECT_STORAGE_STA_ACCESS_KEY_ID" "OBJECT_STORAGE_STA_MAX_OBJECT_BYTES" "OBJECT_STORAGE_STA_SSE_ALGORITHM") }}
  {{- if and (hasKey $cm $k) (ne (toString (index $cm $k)) "") (not (hasKey $extra $k)) }}
  {{ $k }}: {{ index $cm $k | quote }}
  {{- end }}
  {{- end }}
  {{- /* CCS RUNTIME KNOBS (optional — unset = app defaults) */}}
```

**After (v1.3.0):**

```yaml
  {{- /* OBJECT STORAGE (optional — unset = no object storage) */}}
  {{- range $k := (list "OBJECT_STORAGE_CCS_ENDPOINT" "OBJECT_STORAGE_CCS_REGION" "OBJECT_STORAGE_CCS_BUCKET_NAME" "OBJECT_STORAGE_CCS_ACCESS_KEY_ID" "OBJECT_STORAGE_CCS_MAX_OBJECT_BYTES" "OBJECT_STORAGE_CCS_SSE_ALGORITHM" "OBJECT_STORAGE_STA_ENDPOINT" "OBJECT_STORAGE_STA_REGION" "OBJECT_STORAGE_STA_BUCKET_NAME" "OBJECT_STORAGE_STA_ACCESS_KEY_ID" "OBJECT_STORAGE_STA_MAX_OBJECT_BYTES" "OBJECT_STORAGE_STA_SSE_ALGORITHM") }}
  {{- if and (hasKey $cm $k) (ne (toString (index $cm $k)) "") (not (hasKey $extra $k)) }}
  {{ $k }}: {{ index $cm $k | quote }}
  {{- end }}
  {{- end }}
  {{- /* MES GATEWAY (br-mes, SINGLE-CLIENT mode only; multi-client reads each client's
     Tenant Manager External Connection br-mes instead and ignores these). Blank = gateway
     not configured. The base URL, institution, client id, client secret and current
     webhook secret are all set or all blank (the app refuses a partial boot). The secrets
     (MES_GATEWAY_CLIENT_SECRET, MES_WEBHOOK_SECRET, MES_WEBHOOK_SECRET_PREVIOUS) live in
     templates/secrets.yaml. */}}
  {{- range $k := (list "MES_GATEWAY_BASE_URL" "MES_GATEWAY_INSTITUTION_CNPJ_BASE" "MES_GATEWAY_CLIENT_ID") }}
  {{- if and (hasKey $cm $k) (ne (toString (index $cm $k)) "") (not (hasKey $extra $k)) }}
  {{ $k }}: {{ index $cm $k | quote }}
  {{- end }}
  {{- end }}
  {{- if not (hasKey $extra "MES_WEBHOOK_RATE_LIMIT_PER_MINUTE") }}
  MES_WEBHOOK_RATE_LIMIT_PER_MINUTE: {{ $cm.MES_WEBHOOK_RATE_LIMIT_PER_MINUTE | default "3000" | quote }}
  {{- end }}
  {{- /* CCS RUNTIME KNOBS (optional — unset = app defaults) */}}
```

The template renders the three non-secret MES gateway variables only when they are explicitly set in `brCcs.configmap` and not overridden by `brCcs.extraEnvVars`. The rate limit variable always renders with the default value `"3000"` unless overridden.

### Secret variables

The Secret template (`templates/secrets.yaml`) now includes a dedicated section for MES gateway secrets:

**Before (v1.2.0):**

```yaml
  # IdP M2M client (read by lib-auth when IDP_DECLARATION_ENABLED=true)
  {{- range $k := (list "IDP_M2M_CLIENT_ID" "IDP_M2M_CLIENT_SECRET") }}
  {{- if index $s $k }}
  {{ $k }}: {{ index $s $k | quote }}
  {{- end }}
  {{- end }}
{{- end }}
{{- end }}
```

**After (v1.3.0):**

```yaml
  # IdP M2M client (read by lib-auth when IDP_DECLARATION_ENABLED=true)
  {{- range $k := (list "IDP_M2M_CLIENT_ID" "IDP_M2M_CLIENT_SECRET") }}
  {{- if index $s $k }}
  {{ $k }}: {{ index $s $k | quote }}
  {{- end }}
  {{- end }}

  # MES gateway secrets (br-mes, SINGLE-CLIENT mode only; multi-client reads them from
  # each client's Tenant Manager External Connection br-mes). Each renders only when set.
  {{- range $k := (list "MES_GATEWAY_CLIENT_SECRET" "MES_WEBHOOK_SECRET" "MES_WEBHOOK_SECRET_PREVIOUS") }}
  {{- if index $s $k }}
  {{ $k }}: {{ index $s $k | quote }}
  {{- end }}
  {{- end }}
{{- end }}
{{- end }}
```

Each secret variable renders only when explicitly set in `brCcs.secrets`. The `MES_WEBHOOK_SECRET_PREVIOUS` variable is optional and only required during secret rotation.

## Migration scenarios

### Scenario 1: No MES gateway integration (default)

**Current configuration (v1.2.0):**

```yaml
# No MES gateway configuration
brCcs:
  configmap: {}
  secrets: {}
```

**Action required:** None. The MES gateway integration is disabled by default. No new environment variables are rendered when the configuration is blank.

**Result after upgrade:** No configuration changes. Application continues without MES gateway connectivity.

---

### Scenario 2: Enable MES gateway in single-client mode

**Use case:** Single-tenant deployment that needs to exchange CCS messages through the MES gateway. This scenario needs an application version that supports the MES gateway; the application image named in this guide (1.3.1) does not.

**Required configuration (v1.3.0):**

```yaml
brCcs:
  configmap:
    MES_GATEWAY_BASE_URL: "https://mes-gateway.example.com"
    MES_GATEWAY_INSTITUTION_CNPJ_BASE: "12345678"
    MES_GATEWAY_CLIENT_ID: "br-ccs-client"
    MES_WEBHOOK_RATE_LIMIT_PER_MINUTE: "5000"  # Optional; default is 3000
  secrets:
    MES_GATEWAY_CLIENT_SECRET: "oauth2-client-secret-value"
    MES_WEBHOOK_SECRET: "webhook-hmac-secret-value"
```

> **Important:** All five required fields (`BASE_URL`, `INSTITUTION_CNPJ_BASE`, `CLIENT_ID`, `CLIENT_SECRET`, `WEBHOOK_SECRET`) must be set together. The application will refuse to start if any required field is missing while others are present.

**Migration steps:**

1. **Obtain MES gateway credentials:** Contact your MES gateway provider to provision OAuth2 client credentials and a webhook HMAC secret for your br-ccs instance.

2. **Update values file:** Add the MES gateway configuration to your `values.yaml`:

   ```yaml
   brCcs:
     configmap:
       MES_GATEWAY_BASE_URL: "https://mes-gateway.example.com"
       MES_GATEWAY_INSTITUTION_CNPJ_BASE: "12345678"
       MES_GATEWAY_CLIENT_ID: "br-ccs-client"
     secrets:
       MES_GATEWAY_CLIENT_SECRET: "oauth2-client-secret-value"
       MES_WEBHOOK_SECRET: "webhook-hmac-secret-value"
   ```

3. **Upgrade to v1.3.0:**

   ```bash
   helm upgrade br-ccs oci://registry-1.docker.io/lerianstudio/br-ccs-helm \
     --version 1.3.0 -n br-ccs \
     -f values.yaml
   ```

4. **Verify MES gateway connectivity:** Check application logs for successful MES gateway authentication:

   ```bash
   kubectl -n br-ccs logs deployment/br-ccs | grep -i "mes.*gateway"
   ```

**Alternative: Use existing Secret:**

If you manage secrets externally (e.g., via a secrets manager or GitOps tool), you can reference an existing Secret instead of embedding credentials in values:

```yaml
brCcs:
  useExistingSecret: true
  existingSecretName: "br-ccs-mes-credentials"
  configmap:
    MES_GATEWAY_BASE_URL: "https://mes-gateway.example.com"
    MES_GATEWAY_INSTITUTION_CNPJ_BASE: "12345678"
    MES_GATEWAY_CLIENT_ID: "br-ccs-client"
```

The existing Secret must contain the keys `MES_GATEWAY_CLIENT_SECRET` and `MES_WEBHOOK_SECRET`.

**Result after upgrade:** Application starts with MES gateway integration enabled. ConfigMap contains the base URL, institution CNPJ base, client ID, and rate limit. Secret contains the client secret and webhook secret.

---

### Scenario 3: Multi-client mode with Tenant Manager

**Use case:** Multi-tenant deployment where each client has its own MES gateway credentials managed via Tenant Manager External Connections. This scenario needs an application version that supports the MES gateway; the application image named in this guide (1.3.1) does not.

**Current configuration (v1.2.0):**

```yaml
brCcs:
  configmap:
    MULTI_TENANT_ENABLED: "true"
  secrets:
    MULTI_TENANT_SERVICE_API_KEY: "tenant-manager-api-key"
```

**Action required:** None at the chart level. MES gateway credentials are configured per client in Tenant Manager as External Connections named `br-mes`. The chart-level MES gateway settings are ignored in multi-client mode.

**Tenant Manager External Connection configuration:**

For each client that requires MES gateway integration, create an External Connection in Tenant Manager with the following properties:

- **Connection name:** `br-mes`
- **Connection type:** Custom
- **Configuration fields:**
  - `base_url`: MES gateway API endpoint
  - `institution_cnpj_base`: 8-character CNPJ base
  - `client_id`: OAuth2 client ID
  - `client_secret`: OAuth2 client secret
  - `webhook_secret`: HMAC secret for webhook validation

> **Note:** The `MES_WEBHOOK_RATE_LIMIT_PER_MINUTE` setting in the chart configuration sets one limit value for all clients, and each client is counted separately against it. The chart has no setting for a different value per client.

**Result after upgrade:** Application continues to read MES gateway credentials from Tenant Manager External Connections. Chart-level MES gateway configuration is ignored. The webhook rate limit applies to each client separately.

---

### Scenario 4: Webhook secret rotation

**Use case:** Rotating the MES webhook HMAC secret without downtime. The application must accept webhooks signed with either the current or previous secret during the rotation window. This scenario needs an application version that supports the MES gateway; the application image named in this guide (1.3.1) does not.

**Current configuration (v1.3.0):**

```yaml
brCcs:
  configmap:
    MES_GATEWAY_BASE_URL: "https://mes-gateway.example.com"
    MES_GATEWAY_INSTITUTION_CNPJ_BASE: "12345678"
    MES_GATEWAY_CLIENT_ID: "br-ccs-client"
  secrets:
    MES_GATEWAY_CLIENT_SECRET: "oauth2-client-secret-value"
    MES_WEBHOOK_SECRET: "current-webhook-secret"
```

**Migration steps:**

1. **Generate new webhook secret:** Create a new HMAC secret for webhook signature validation.

2. **Add previous secret to configuration:** Update your values file to include both the current and new secrets:

   ```yaml
   brCcs:
     secrets:
       MES_GATEWAY_CLIENT_SECRET: "oauth2-client-secret-value"
       MES_WEBHOOK_SECRET: "new-webhook-secret"
       MES_WEBHOOK_SECRET_PREVIOUS: "current-webhook-secret"
   ```

3. **Upgrade the application:**

   ```bash
   helm upgrade br-ccs oci://registry-1.docker.io/lerianstudio/br-ccs-helm \
     --version 1.3.0 -n br-ccs \
     -f values.yaml
   ```

4. **Update MES gateway webhook configuration:** Configure the MES gateway to sign webhooks with the new secret. The application will accept webhooks signed with either the current or previous secret during the rotation window.

5. **Verify webhook processing:** Monitor application logs to confirm that webhooks are being validated successfully with the new secret:

   ```bash
   kubectl -n br-ccs logs deployment/br-ccs | grep -i "webhook.*signature"
   ```

6. **Remove previous secret:** After confirming that all webhooks are using the new secret (typically 24-48 hours), remove the previous secret from your configuration:

   ```yaml
   brCcs:
     secrets:
       MES_GATEWAY_CLIENT_SECRET: "oauth2-client-secret-value"
       MES_WEBHOOK_SECRET: "new-webhook-secret"
       # MES_WEBHOOK_SECRET_PREVIOUS removed
   ```

7. **Upgrade again to finalize rotation:**

   ```bash
   helm upgrade br-ccs oci://registry-1.docker.io/lerianstudio/br-ccs-helm \
     --version 1.3.0 -n br-ccs \
     -f values.yaml
   ```

> **Important:** The `MES_WEBHOOK_SECRET_PREVIOUS` variable requires `MES_WEBHOOK_SECRET` to be set. Setting only the previous secret without a current secret will cause application startup failure.

**Result after rotation:** Application accepts webhooks signed with the new secret only. The previous secret is no longer valid.

## Preview changes before upgrading

```bash
helm diff upgrade br-ccs oci://registry-1.docker.io/lerianstudio/br-ccs-helm --version 1.3.0 -n br-ccs
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade br-ccs oci://registry-1.docker.io/lerianstudio/br-ccs-helm --version 1.3.0 -n br-ccs
```
<!-- {% endraw %} -->
