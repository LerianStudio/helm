<!-- {% raw %} -->
# Helm Upgrade from v11.12.0 to v11.12.1

## Topics

- **[Fixes](#fixes)**
  - [1. Multi-tenant streaming configuration handling](#1-multi-tenant-streaming-configuration-handling)
  - [2. ConfigMap duplicate key prevention for extraEnvVars](#2-configmap-duplicate-key-prevention-for-extraenvvars)
  - [3. Boolean value serialization in extraEnvVars](#3-boolean-value-serialization-in-extraenvvars)
- **[Configuration Reference](#configuration-reference)**
  - [1. Ledger component schema additions](#1-ledger-component-schema-additions)
  - [2. Tracer component schema additions](#2-tracer-component-schema-additions)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Fixes

### 1. Multi-tenant streaming configuration handling

The chart now correctly handles streaming configuration in multi-tenant mode when each tenant provides its own Kafka broker, eliminating startup failures caused by missing `STREAMING_BROKERS` validation.

#### What changed

A new template helper `midaz.streamingEnv` has been introduced to handle a specific edge case: when streaming is enabled in multi-tenant mode with tenant-specific Kafka brokers (`STREAMING_ENABLED=true`, `MULTI_TENANT_ENABLED=true`, `STREAMING_TENANT_KAFKA=true`), the application expects no shared `STREAMING_BROKERS` value but still requires other streaming environment variables like `STREAMING_CLOUDEVENTS_SOURCE` and `STREAMING_TLS_ENABLED`.

The previous implementation used `lerian-common.streaming.env`, which renders nothing when `global.streaming.brokers` is not set. This caused the ledger and tracer components to fail startup validation in tenant mode because required streaming constants were missing.

**Before (v11.12.0):**

```yaml
# In ledger/configmap.yaml and tracer/configmap.yaml
{{- include "lerian-common.streaming.env" (dict
      "context" $
      "enabled" $streamingEnabled
      "configmap" $cm
      "clientId" (include "midaz-ledger.fullname" .)
      "cloudeventsSource" "ledger") | nindent 2 }}
```

**After (v11.12.1):**

```yaml
# In ledger/configmap.yaml and tracer/configmap.yaml
{{- include "midaz.streamingEnv" (dict
      "context" $
      "extraEnvVars" .Values.ledger.extraEnvVars
      "enabled" $streamingEnabled
      "configmap" $cm
      "clientId" (include "midaz-ledger.fullname" .)
      "cloudeventsSource" "ledger") | nindent 2 }}
```

The new helper detects tenant mode by checking all three flags (`STREAMING_ENABLED`, `MULTI_TENANT_ENABLED`, `STREAMING_TENANT_KAFKA`) and, when active without shared brokers, renders every streaming key except `STREAMING_BROKERS`. It also respects keys set in `extraEnvVars`, allowing them to pass through without duplication.

#### Why it matters

**Operational impact:**

In multi-tenant deployments where each tenant brings its own Kafka configuration, the ledger and tracer pods would previously fail to start because:

1. The application requires `STREAMING_CLOUDEVENTS_SOURCE` to be set when streaming is enabled
2. In SaaS deployment mode (`DEPLOYMENT_MODE=saas`), the application requires `STREAMING_TLS_ENABLED=true`
3. The `lerian-common.streaming.env` helper rendered nothing when `global.streaming.brokers` was absent, leaving these required variables unset

This fix ensures that tenant-mode deployments receive all necessary streaming configuration constants while correctly omitting the shared broker list.

**Configuration scenarios:**

| Scenario | global.streaming.brokers | Tenant mode active | Behavior (v11.12.1) |
|----------|-------------------------|-------------------|---------------------|
| Shared Kafka | Set | No | All streaming env vars rendered, including `STREAMING_BROKERS` |
| Tenant Kafka | Not set | Yes | All streaming env vars rendered except `STREAMING_BROKERS` |
| Tenant Kafka | Set | Yes | All streaming env vars rendered, including `STREAMING_BROKERS` (shared override) |
| Streaming disabled | Any | Any | No streaming env vars rendered |

#### Action required

**For most operators:** No action is required. This fix is transparent and improves reliability for multi-tenant configurations.

**For operators running multi-tenant mode with tenant-specific Kafka:**

If you previously worked around missing streaming variables by setting them manually in `ledger.extraEnvVars` or `tracer.extraEnvVars`, you can now remove those workarounds. The chart will render them automatically from the component's `configmap` section.

**Example workaround that can now be removed:**

```yaml
# No longer necessary in v11.12.1
ledger:
  extraEnvVars:
    STREAMING_CLOUDEVENTS_SOURCE: "ledger"
    STREAMING_TLS_ENABLED: "true"
```

> **Note:** If you have overridden streaming variables in `extraEnvVars`, they will take precedence over the chart defaults. The new helper respects `extraEnvVars` and will not duplicate keys you have explicitly set.

### 2. ConfigMap duplicate key prevention for extraEnvVars

The ledger and tracer ConfigMaps now prevent duplicate keys when values are set in both the component's `configmap` section and its `extraEnvVars` section.

#### What changed

Several configuration keys that were previously rendered unconditionally in the ledger and tracer ConfigMaps are now wrapped in conditional checks. If a key is present in `extraEnvVars`, the chart skips rendering it from the `configmap` section, ensuring each key appears only once in the final ConfigMap.

**Affected keys in ledger ConfigMap:**

- `STREAMING_TENANT_KAFKA`
- `TRANSACTION_CREATED_BY_ENABLED`
- `TRANSACTION_FEE_ITEMS_ENABLED`
- `AUTH_M2M_INVERSION_ENABLED`
- `AUTH_M2M_PRODUCT_FORWARD_ENABLED`

**Affected keys in tracer ConfigMap:**

- `STREAMING_TENANT_KAFKA`

**Before (v11.12.0):**

```yaml
# In ledger/configmap.yaml
STREAMING_TENANT_KAFKA: {{ .Values.ledger.configmap.STREAMING_TENANT_KAFKA | default "false" | quote }}
TRANSACTION_CREATED_BY_ENABLED: {{ .Values.ledger.configmap.TRANSACTION_CREATED_BY_ENABLED | default "false" | quote }}
# ... other keys ...
{{- with .Values.ledger.extraEnvVars }}
{{- toYaml . | nindent 2 }}
{{- end }}
```

If an operator set `STREAMING_TENANT_KAFKA: "true"` in `ledger.extraEnvVars`, the ConfigMap would contain the key twice: once from the `configmap` section (with the default value) and once from `extraEnvVars` (with the override). Kubernetes would accept the ConfigMap but use only the last occurrence, making the configuration confusing and error-prone.

**After (v11.12.1):**

```yaml
# In ledger/configmap.yaml
{{- if not (hasKey (.Values.ledger.extraEnvVars | default dict) "STREAMING_TENANT_KAFKA") }}
STREAMING_TENANT_KAFKA: {{ .Values.ledger.configmap.STREAMING_TENANT_KAFKA | default "false" | quote }}
{{- end }}
{{- if not (hasKey (.Values.ledger.extraEnvVars | default dict) "TRANSACTION_CREATED_BY_ENABLED") }}
TRANSACTION_CREATED_BY_ENABLED: {{ .Values.ledger.configmap.TRANSACTION_CREATED_BY_ENABLED | default "false" | quote }}
{{- end }}
# ... other keys with similar guards ...
{{- with .Values.ledger.extraEnvVars }}
{{- range $key, $value := . }}
{{- if kindIs "bool" $value }}{{ $value = toString $value }}{{ end }}
{{- toYaml (dict $key $value) | nindent 2 }}
{{- end }}
{{- end }}
```

The chart now checks whether each key exists in `extraEnvVars` before rendering it from the `configmap` section. Keys set in `extraEnvVars` are rendered only once, in the `extraEnvVars` block.

#### Why it matters

**Configuration clarity:**

Previously, setting a value in `extraEnvVars` did not prevent the chart from also rendering it from the `configmap` section. This created duplicate keys in the ConfigMap data, which:

- Made it unclear which value would take effect (Kubernetes uses the last occurrence)
- Complicated troubleshooting when an override appeared not to work
- Violated the principle of single source of truth for each configuration key

**Operational impact:**

This fix ensures that `extraEnvVars` overrides are respected cleanly. If you set a key in `extraEnvVars`, it will be the only occurrence of that key in the ConfigMap, making the configuration explicit and predictable.

#### Action required

**For most operators:** No action is required. The change is backward-compatible and improves configuration clarity.

**For operators using extraEnvVars to override these keys:**

Review your `values.yaml` to ensure you are not setting the same key in both places:

```yaml
# Recommended: set in extraEnvVars only
ledger:
  extraEnvVars:
    STREAMING_TENANT_KAFKA: "true"
    TRANSACTION_CREATED_BY_ENABLED: "true"
  # Do not also set in configmap section:
  # configmap:
  #   STREAMING_TENANT_KAFKA: "false"  # This will be ignored if extraEnvVars has the key
```

> **Important:** If you have set a key in both `ledger.configmap` and `ledger.extraEnvVars`, the `extraEnvVars` value will now be the only one rendered. In v11.12.0, both were rendered and Kubernetes used the last occurrence (from `extraEnvVars`). The effective behavior is unchanged, but the ConfigMap will now be cleaner.

### 3. Boolean value serialization in extraEnvVars

The ledger ConfigMap now correctly serializes boolean values in `extraEnvVars` to strings, preventing Kubernetes validation errors.

#### What changed

When an operator sets a boolean value (e.g., `true` or `false`) in `ledger.extraEnvVars`, the chart now explicitly converts it to a string before rendering it in the ConfigMap. This prevents Kubernetes from rejecting the ConfigMap due to type mismatch (ConfigMap data values must be strings).

**Before (v11.12.0):**

```yaml
# In ledger/configmap.yaml
{{- with .Values.ledger.extraEnvVars }}
{{- toYaml . | nindent 2 }}
{{- end }}
```

If an operator set:

```yaml
ledger:
  extraEnvVars:
    MY_FEATURE_ENABLED: true
```

The rendered ConfigMap would contain:

```yaml
data:
  MY_FEATURE_ENABLED: true  # Boolean, not a string
```

Kubernetes would reject this ConfigMap with an error like: "ConfigMap data values must be strings."

**After (v11.12.1):**

```yaml
# In ledger/configmap.yaml
{{- with .Values.ledger.extraEnvVars }}
{{- range $key, $value := . }}
{{- if kindIs "bool" $value }}{{ $value = toString $value }}{{ end }}
{{- toYaml (dict $key $value) | nindent 2 }}
{{- end }}
{{- end }}
```

The chart now iterates over each key-value pair in `extraEnvVars`, converts boolean values to strings, and renders them one at a time. The rendered ConfigMap will contain:

```yaml
data:
  MY_FEATURE_ENABLED: "true"  # String
```

> **Note:** The fix applies only to boolean values. Numbers are left as-is because `toString` would convert large numbers to scientific notation (e.g., `10485760` becomes `"1.048576e+07"`), which would break numeric configuration. Operators must quote numeric values in `extraEnvVars` if they want them rendered as strings.

#### Why it matters

**Validation errors:**

Kubernetes strictly requires all ConfigMap data values to be strings. If a boolean or unquoted number is rendered, the API server rejects the ConfigMap, causing the Helm upgrade to fail.

**YAML type inference:**

YAML parsers automatically infer types from unquoted values:

- `true`, `false`, `yes`, `no` → boolean
- `123`, `0x1A` → integer
- `1.5`, `1e3` → float
- `"true"`, `"123"` → string (explicitly quoted)

When an operator writes `MY_FEATURE_ENABLED: true` in `values.yaml`, Helm receives a boolean. The chart must convert it to a string before rendering it in a ConfigMap.

#### Action required

**For most operators:** No action is required. The chart now handles boolean values automatically.

**For operators setting boolean flags in extraEnvVars:**

You can now safely use unquoted boolean values in `ledger.extraEnvVars`:

```yaml
ledger:
  extraEnvVars:
    MY_FEATURE_ENABLED: true          # Will be rendered as "true"
    ANOTHER_FLAG: false                # Will be rendered as "false"
    NUMERIC_VALUE: 12345               # Will be rendered as-is (number)
    STRING_VALUE: "explicit string"    # Will be rendered as "explicit string"
```

> **Warning:** If you have been quoting boolean values to work around this issue (e.g., `MY_FEATURE_ENABLED: "true"`), you can remove the quotes. The chart will now handle both quoted and unquoted booleans correctly.

> **Important:** Numeric values are not automatically converted to strings. If you need a numeric value to be treated as a string (e.g., for a configuration that expects `"12345"` instead of `12345`), you must quote it explicitly in your `values.yaml`:

```yaml
ledger:
  extraEnvVars:
    PORT: "8080"  # Quoted to ensure it renders as a string
```

## Configuration Reference

### 1. Ledger component schema additions

The `values.schema.json` now accepts additional configuration keys in the ledger component's `configmap` and `extraEnvVars` sections.

#### New keys in ledger.configmap

The schema now declares the following keys as valid in `ledger.configmap`:

| Key | Description |
|-----|-------------|
| `STREAMING_TENANT_KAFKA` | Enables tenant-specific Kafka broker configuration in multi-tenant mode |
| `TRANSACTION_CREATED_BY_ENABLED` | Enables tracking of transaction creator metadata |
| `TRANSACTION_FEE_ITEMS_ENABLED` | Enables fee item support in transactions |

These keys were already supported by the ledger application but were not declared in the schema. Adding them to the schema allows Helm to validate their presence and prevents validation errors when operators set them.

**Where to set these keys:**

```yaml
ledger:
  configmap:
    STREAMING_TENANT_KAFKA: "true"
    TRANSACTION_CREATED_BY_ENABLED: "true"
    TRANSACTION_FEE_ITEMS_ENABLED: "false"
```

Or via `extraEnvVars`:

```yaml
ledger:
  extraEnvVars:
    STREAMING_TENANT_KAFKA: "true"
    TRANSACTION_CREATED_BY_ENABLED: "true"
    TRANSACTION_FEE_ITEMS_ENABLED: "false"
```

> **Note:** As of v11.12.1, the chart sets defaults for these keys in the ledger ConfigMap template. If you set a key in `extraEnvVars`, it will override the default and prevent duplication (see [ConfigMap duplicate key prevention](#2-configmap-duplicate-key-prevention-for-extraenvvars)).

#### New keys in ledger.extraEnvVars

The schema now accepts the following additional keys in `ledger.extraEnvVars`:

| Key | Description |
|-----|-------------|
| `STREAMING_TENANT_KAFKA` | Enables tenant-specific Kafka broker configuration in multi-tenant mode |
| `TRANSACTION_CREATED_BY_ENABLED` | Enables tracking of transaction creator metadata |
| `TRANSACTION_FEE_ITEMS_ENABLED` | Enables fee item support in transactions |

These keys can now be set directly in `ledger.extraEnvVars` without triggering schema validation errors.

**Example:**

```yaml
ledger:
  extraEnvVars:
    STREAMING_TENANT_KAFKA: "true"
    TRANSACTION_CREATED_BY_ENABLED: "true"
    TRANSACTION_FEE_ITEMS_ENABLED: "false"
    CUSTOM_APP_SETTING: "value"  # Other keys are still allowed
```

> **Important:** The schema change does not introduce new defaults or require new configuration. It only allows these keys to pass validation. The ledger application has always supported these environment variables; the schema now reflects that support.

### 2. Tracer component schema additions

The `values.schema.json` now accepts the `STREAMING_TENANT_KAFKA` key in the tracer component's `configmap` and `extraEnvVars` sections.

#### New key in tracer.configmap

The schema now declares the following key as valid in `tracer.configmap`:

| Key | Description |
|-----|-------------|
| `STREAMING_TENANT_KAFKA` | Enables tenant-specific Kafka broker configuration in multi-tenant mode |

**Where to set this key:**

```yaml
tracer:
  configmap:
    STREAMING_TENANT_KAFKA: "true"
```

Or via `extraEnvVars`:

```yaml
tracer:
  extraEnvVars:
    STREAMING_TENANT_KAFKA: "true"
```

> **Note:** As of v11.12.1, the chart sets a default for this key in the tracer ConfigMap template. If you set it in `extraEnvVars`, it will override the default and prevent duplication (see [ConfigMap duplicate key prevention](#2-configmap-duplicate-key-prevention-for-extraenvvars)).

#### New key in tracer.extraEnvVars

The schema now accepts the following additional key in `tracer.extraEnvVars`:

| Key | Description |
|-----|-------------|
| `STREAMING_TENANT_KAFKA` | Enables tenant-specific Kafka broker configuration in multi-tenant mode |

**Example:**

```yaml
tracer:
  extraEnvVars:
    STREAMING_TENANT_KAFKA: "true"
    CUSTOM_TRACER_SETTING: "value"  # Other keys are still allowed
```

> **Important:** The schema change does not introduce new defaults or require new configuration. It only allows this key to pass validation. The tracer application has always supported this environment variable; the schema now reflects that support.

## Preview changes before upgrading

```bash
helm diff upgrade midaz oci://registry-1.docker.io/lerianstudio/midaz-helm -n midaz --version 11.12.1
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade midaz oci://registry-1.docker.io/lerianstudio/midaz-helm -n midaz --version 11.12.1
```
<!-- {% endraw %} -->
