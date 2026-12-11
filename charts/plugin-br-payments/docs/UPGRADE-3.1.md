<!-- {% raw %} -->
# Helm Upgrade from v3.0.0 to v3.1.0

## Topics

- **[Overview](#overview)**
- **[New Features](#new-features)**
  - [1. Streaming Hub integration (lib-streaming)](#1-streaming-hub-integration-lib-streaming)
- **[Configuration Reference](#configuration-reference)**
  - [Streaming Hub variables](#streaming-hub-variables)
  - [Streaming Hub secrets](#streaming-hub-secrets)
- **[Migration Steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This guide covers the `plugin-br-payments` chart upgrade from `3.0.0` to `3.1.0`. This is a **minor release** that adds support for the Streaming Hub (lib-streaming) integration. The application version remains `1.8.0`; no application code changes are included in this chart release.

**Key changes:**

- **29 new environment variables** added to the ConfigMap template for Streaming Hub configuration
- **3 new secret keys** added to the Secret template for Streaming Hub authentication
- All Streaming Hub variables are **optional** and gated behind `STREAMING_ENABLED` (defaults to off)
- No breaking changes; existing deployments upgrade without modification

> **Note:** The Streaming Hub integration is read only by application versions from `1.9.0` onwards. Application `1.8.0` (the current `appVersion`) ignores all Streaming Hub variables. This chart release prepares the templates for the next application version.

## New Features

### 1. Streaming Hub integration (lib-streaming)

Application versions from `1.9.0` will support publishing domain events to a Kafka-compatible streaming platform via the `lib-streaming` library. This chart release adds the necessary environment variables to the ConfigMap and Secret templates.

**How it works:**

- The Streaming Hub integration is **disabled by default** (`STREAMING_ENABLED` is unset or `"false"`)
- When disabled, the application does not read any other Streaming Hub variables
- When enabled, the application publishes CloudEvents-formatted domain events to Kafka topics
- Authentication supports SASL (PLAIN, SCRAM-SHA-256, SCRAM-SHA-512) with optional TLS
- Topics can be auto-provisioned or pre-created
- The producer includes a circuit breaker to fail fast when the broker is unreachable

**Configuration domains:**

| Domain | Variables | Description |
|--------|-----------|-------------|
| **Connection** | `STREAMING_BROKERS`, `STREAMING_CLIENT_ID` | Kafka broker addresses and client identifier |
| **Authentication** | `STREAMING_SASL_MECHANISM`, `STREAMING_SASL_USERNAME`, `STREAMING_SASL_PASSWORD`, `STREAMING_TLS_ENABLED`, `STREAMING_TLS_CA_CERT`, `STREAMING_SASL_ALLOW_PLAINTEXT` | SASL and TLS configuration |
| **Topics** | `STREAMING_TOPIC_AUTO_PROVISION`, `STREAMING_TOPIC_PARTITIONS`, `STREAMING_TOPIC_REPLICATION_FACTOR` | Topic creation and topology |
| **Producer** | `STREAMING_RECORD_DELIVERY_TIMEOUT_S`, `STREAMING_CLOSE_TIMEOUT_S`, `STREAMING_BATCH_LINGER_MS`, `STREAMING_BATCH_MAX_BYTES`, `STREAMING_MAX_BUFFERED_RECORDS`, `STREAMING_RECORD_RETRIES`, `STREAMING_COMPRESSION`, `STREAMING_REQUIRED_ACKS` | Producer tuning and reliability |
| **Circuit Breaker** | `STREAMING_CB_FAILURE_RATIO`, `STREAMING_CB_MIN_REQUESTS`, `STREAMING_CB_TIMEOUT_S` | Circuit breaker thresholds |
| **CloudEvents** | `STREAMING_CLOUDEVENTS_SOURCE`, `STREAMING_DATASCHEMA_BASE_URL` | CloudEvents metadata |
| **Event Policies** | `STREAMING_EVENT_POLICIES` | Event routing and filtering rules |
| **Health Check** | `STREAMING_HEALTH_CHECK_TIMEOUT` | Health probe timeout for streaming connectivity |

**Template changes:**

The ConfigMap template (`templates/configmap.yaml`) now includes 26 new optional keys under a `STREAMING HUB (lib-streaming)` comment block. Each key is gated by `{{- if hasKey $cm "KEY" }}`, so the ConfigMap data is unchanged unless the operator explicitly sets the value.

**Before (v3.0.0):**

```yaml
data:
  {{- if hasKey $cm "OUTBOX_PROCESSING_TIMEOUT_SEC" }}
  OUTBOX_PROCESSING_TIMEOUT_SEC: {{ index $cm "OUTBOX_PROCESSING_TIMEOUT_SEC" | quote }}
  {{- end }}
  # ====================================================================
  # AUTHENTICATION (plugin-access-manager)
  # ====================================================================
```

**After (v3.1.0):**

```yaml
data:
  {{- if hasKey $cm "OUTBOX_PROCESSING_TIMEOUT_SEC" }}
  OUTBOX_PROCESSING_TIMEOUT_SEC: {{ index $cm "OUTBOX_PROCESSING_TIMEOUT_SEC" | quote }}
  {{- end }}
  {{- /* STREAMING HUB (lib-streaming). A template comment, not a "#" header, so the
       default render is unchanged (no checksum/config roll).
       Read only by app versions from 1.9.0. STREAMING_ENABLED is off by default, and
       while off the app reads none of the other keys. STREAMING_ENABLED,
       STREAMING_HEALTH_CHECK_TIMEOUT and STREAMING_DATASCHEMA_BASE_URL are the app's own;
       the rest are read by lib-streaming's LoadConfig. STREAMING_SASL_USERNAME,
       STREAMING_SASL_PASSWORD and STREAMING_TLS_CA_CERT live in the Secret. */}}
  {{- if hasKey $cm "STREAMING_ENABLED" }}
  STREAMING_ENABLED: {{ index $cm "STREAMING_ENABLED" | quote }}
  {{- end }}
  {{- if hasKey $cm "STREAMING_HEALTH_CHECK_TIMEOUT" }}
  STREAMING_HEALTH_CHECK_TIMEOUT: {{ index $cm "STREAMING_HEALTH_CHECK_TIMEOUT" | quote }}
  {{- end }}
  {{- if hasKey $cm "STREAMING_DATASCHEMA_BASE_URL" }}
  STREAMING_DATASCHEMA_BASE_URL: {{ index $cm "STREAMING_DATASCHEMA_BASE_URL" | quote }}
  {{- end }}
  {{- if hasKey $cm "STREAMING_BROKERS" }}
  STREAMING_BROKERS: {{ index $cm "STREAMING_BROKERS" | quote }}
  {{- end }}
  # ... (22 more STREAMING_* keys)
  # ====================================================================
  # AUTHENTICATION (plugin-access-manager)
  # ====================================================================
```

The Secret template (`templates/secrets.yaml`) now includes 3 new keys in the `stringData` range loop:

**Before (v3.0.0):**

```yaml
stringData:
  {{- range $key := list "POSTGRES_PASSWORD" "POSTGRES_REPLICA_PASSWORD" "PROVIDER_CLIENT_ID" "PROVIDER_CLIENT_SECRET" "BTG_WEBHOOK_HMAC_SECRET" "INTERNAL_API_KEY" "INTERNAL_API_KEY_PREVIOUS" "CREDENTIAL_ENCRYPTION_KEY" "CREDENTIAL_ENCRYPTION_KEY_PREVIOUS" "LICENSE_KEY" "PLUGIN_AUTH_CLIENT_ID" "PLUGIN_AUTH_CLIENT_SECRET" "MULTI_TENANT_SERVICE_API_KEY" "CONSULT_AUDIT_HMAC_KEY" "IDP_M2M_CLIENT_ID" "IDP_M2M_CLIENT_SECRET" "SANDBOX_FAKEBTG_ADMIN_KEY" "COLLECTIONS_POSTGRES_PASSWORD" "COLLECTIONS_PCR_CLIENT_ID" "COLLECTIONS_PCR_CLIENT_SECRET" "COLLECTIONS_CURSOR_HMAC_KEY" "COLLECTIONS_SILOC_CLIENT_ID" "COLLECTIONS_SILOC_CLIENT_SECRET" "CNAB_FILE_ENCRYPTION_KEYS" "PAYMENT_PII_ENCRYPTION_KEY" "PAYMENT_PII_ENCRYPTION_KEY_PREVIOUS" "REDIS_PASSWORD" }}
  {{- with (index $sec $key) }}
  {{ $key }}: {{ . | toString | quote }}
  {{- end }}
  {{- end }}
```

**After (v3.1.0):**

```yaml
stringData:
  {{- range $key := list "POSTGRES_PASSWORD" "POSTGRES_REPLICA_PASSWORD" "PROVIDER_CLIENT_ID" "PROVIDER_CLIENT_SECRET" "BTG_WEBHOOK_HMAC_SECRET" "INTERNAL_API_KEY" "INTERNAL_API_KEY_PREVIOUS" "CREDENTIAL_ENCRYPTION_KEY" "CREDENTIAL_ENCRYPTION_KEY_PREVIOUS" "LICENSE_KEY" "PLUGIN_AUTH_CLIENT_ID" "PLUGIN_AUTH_CLIENT_SECRET" "MULTI_TENANT_SERVICE_API_KEY" "CONSULT_AUDIT_HMAC_KEY" "IDP_M2M_CLIENT_ID" "IDP_M2M_CLIENT_SECRET" "SANDBOX_FAKEBTG_ADMIN_KEY" "COLLECTIONS_POSTGRES_PASSWORD" "COLLECTIONS_PCR_CLIENT_ID" "COLLECTIONS_PCR_CLIENT_SECRET" "COLLECTIONS_CURSOR_HMAC_KEY" "COLLECTIONS_SILOC_CLIENT_ID" "COLLECTIONS_SILOC_CLIENT_SECRET" "CNAB_FILE_ENCRYPTION_KEYS" "PAYMENT_PII_ENCRYPTION_KEY" "PAYMENT_PII_ENCRYPTION_KEY_PREVIOUS" "REDIS_PASSWORD" "STREAMING_SASL_USERNAME" "STREAMING_SASL_PASSWORD" "STREAMING_TLS_CA_CERT" }}
  {{- with (index $sec $key) }}
  {{ $key }}: {{ . | toString | quote }}
  {{- end }}
  {{- end }}
```

**Operational impact:**

- **No pod restarts** on upgrade unless you add Streaming Hub values to your overlay
- The ConfigMap checksum annotation is unchanged (all new keys are gated by `hasKey`)
- The Secret checksum annotation is unchanged (new keys are only rendered if set in `app.secrets`)
- Application `1.8.0` ignores all Streaming Hub variables; no behavior change

> **Important:** The Streaming Hub integration is forward-compatible. You can upgrade to chart `3.1.0` now and enable streaming later when you upgrade the application to `1.9.0` or newer.

## Configuration Reference

### Streaming Hub variables

All Streaming Hub variables are optional and live in `app.configmap`. If not set, the ConfigMap does not include them and the application uses its internal defaults (or disables streaming if `STREAMING_ENABLED` is unset).

```yaml
app:
  configmap:
    # ====================================================================
    # STREAMING HUB (lib-streaming)
    # ====================================================================
    # Enable streaming integration (default: false or unset)
    STREAMING_ENABLED: ""

    # Health check timeout for streaming connectivity
    STREAMING_HEALTH_CHECK_TIMEOUT: ""

    # Base URL for CloudEvents dataschema attribute
    STREAMING_DATASCHEMA_BASE_URL: ""

    # Kafka broker addresses (comma-separated, e.g. "broker1:9092,broker2:9092")
    STREAMING_BROKERS: ""

    # CloudEvents source attribute (identifies this application instance)
    STREAMING_CLOUDEVENTS_SOURCE: ""

    # Kafka client ID
    STREAMING_CLIENT_ID: ""

    # Auto-provision topics if they don't exist (default: false)
    STREAMING_TOPIC_AUTO_PROVISION: ""

    # Number of partitions for auto-provisioned topics
    STREAMING_TOPIC_PARTITIONS: ""

    # Replication factor for auto-provisioned topics
    STREAMING_TOPIC_REPLICATION_FACTOR: ""

    # Enable TLS for broker connections (default: false)
    STREAMING_TLS_ENABLED: ""

    # SASL mechanism (PLAIN, SCRAM-SHA-256, SCRAM-SHA-512, or empty to disable)
    STREAMING_SASL_MECHANISM: ""

    # Allow SASL over plaintext (default: false; set true only for dev/test)
    STREAMING_SASL_ALLOW_PLAINTEXT: ""

    # Record delivery timeout in seconds
    STREAMING_RECORD_DELIVERY_TIMEOUT_S: ""

    # Producer close timeout in seconds
    STREAMING_CLOSE_TIMEOUT_S: ""

    # Batch linger time in milliseconds (delay before sending partial batch)
    STREAMING_BATCH_LINGER_MS: ""

    # Maximum batch size in bytes
    STREAMING_BATCH_MAX_BYTES: ""

    # Maximum number of buffered records before blocking
    STREAMING_MAX_BUFFERED_RECORDS: ""

    # Number of retries for failed record sends
    STREAMING_RECORD_RETRIES: ""

    # Compression codec (none, gzip, snappy, lz4, zstd)
    STREAMING_COMPRESSION: ""

    # Required acks (-1 for all in-sync replicas, 0 for none, 1 for leader only)
    STREAMING_REQUIRED_ACKS: ""

    # Circuit breaker failure ratio threshold (0.0 to 1.0)
    STREAMING_CB_FAILURE_RATIO: ""

    # Circuit breaker minimum requests before opening
    STREAMING_CB_MIN_REQUESTS: ""

    # Circuit breaker timeout in seconds (time in open state before half-open)
    STREAMING_CB_TIMEOUT_S: ""

    # Event routing and filtering policies (JSON or YAML)
    STREAMING_EVENT_POLICIES: ""
```

**Key variables:**

| Variable | Default | Description |
|----------|---------|-------------|
| `STREAMING_ENABLED` | `false` or unset | Master switch for streaming integration; when off, all other variables are ignored |
| `STREAMING_BROKERS` | Required if enabled | Comma-separated list of Kafka broker addresses (e.g. `"broker1:9092,broker2:9092"`) |
| `STREAMING_CLOUDEVENTS_SOURCE` | Required if enabled | CloudEvents `source` attribute; identifies this application instance (e.g. `"plugin-br-payments.production"`) |
| `STREAMING_CLIENT_ID` | Auto-generated if unset | Kafka client ID; used for broker-side logging and quotas |
| `STREAMING_DATASCHEMA_BASE_URL` | Optional | Base URL for CloudEvents `dataschema` attribute; appended with event type (e.g. `"https://schemas.example.com/events"`) |
| `STREAMING_HEALTH_CHECK_TIMEOUT` | `"5s"` | Timeout for streaming health probe; affects readiness check |
| `STREAMING_TOPIC_AUTO_PROVISION` | `false` | Auto-create topics if they don't exist; requires broker-side `auto.create.topics.enable=true` |
| `STREAMING_TOPIC_PARTITIONS` | `1` | Number of partitions for auto-provisioned topics |
| `STREAMING_TOPIC_REPLICATION_FACTOR` | `1` | Replication factor for auto-provisioned topics |
| `STREAMING_TLS_ENABLED` | `false` | Enable TLS for broker connections; requires `STREAMING_TLS_CA_CERT` in secrets |
| `STREAMING_SASL_MECHANISM` | Unset (no SASL) | SASL mechanism: `PLAIN`, `SCRAM-SHA-256`, or `SCRAM-SHA-512` |
| `STREAMING_SASL_ALLOW_PLAINTEXT` | `false` | Allow SASL over plaintext (no TLS); **insecure**, use only for dev/test |
| `STREAMING_RECORD_DELIVERY_TIMEOUT_S` | `30` | Maximum time to deliver a record (includes retries and backoff) |
| `STREAMING_CLOSE_TIMEOUT_S` | `10` | Timeout for producer shutdown (flush pending records) |
| `STREAMING_BATCH_LINGER_MS` | `10` | Delay before sending a partial batch; trades latency for throughput |
| `STREAMING_BATCH_MAX_BYTES` | `1048576` (1 MB) | Maximum batch size in bytes |
| `STREAMING_MAX_BUFFERED_RECORDS` | `10000` | Maximum number of buffered records before blocking producer |
| `STREAMING_RECORD_RETRIES` | `3` | Number of retries for failed record sends |
| `STREAMING_COMPRESSION` | `none` | Compression codec: `none`, `gzip`, `snappy`, `lz4`, or `zstd` |
| `STREAMING_REQUIRED_ACKS` | `-1` (all ISR) | Required acks: `-1` (all in-sync replicas), `0` (none), `1` (leader only) |
| `STREAMING_CB_FAILURE_RATIO` | `0.5` | Circuit breaker opens when failure ratio exceeds this threshold |
| `STREAMING_CB_MIN_REQUESTS` | `10` | Minimum requests before circuit breaker evaluates failure ratio |
| `STREAMING_CB_TIMEOUT_S` | `60` | Time in open state before transitioning to half-open |
| `STREAMING_EVENT_POLICIES` | `{}` | Event routing and filtering rules (JSON or YAML); see lib-streaming docs |

### Streaming Hub secrets

Three new secret keys are available for Streaming Hub authentication. All are optional and live in `app.secrets`.

```yaml
app:
  secrets:
    # SASL username (required if STREAMING_SASL_MECHANISM is set)
    STREAMING_SASL_USERNAME: ""

    # SASL password (required if STREAMING_SASL_MECHANISM is set)
    STREAMING_SASL_PASSWORD: ""

    # TLS CA certificate in PEM format (required if STREAMING_TLS_ENABLED is true)
    STREAMING_TLS_CA_CERT: ""
```

**Key secrets:**

| Secret | Required When | Description |
|--------|---------------|-------------|
| `STREAMING_SASL_USERNAME` | `STREAMING_SASL_MECHANISM` is set | SASL username for broker authentication |
| `STREAMING_SASL_PASSWORD` | `STREAMING_SASL_MECHANISM` is set | SASL password for broker authentication |
| `STREAMING_TLS_CA_CERT` | `STREAMING_TLS_ENABLED` is `true` | CA certificate in PEM format for TLS broker connections |

> **Note:** If you use `app.useExistingSecret`, ensure the referenced Secret includes these keys when streaming is enabled.

## Migration Steps

This upgrade requires no action from operators. The new Streaming Hub variables are optional and disabled by default.

**Steps:**

1. **Review your values overlay.** Confirm you are not accidentally setting any `STREAMING_*` keys (they would have been ignored in v3.0.0 but are now functional).

2. **Upgrade the chart:**

```bash
helm upgrade my-payments oci://ghcr.io/lerianstudio/plugin-br-payments-helm --version 3.1.0 -n midaz-plugins -f your-values.yaml
```

3. **Verify the upgrade completed successfully:**

```bash
kubectl get pods -n midaz-plugins -l app.kubernetes.io/name=plugin-br-payments
```

4. **Check the ConfigMap and Secret** to confirm no Streaming Hub keys were added (unless you explicitly set them):

```bash
kubectl get configmap -n midaz-plugins <release>-plugin-br-payments -o yaml | grep STREAMING
kubectl get secret -n midaz-plugins <release>-plugin-br-payments -o yaml | grep STREAMING
```

Both commands should return no results if you did not set any Streaming Hub values.

> **Note:** When you upgrade the application to version `1.9.0` or newer, you can enable streaming by setting `STREAMING_ENABLED: "true"` and the required connection variables in your values overlay. No chart upgrade is needed at that time.

## Preview changes before upgrading

```bash
helm diff upgrade my-payments oci://ghcr.io/lerianstudio/plugin-br-payments-helm --namespace midaz-plugins --version 3.1.0 -f your-values.yaml
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade my-payments oci://ghcr.io/lerianstudio/plugin-br-payments-helm --namespace midaz-plugins --version 3.1.0 -f your-values.yaml
```
<!-- {% endraw %} -->
