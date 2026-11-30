<!-- {% raw %} -->
# Helm Upgrade from v2.8.0 to v2.9.0

## Topics

- **[Overview](#overview)**
- **[Features](#features)**
  - [1. Application version bump to 1.7.0](#1-application-version-bump-to-170)
  - [2. CNAB return download rate limiting](#2-cnab-return-download-rate-limiting)
  - [3. Collections background job intervals](#3-collections-background-job-intervals)
  - [4. Collections SILOC integration](#4-collections-siloc-integration)
  - [5. Boleto maintenance conference configuration](#5-boleto-maintenance-conference-configuration)
  - [6. CNAB file encryption and amendments](#6-cnab-file-encryption-and-amendments)
  - [7. Antifraud partner destination controls](#7-antifraud-partner-destination-controls)
  - [8. Reconciliation outcome source minimum age](#8-reconciliation-outcome-source-minimum-age)
  - [9. Additional secrets for SILOC and CNAB](#9-additional-secrets-for-siloc-and-cnab)
- **[Configuration Reference](#configuration-reference)**
- **[Migration Steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This guide covers the `plugin-br-payments` chart upgrade from `2.8.0` to `2.9.0`. The application version advances from `1.6.0` to `1.7.0`, introducing new configuration options for rate limiting, background job scheduling, CNAB file encryption, antifraud partner controls, and collections integration with SILOC. All new configuration keys are optional and rendered only when explicitly set, so the default upgrade path does not trigger a ConfigMap checksum change or pod restart unless you supply new values.

Existing deployments can upgrade without values changes. Operators who wish to enable the new features must add the corresponding keys to their values overlays.

## Features

### 1. Application version bump to 1.7.0

The chart now deploys application version `1.7.0` (previously `1.6.0`). The image tag in `values.yaml` and the `appVersion` in `Chart.yaml` were both updated to reflect this release.

**Before (v2.8.0):**

```yaml
app:
  image:
    tag: "1.6.0"
```

**After (v2.9.0):**

```yaml
app:
  image:
    tag: "1.7.0"
```

**Operational impact:**

The upgrade will pull the `1.7.0` image and trigger a rolling restart of all plugin pods. Verify image pull secrets and registry access before upgrading if your cluster uses a private registry.

### 2. CNAB return download rate limiting

Two new optional environment variables control the rate limit for CNAB return file downloads:

- `CNAB_RETURN_DOWNLOAD_RATE_LIMIT_MAX`: maximum number of download requests allowed within the window
- `CNAB_RETURN_DOWNLOAD_RATE_LIMIT_WINDOW_SEC`: time window in seconds for the rate limit

**Template change:**

**After (v2.9.0):**

```yaml
{{- if hasKey $cm "CNAB_RETURN_DOWNLOAD_RATE_LIMIT_MAX" }}
CNAB_RETURN_DOWNLOAD_RATE_LIMIT_MAX: {{ index $cm "CNAB_RETURN_DOWNLOAD_RATE_LIMIT_MAX" | quote }}
{{- end }}
{{- if hasKey $cm "CNAB_RETURN_DOWNLOAD_RATE_LIMIT_WINDOW_SEC" }}
CNAB_RETURN_DOWNLOAD_RATE_LIMIT_WINDOW_SEC: {{ index $cm "CNAB_RETURN_DOWNLOAD_RATE_LIMIT_WINDOW_SEC" | quote }}
{{- end }}
```

**Operational impact:**

These keys are not rendered by default. If you do not set them in your values overlay, the application will use its internal defaults (consult the application documentation for default behavior). To enable explicit rate limiting, add the keys to `app.configmap`:

```yaml
app:
  configmap:
    CNAB_RETURN_DOWNLOAD_RATE_LIMIT_MAX: "100"
    CNAB_RETURN_DOWNLOAD_RATE_LIMIT_WINDOW_SEC: "60"
```

### 3. Collections background job intervals

The chart now supports eleven new optional environment variables that control the polling and execution intervals for collections background jobs:

- `COLLECTIONS_CALENDAR_SYNC_INTERVAL_SEC`: interval for syncing the collections calendar
- `COLLECTIONS_OVERDUE_SWEEP_INTERVAL_SEC`: interval for sweeping overdue collections
- `COLLECTIONS_NOTICE_ASSOCIATION_INTERVAL_SEC`: interval for associating notices
- `COLLECTIONS_SETTLEMENT_FOLLOW_UP_INTERVAL_SEC`: interval for settlement follow-up
- `COLLECTIONS_CREDIT_RELEASE_INTERVAL_SEC`: interval for credit release
- `COLLECTIONS_CREDIT_CONVERGENCE_INTERVAL_SEC`: interval for credit convergence
- `COLLECTIONS_ACCOUNT_SWEEP_INTERVAL_SEC`: interval for account sweeping
- `COLLECTIONS_MAINTENANCE_CONFERENCE_INTERVAL_SEC`: interval for maintenance conference
- `COLLECTIONS_QUEUE_WATCH_INTERVAL_SEC`: interval for queue watching
- `COLLECTIONS_RECEIVER_OUTCOME_DISPATCH_INTERVAL_SEC`: interval for receiver outcome dispatch
- `COLLECTIONS_TECHNICAL_PURGE_INTERVAL_SEC`: interval for technical purge

**Template change:**

**After (v2.9.0):**

```yaml
{{- if hasKey $cm "COLLECTIONS_CALENDAR_SYNC_INTERVAL_SEC" }}
COLLECTIONS_CALENDAR_SYNC_INTERVAL_SEC: {{ index $cm "COLLECTIONS_CALENDAR_SYNC_INTERVAL_SEC" | quote }}
{{- end }}
{{- if hasKey $cm "COLLECTIONS_OVERDUE_SWEEP_INTERVAL_SEC" }}
COLLECTIONS_OVERDUE_SWEEP_INTERVAL_SEC: {{ index $cm "COLLECTIONS_OVERDUE_SWEEP_INTERVAL_SEC" | quote }}
{{- end }}
{{- if hasKey $cm "COLLECTIONS_NOTICE_ASSOCIATION_INTERVAL_SEC" }}
COLLECTIONS_NOTICE_ASSOCIATION_INTERVAL_SEC: {{ index $cm "COLLECTIONS_NOTICE_ASSOCIATION_INTERVAL_SEC" | quote }}
{{- end }}
{{- if hasKey $cm "COLLECTIONS_SETTLEMENT_FOLLOW_UP_INTERVAL_SEC" }}
COLLECTIONS_SETTLEMENT_FOLLOW_UP_INTERVAL_SEC: {{ index $cm "COLLECTIONS_SETTLEMENT_FOLLOW_UP_INTERVAL_SEC" | quote }}
{{- end }}
{{- if hasKey $cm "COLLECTIONS_CREDIT_RELEASE_INTERVAL_SEC" }}
COLLECTIONS_CREDIT_RELEASE_INTERVAL_SEC: {{ index $cm "COLLECTIONS_CREDIT_RELEASE_INTERVAL_SEC" | quote }}
{{- end }}
{{- if hasKey $cm "COLLECTIONS_CREDIT_CONVERGENCE_INTERVAL_SEC" }}
COLLECTIONS_CREDIT_CONVERGENCE_INTERVAL_SEC: {{ index $cm "COLLECTIONS_CREDIT_CONVERGENCE_INTERVAL_SEC" | quote }}
{{- end }}
{{- if hasKey $cm "COLLECTIONS_ACCOUNT_SWEEP_INTERVAL_SEC" }}
COLLECTIONS_ACCOUNT_SWEEP_INTERVAL_SEC: {{ index $cm "COLLECTIONS_ACCOUNT_SWEEP_INTERVAL_SEC" | quote }}
{{- end }}
{{- if hasKey $cm "COLLECTIONS_MAINTENANCE_CONFERENCE_INTERVAL_SEC" }}
COLLECTIONS_MAINTENANCE_CONFERENCE_INTERVAL_SEC: {{ index $cm "COLLECTIONS_MAINTENANCE_CONFERENCE_INTERVAL_SEC" | quote }}
{{- end }}
{{- if hasKey $cm "COLLECTIONS_QUEUE_WATCH_INTERVAL_SEC" }}
COLLECTIONS_QUEUE_WATCH_INTERVAL_SEC: {{ index $cm "COLLECTIONS_QUEUE_WATCH_INTERVAL_SEC" | quote }}
{{- end }}
{{- if hasKey $cm "COLLECTIONS_RECEIVER_OUTCOME_DISPATCH_INTERVAL_SEC" }}
COLLECTIONS_RECEIVER_OUTCOME_DISPATCH_INTERVAL_SEC: {{ index $cm "COLLECTIONS_RECEIVER_OUTCOME_DISPATCH_INTERVAL_SEC" | quote }}
{{- end }}
{{- if hasKey $cm "COLLECTIONS_TECHNICAL_PURGE_INTERVAL_SEC" }}
COLLECTIONS_TECHNICAL_PURGE_INTERVAL_SEC: {{ index $cm "COLLECTIONS_TECHNICAL_PURGE_INTERVAL_SEC" | quote }}
{{- end }}
```

**Operational impact:**

These keys are not rendered by default. The application will use its internal defaults for each background job interval. To override any interval, add the corresponding key to `app.configmap`:

```yaml
app:
  configmap:
    COLLECTIONS_CALENDAR_SYNC_INTERVAL_SEC: "3600"
    COLLECTIONS_OVERDUE_SWEEP_INTERVAL_SEC: "1800"
    COLLECTIONS_NOTICE_ASSOCIATION_INTERVAL_SEC: "900"
```

> **Note:** All interval values are in seconds. Consult the application documentation for recommended ranges and default values.

### 4. Collections SILOC integration

A new optional environment variable `COLLECTIONS_SILOC_BASE_URL` allows the collections module to integrate with a SILOC service:

**Template change:**

**After (v2.9.0):**

```yaml
{{- if hasKey $cm "COLLECTIONS_SILOC_BASE_URL" }}
COLLECTIONS_SILOC_BASE_URL: {{ index $cm "COLLECTIONS_SILOC_BASE_URL" | quote }}
{{- end }}
```

**Operational impact:**

This key is not rendered by default. If you do not set it, the collections module will not attempt SILOC integration. To enable SILOC, add the base URL to `app.configmap`:

```yaml
app:
  configmap:
    COLLECTIONS_SILOC_BASE_URL: "https://siloc.example.com"
```

### 5. Boleto maintenance conference configuration

Six new optional environment variables control the boleto maintenance conference behavior (cancellation and amendment checks):

- `BOLETO_CANCELLATION_PENDING_CHECK_AFTER`: duration after which a pending cancellation is checked
- `BOLETO_CANCELLATION_ACCEPTED_CHECK_AFTER`: duration after which an accepted cancellation is checked
- `BOLETO_AMENDMENT_PENDING_CHECK_AFTER`: duration after which a pending amendment is checked
- `BOLETO_MAINTENANCE_CHECK_MAX_BACKOFF`: maximum backoff duration for maintenance checks
- `BOLETO_MAINTENANCE_CHECK_ERROR_AFTER`: duration after which a check error is raised
- `BOLETO_MAINTENANCE_PENDING_ALERT_AFTER`: duration after which a pending alert is raised

**Template change:**

**After (v2.9.0):**

```yaml
{{- if hasKey $cm "BOLETO_CANCELLATION_PENDING_CHECK_AFTER" }}
BOLETO_CANCELLATION_PENDING_CHECK_AFTER: {{ index $cm "BOLETO_CANCELLATION_PENDING_CHECK_AFTER" | quote }}
{{- end }}
{{- if hasKey $cm "BOLETO_CANCELLATION_ACCEPTED_CHECK_AFTER" }}
BOLETO_CANCELLATION_ACCEPTED_CHECK_AFTER: {{ index $cm "BOLETO_CANCELLATION_ACCEPTED_CHECK_AFTER" | quote }}
{{- end }}
{{- if hasKey $cm "BOLETO_AMENDMENT_PENDING_CHECK_AFTER" }}
BOLETO_AMENDMENT_PENDING_CHECK_AFTER: {{ index $cm "BOLETO_AMENDMENT_PENDING_CHECK_AFTER" | quote }}
{{- end }}
{{- if hasKey $cm "BOLETO_MAINTENANCE_CHECK_MAX_BACKOFF" }}
BOLETO_MAINTENANCE_CHECK_MAX_BACKOFF: {{ index $cm "BOLETO_MAINTENANCE_CHECK_MAX_BACKOFF" | quote }}
{{- end }}
{{- if hasKey $cm "BOLETO_MAINTENANCE_CHECK_ERROR_AFTER" }}
BOLETO_MAINTENANCE_CHECK_ERROR_AFTER: {{ index $cm "BOLETO_MAINTENANCE_CHECK_ERROR_AFTER" | quote }}
{{- end }}
{{- if hasKey $cm "BOLETO_MAINTENANCE_PENDING_ALERT_AFTER" }}
BOLETO_MAINTENANCE_PENDING_ALERT_AFTER: {{ index $cm "BOLETO_MAINTENANCE_PENDING_ALERT_AFTER" | quote }}
{{- end }}
```

**Operational impact:**

These keys are not rendered by default. The application will use its internal defaults for maintenance conference timing. To override any duration, add the corresponding key to `app.configmap`:

```yaml
app:
  configmap:
    BOLETO_CANCELLATION_PENDING_CHECK_AFTER: "5m"
    BOLETO_CANCELLATION_ACCEPTED_CHECK_AFTER: "10m"
    BOLETO_AMENDMENT_PENDING_CHECK_AFTER: "5m"
    BOLETO_MAINTENANCE_CHECK_MAX_BACKOFF: "1h"
    BOLETO_MAINTENANCE_CHECK_ERROR_AFTER: "24h"
    BOLETO_MAINTENANCE_PENDING_ALERT_AFTER: "48h"
```

> **Note:** Duration values should be specified in Go duration format (e.g., `5m`, `1h`, `24h`). Consult the application documentation for recommended values.

### 6. CNAB file encryption and amendments

Two new optional environment variables control CNAB file encryption and amendment processing:

- `CNAB_FILE_ENCRYPTION_KEY_ID`: identifier for the encryption key used to seal CNAB files
- `CNAB_AMENDMENTS_ENABLED`: boolean flag to enable or disable CNAB amendment processing

**Template change:**

**After (v2.9.0):**

```yaml
{{- if hasKey $cm "CNAB_FILE_ENCRYPTION_KEY_ID" }}
CNAB_FILE_ENCRYPTION_KEY_ID: {{ index $cm "CNAB_FILE_ENCRYPTION_KEY_ID" | quote }}
{{- end }}
{{- if hasKey $cm "CNAB_AMENDMENTS_ENABLED" }}
CNAB_AMENDMENTS_ENABLED: {{ index $cm "CNAB_AMENDMENTS_ENABLED" | quote }}
{{- end }}
```

**Operational impact:**

These keys are not rendered by default. If you do not set them, CNAB files will not be encrypted and amendments will not be processed. To enable CNAB encryption and amendments, add the keys to `app.configmap`:

```yaml
app:
  configmap:
    CNAB_FILE_ENCRYPTION_KEY_ID: "key-12345"
    CNAB_AMENDMENTS_ENABLED: "true"
```

> **Important:** The encryption key itself must be provided via the new `CNAB_FILE_ENCRYPTION_KEYS` secret (see [9. Additional secrets for SILOC and CNAB](#9-additional-secrets-for-siloc-and-cnab)).

### 7. Antifraud partner destination controls

Four new optional environment variables control antifraud partner destination validation and secrets management:

- `ANTIFRAUD_ALLOWED_PRIVATE_HOSTS`: comma-separated list of private hosts allowed for antifraud requests
- `ANTIFRAUD_PARTNER_HOSTS`: comma-separated list of approved partner hosts
- `ANTIFRAUD_PARTNER_TOKEN_URLS`: comma-separated list of partner token URLs
- `ANTIFRAUD_SECRETS_BACKEND`: backend type for antifraud secrets storage

**Template change:**

**After (v2.9.0):**

```yaml
{{- if hasKey $cm "ANTIFRAUD_ALLOWED_PRIVATE_HOSTS" }}
ANTIFRAUD_ALLOWED_PRIVATE_HOSTS: {{ index $cm "ANTIFRAUD_ALLOWED_PRIVATE_HOSTS" | quote }}
{{- end }}
{{- if hasKey $cm "ANTIFRAUD_PARTNER_HOSTS" }}
ANTIFRAUD_PARTNER_HOSTS: {{ index $cm "ANTIFRAUD_PARTNER_HOSTS" | quote }}
{{- end }}
{{- if hasKey $cm "ANTIFRAUD_PARTNER_TOKEN_URLS" }}
ANTIFRAUD_PARTNER_TOKEN_URLS: {{ index $cm "ANTIFRAUD_PARTNER_TOKEN_URLS" | quote }}
{{- end }}
{{- if hasKey $cm "ANTIFRAUD_SECRETS_BACKEND" }}
ANTIFRAUD_SECRETS_BACKEND: {{ index $cm "ANTIFRAUD_SECRETS_BACKEND" | quote }}
{{- end }}
```

**Operational impact:**

These keys are not rendered by default. The application will not enforce partner destination controls unless you explicitly configure them. To enable antifraud partner controls, add the keys to `app.configmap`:

```yaml
app:
  configmap:
    ANTIFRAUD_ALLOWED_PRIVATE_HOSTS: "10.0.0.0/8,172.16.0.0/12"
    ANTIFRAUD_PARTNER_HOSTS: "partner1.example.com,partner2.example.com"
    ANTIFRAUD_PARTNER_TOKEN_URLS: "https://partner1.example.com/token,https://partner2.example.com/token"
    ANTIFRAUD_SECRETS_BACKEND: "vault"
```

> **Note:** The `ANTIFRAUD_ALLOWED_PRIVATE_HOSTS` value should be a comma-separated list of CIDR ranges or hostnames. The `ANTIFRAUD_PARTNER_HOSTS` and `ANTIFRAUD_PARTNER_TOKEN_URLS` values should be comma-separated lists of hostnames and URLs, respectively.

### 8. Reconciliation outcome source minimum age

A new optional environment variable `RECONCILIATION_OUTCOME_SOURCE_MIN_AGE` controls the minimum age of an outcome source before it is eligible for reconciliation:

**Template change:**

**After (v2.9.0):**

```yaml
{{- if hasKey $cm "RECONCILIATION_OUTCOME_SOURCE_MIN_AGE" }}
RECONCILIATION_OUTCOME_SOURCE_MIN_AGE: {{ index $cm "RECONCILIATION_OUTCOME_SOURCE_MIN_AGE" | quote }}
{{- end }}
```

**Operational impact:**

This key is not rendered by default. The application will use its internal default for outcome source minimum age. To override the minimum age, add the key to `app.configmap`:

```yaml
app:
  configmap:
    RECONCILIATION_OUTCOME_SOURCE_MIN_AGE: "24h"
```

> **Note:** Duration values should be specified in Go duration format (e.g., `24h`, `48h`). Consult the application documentation for recommended values.

### 9. Additional secrets for SILOC and CNAB

Three new secret keys were added to the `templates/secrets.yaml` template to support SILOC integration and CNAB file encryption:

- `COLLECTIONS_SILOC_CLIENT_ID`: OAuth2 client ID for SILOC integration
- `COLLECTIONS_SILOC_CLIENT_SECRET`: OAuth2 client secret for SILOC integration
- `CNAB_FILE_ENCRYPTION_KEYS`: encryption keys for sealing CNAB files

**Template change:**

**Before (v2.8.0):**

```yaml
{{- range $key := list "POSTGRES_PASSWORD" "POSTGRES_REPLICA_PASSWORD" "PROVIDER_CLIENT_ID" "PROVIDER_CLIENT_SECRET" "BTG_WEBHOOK_HMAC_SECRET" "INTERNAL_API_KEY" "INTERNAL_API_KEY_PREVIOUS" "CREDENTIAL_ENCRYPTION_KEY" "CREDENTIAL_ENCRYPTION_KEY_PREVIOUS" "LICENSE_KEY" "PLUGIN_AUTH_CLIENT_ID" "PLUGIN_AUTH_CLIENT_SECRET" "MULTI_TENANT_SERVICE_API_KEY" "CONSULT_AUDIT_HMAC_KEY" "IDP_M2M_CLIENT_ID" "IDP_M2M_CLIENT_SECRET" "SANDBOX_FAKEBTG_ADMIN_KEY" "COLLECTIONS_POSTGRES_PASSWORD" "COLLECTIONS_PCR_CLIENT_ID" "COLLECTIONS_PCR_CLIENT_SECRET" "COLLECTIONS_CURSOR_HMAC_KEY" }}
```

**After (v2.9.0):**

```yaml
{{- range $key := list "POSTGRES_PASSWORD" "POSTGRES_REPLICA_PASSWORD" "PROVIDER_CLIENT_ID" "PROVIDER_CLIENT_SECRET" "BTG_WEBHOOK_HMAC_SECRET" "INTERNAL_API_KEY" "INTERNAL_API_KEY_PREVIOUS" "CREDENTIAL_ENCRYPTION_KEY" "CREDENTIAL_ENCRYPTION_KEY_PREVIOUS" "LICENSE_KEY" "PLUGIN_AUTH_CLIENT_ID" "PLUGIN_AUTH_CLIENT_SECRET" "MULTI_TENANT_SERVICE_API_KEY" "CONSULT_AUDIT_HMAC_KEY" "IDP_M2M_CLIENT_ID" "IDP_M2M_CLIENT_SECRET" "SANDBOX_FAKEBTG_ADMIN_KEY" "COLLECTIONS_POSTGRES_PASSWORD" "COLLECTIONS_PCR_CLIENT_ID" "COLLECTIONS_PCR_CLIENT_SECRET" "COLLECTIONS_CURSOR_HMAC_KEY" "COLLECTIONS_SILOC_CLIENT_ID" "COLLECTIONS_SILOC_CLIENT_SECRET" "CNAB_FILE_ENCRYPTION_KEYS" }}
```

**Operational impact:**

These secret keys are optional and only rendered when explicitly set in `app.secrets`. If you do not set them, the corresponding features (SILOC integration and CNAB file encryption) will not be available. To enable SILOC integration, add the client ID and secret to `app.secrets`:

```yaml
app:
  secrets:
    COLLECTIONS_SILOC_CLIENT_ID: "siloc-client-id"
    COLLECTIONS_SILOC_CLIENT_SECRET: "siloc-client-secret"
```

To enable CNAB file encryption, add the encryption keys to `app.secrets`:

```yaml
app:
  secrets:
    CNAB_FILE_ENCRYPTION_KEYS: '{"key-12345":"base64-encoded-key"}'
```

> **Important:** The `CNAB_FILE_ENCRYPTION_KEYS` value should be a JSON object mapping key IDs to base64-encoded encryption keys. The key ID must match the value of `CNAB_FILE_ENCRYPTION_KEY_ID` in `app.configmap`.

## Configuration Reference

| Setting | v2.8.0 | v2.9.0 | Description |
|---------|--------|--------|-------------|
| `appVersion` | `1.6.0` | `1.7.0` | Application version deployed by the chart |
| `app.image.tag` | `"1.6.0"` | `"1.7.0"` | Docker image tag for the plugin |
| `app.configmap.CNAB_RETURN_DOWNLOAD_RATE_LIMIT_MAX` | n/a | optional | Maximum CNAB return download requests per window |
| `app.configmap.CNAB_RETURN_DOWNLOAD_RATE_LIMIT_WINDOW_SEC` | n/a | optional | CNAB return download rate limit window in seconds |
| `app.configmap.COLLECTIONS_CALENDAR_SYNC_INTERVAL_SEC` | n/a | optional | Collections calendar sync interval in seconds |
| `app.configmap.COLLECTIONS_OVERDUE_SWEEP_INTERVAL_SEC` | n/a | optional | Collections overdue sweep interval in seconds |
| `app.configmap.COLLECTIONS_NOTICE_ASSOCIATION_INTERVAL_SEC` | n/a | optional | Collections notice association interval in seconds |
| `app.configmap.COLLECTIONS_SETTLEMENT_FOLLOW_UP_INTERVAL_SEC` | n/a | optional | Collections settlement follow-up interval in seconds |
| `app.configmap.COLLECTIONS_CREDIT_RELEASE_INTERVAL_SEC` | n/a | optional | Collections credit release interval in seconds |
| `app.configmap.COLLECTIONS_CREDIT_CONVERGENCE_INTERVAL_SEC` | n/a | optional | Collections credit convergence interval in seconds |
| `app.configmap.COLLECTIONS_ACCOUNT_SWEEP_INTERVAL_SEC` | n/a | optional | Collections account sweep interval in seconds |
| `app.configmap.COLLECTIONS_MAINTENANCE_CONFERENCE_INTERVAL_SEC` | n/a | optional | Collections maintenance conference interval in seconds |
| `app.configmap.COLLECTIONS_QUEUE_WATCH_INTERVAL_SEC` | n/a | optional | Collections queue watch interval in seconds |
| `app.configmap.COLLECTIONS_RECEIVER_OUTCOME_DISPATCH_INTERVAL_SEC` | n/a | optional | Collections receiver outcome dispatch interval in seconds |
| `app.configmap.COLLECTIONS_TECHNICAL_PURGE_INTERVAL_SEC` | n/a | optional | Collections technical purge interval in seconds |
| `app.configmap.COLLECTIONS_SILOC_BASE_URL` | n/a | optional | Base URL for SILOC integration |
| `app.configmap.BOLETO_CANCELLATION_PENDING_CHECK_AFTER` | n/a | optional | Duration after which a pending cancellation is checked |
| `app.configmap.BOLETO_CANCELLATION_ACCEPTED_CHECK_AFTER` | n/a | optional | Duration after which an accepted cancellation is checked |
| `app.configmap.BOLETO_AMENDMENT_PENDING_CHECK_AFTER` | n/a | optional | Duration after which a pending amendment is checked |
| `app.configmap.BOLETO_MAINTENANCE_CHECK_MAX_BACKOFF` | n/a | optional | Maximum backoff duration for maintenance checks |
| `app.configmap.BOLETO_MAINTENANCE_CHECK_ERROR_AFTER` | n/a | optional | Duration after which a check error is raised |
| `app.configmap.BOLETO_MAINTENANCE_PENDING_ALERT_AFTER` | n/a | optional | Duration after which a pending alert is raised |
| `app.configmap.CNAB_FILE_ENCRYPTION_KEY_ID` | n/a | optional | Encryption key ID for CNAB file sealing |
| `app.configmap.CNAB_AMENDMENTS_ENABLED` | n/a | optional | Enable CNAB amendment processing |
| `app.configmap.ANTIFRAUD_ALLOWED_PRIVATE_HOSTS` | n/a | optional | Comma-separated list of allowed private hosts |
| `app.configmap.ANTIFRAUD_PARTNER_HOSTS` | n/a | optional | Comma-separated list of approved partner hosts |
| `app.configmap.ANTIFRAUD_PARTNER_TOKEN_URLS` | n/a | optional | Comma-separated list of partner token URLs |
| `app.configmap.ANTIFRAUD_SECRETS_BACKEND` | n/a | optional | Backend type for antifraud secrets storage |
| `app.configmap.RECONCILIATION_OUTCOME_SOURCE_MIN_AGE` | n/a | optional | Minimum age of outcome source for reconciliation |
| `app.secrets.COLLECTIONS_SILOC_CLIENT_ID` | n/a | optional | OAuth2 client ID for SILOC integration |
| `app.secrets.COLLECTIONS_SILOC_CLIENT_SECRET` | n/a | optional | OAuth2 client secret for SILOC integration |
| `app.secrets.CNAB_FILE_ENCRYPTION_KEYS` | n/a | optional | JSON object mapping key IDs to encryption keys |

## Migration Steps

1. Review the new configuration options in the [Configuration Reference](#configuration-reference) section and decide which features you want to enable.

2. If you want to enable any of the new features, update your values overlay to include the corresponding keys in `app.configmap` and `app.secrets`. For example, to enable SILOC integration:

```yaml
app:
  configmap:
    COLLECTIONS_SILOC_BASE_URL: "https://siloc.example.com"
  secrets:
    COLLECTIONS_SILOC_CLIENT_ID: "siloc-client-id"
    COLLECTIONS_SILOC_CLIENT_SECRET: "siloc-client-secret"
```

3. Preview the rendered diff with the helm-diff plugin (see [Preview changes before upgrading](#preview-changes-before-upgrading)).

4. Run the upgrade command during a maintenance window (see [Command to upgrade](#command-to-upgrade)).

5. Verify all pods are running and healthy after the upgrade:

```bash
kubectl get pods -n midaz-plugins
```

6. Check the application logs to confirm the new configuration is loaded correctly:

```bash
kubectl logs -n midaz-plugins -l app.kubernetes.io/name=plugin-br-payments --tail=100
```

7. If you enabled SILOC integration, verify the collections module can reach the SILOC service:

```bash
kubectl logs -n midaz-plugins -l app.kubernetes.io/name=plugin-br-payments --tail=100 | grep -i siloc
```

8. If you enabled CNAB file encryption, verify the encryption key ID is correctly configured:

```bash
kubectl logs -n midaz-plugins -l app.kubernetes.io/name=plugin-br-payments --tail=100 | grep -i cnab
```

> **Note:** The upgrade triggers a rolling restart of the plugin pods due to the image tag change from `1.6.0` to `1.7.0`. If you add new configuration keys, the ConfigMap checksum will change and trigger an additional restart. Plan for brief request handling interruptions during the rolling restart.

## Preview changes before upgrading

```bash
helm diff upgrade my-payments oci://ghcr.io/lerianstudio/plugin-br-payments-helm --namespace midaz-plugins --version 2.9.0
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade my-payments oci://ghcr.io/lerianstudio/plugin-br-payments-helm --namespace midaz-plugins --version 2.9.0
```
<!-- {% endraw %} -->
