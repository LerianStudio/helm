<!-- {% raw %} -->
# Helm Upgrade from v1.7.0 to v1.7.1

## Topics

- **[Fixes](#fixes)**
  - [Removed deprecated CORS environment variables](#removed-deprecated-cors-environment-variables)
  - [Removed deprecated security toggle](#removed-deprecated-security-toggle)
  - [Stricter boolean validation](#stricter-boolean-validation)
  - [Improved environment name normalization](#improved-environment-name-normalization)
  - [Enhanced PostgreSQL SSL validation](#enhanced-postgresql-ssl-validation)
  - [Enhanced STA object storage validation](#enhanced-sta-object-storage-validation)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Fixes

### Removed deprecated CORS environment variables

The chart no longer emits the legacy `ACCESS_CONTROL_*` environment variables. The application now reads CORS configuration exclusively from `CORS_*` variables and passes them directly to the middleware.

**Before (v1.7.0):**

The ConfigMap template emitted both `CORS_*` and `ACCESS_CONTROL_*` variables:

```yaml
CORS_ALLOWED_ORIGINS: "https://example.com"
ACCESS_CONTROL_ALLOW_ORIGIN: "https://example.com"
CORS_ALLOWED_METHODS: "GET,POST,PUT,PATCH,DELETE,OPTIONS"
ACCESS_CONTROL_ALLOW_METHODS: "GET,POST,PUT,PATCH,DELETE,OPTIONS"
CORS_ALLOWED_HEADERS: "Origin,Content-Type,Accept,Authorization,X-Request-ID"
ACCESS_CONTROL_ALLOW_HEADERS: "Origin,Content-Type,Accept,Authorization,X-Request-ID"
CORS_EXPOSE_HEADERS: ""
ACCESS_CONTROL_EXPOSE_HEADERS: ""
CORS_ALLOW_CREDENTIALS: "false"
ACCESS_CONTROL_ALLOW_CREDENTIALS: "false"
```

**After (v1.7.1):**

Only `CORS_*` variables are emitted:

```yaml
CORS_ALLOWED_ORIGINS: "https://example.com"
CORS_ALLOWED_METHODS: "GET,POST,PUT,PATCH,DELETE,OPTIONS"
CORS_ALLOWED_HEADERS: "Origin,Content-Type,Accept,Authorization,X-Request-ID"
CORS_EXPOSE_HEADERS: ""
CORS_ALLOW_CREDENTIALS: "false"
```

| Setting | v1.7.0 | v1.7.1 |
|---------|--------|--------|
| `ACCESS_CONTROL_ALLOW_ORIGIN` | Emitted | Removed |
| `ACCESS_CONTROL_ALLOW_METHODS` | Emitted | Removed |
| `ACCESS_CONTROL_ALLOW_HEADERS` | Emitted | Removed |
| `ACCESS_CONTROL_EXPOSE_HEADERS` | Emitted | Removed |
| `ACCESS_CONTROL_ALLOW_CREDENTIALS` | Emitted | Removed |
| `CORS_ALLOWED_ORIGINS` | Emitted | Emitted |
| `CORS_ALLOWED_METHODS` | Emitted | Emitted |
| `CORS_ALLOWED_HEADERS` | Emitted | Emitted |
| `CORS_EXPOSE_HEADERS` | Emitted | Emitted |
| `CORS_ALLOW_CREDENTIALS` | Emitted | Emitted |

**Operational impact:**

No action required. The application now binds `CORS_*` variables directly and passes them to the middleware as an explicit policy. If you were setting CORS configuration via `brSisbajud.cors` or `brSisbajud.configmap.CORS_*`, the behavior remains unchanged.

> **Note:** The `br-sisbajud.corsExtraEnv` template helper has been removed. If you were using `brSisbajud.extraEnvVars` to override CORS settings with legacy `ACCESS_CONTROL_*` variables, you must migrate to `CORS_*` variables.

#### Migration for extraEnvVars CORS overrides

If your `values.yaml` contains:

```yaml
brSisbajud:
  extraEnvVars:
    - name: ACCESS_CONTROL_ALLOW_ORIGIN
      value: "https://custom.example.com"
```

Change it to:

```yaml
brSisbajud:
  extraEnvVars:
    - name: CORS_ALLOWED_ORIGINS
      value: "https://custom.example.com"
```

### Removed deprecated security toggle

The `ALLOW_WEBHOOK_PRIVATE_NETWORK` environment variable and its corresponding `brSisbajud.security.allowWebhookPrivateNetwork` configuration field have been removed.

**Before (v1.7.0):**

```yaml
brSisbajud:
  security:
    allowInsecureTls: "true"
    allowCorsWildcard: "true"
    allowInsecureOtel: "true"
    allowWebhookPrivateNetwork: "true"
```

The ConfigMap emitted:

```yaml
ALLOW_INSECURE_TLS: "true"
ALLOW_CORS_WILDCARD: "true"
ALLOW_INSECURE_OTEL: "true"
ALLOW_WEBHOOK_PRIVATE_NETWORK: "true"
```

**After (v1.7.1):**

```yaml
brSisbajud:
  security:
    allowInsecureTls: "true"
    allowCorsWildcard: "true"
    allowInsecureOtel: "true"
```

The ConfigMap emits:

```yaml
ALLOW_INSECURE_TLS: "true"
ALLOW_CORS_WILDCARD: "true"
ALLOW_INSECURE_OTEL: "true"
```

| Setting | v1.7.0 | v1.7.1 |
|---------|--------|--------|
| `brSisbajud.security.allowWebhookPrivateNetwork` | Supported | Removed |
| `ALLOW_WEBHOOK_PRIVATE_NETWORK` | Emitted | Removed |

**Operational impact:**

No action required. The application no longer uses this toggle. If you had `brSisbajud.security.allowWebhookPrivateNetwork` set in your `values.yaml`, remove it to avoid confusion.

> **Note:** The values.yaml comment has been updated to reflect the removal:
> 
> **v1.7.0:** `allowInsecureTls (defaults to "true" only when a bundled subchart is enabled), allowCorsWildcard, allowInsecureOtel, allowWebhookPrivateNetwork.`
> 
> **v1.7.1:** `allowInsecureTls (defaults to "true" only when a bundled subchart is enabled), allowCorsWildcard, allowInsecureOtel.`

### Stricter boolean validation

The chart now enforces exact lowercase `"true"` or `"false"` spelling for boolean environment variables. The application refuses to boot if it receives values like `"1"`, `"t"`, `"T"`, `"TRUE"`, or `"True"`.

**Affected variables:**

| Variable | Source | Description |
|----------|--------|-------------|
| `MULTI_TENANT_ENABLED` | `global.multiTenant.enabled` | Enable multi-tenancy |
| `MULTI_TENANT_REDIS_TLS` | `global.multiTenant.redisTls` | Enable TLS for multi-tenant Redis |
| `STREAMING_ENABLED` | `global.streaming.enabled` | Enable streaming/messaging |
| `OUTBOX_ENABLED` | `brSisbajud.outbox.enabled` | Enable outbox pattern |
| `STA_CONSUMER_ENABLED` | `brSisbajud.sta.consumerEnabled` | Enable STA consumer |
| `STA_TRANSFERS_ENABLED` | `brSisbajud.sta.transfersEnabled` | Enable STA transfers client |
| `STA_STREAM_SASL_ALLOW_PLAINTEXT` | `brSisbajud.sta.stream.saslAllowPlaintext` | Allow plaintext SASL for STA stream |
| `IDP_DECLARATION_ENABLED` | `brSisbajud.identity.declarationEnabled` | Enable identity provider declaration |
| `ENABLE_TELEMETRY` | `global.observability.enabled` | Enable OpenTelemetry |
| `STREAMING_TLS_ENABLED` | `global.streaming.tlsEnabled` | Enable TLS for streaming |
| `STREAMING_SASL_ALLOW_PLAINTEXT` | `brSisbajud.extraEnvVars` | Allow plaintext SASL for streaming |

**Before (v1.7.0):**

The `br-sisbajud.isTrue` helper accepted multiple spellings:

```yaml
{{- define "br-sisbajud.isTrue" -}}
{{- ternary "true" "false" (has (toString .) (list "true" "1" "t" "T" "TRUE" "True")) -}}
{{- end -}}
```

**After (v1.7.1):**

The helper now accepts only exact lowercase `"true"`:

```yaml
{{- define "br-sisbajud.isTrue" -}}
{{- ternary "true" "false" (eq (toString .) "true") -}}
{{- end -}}
```

**Operational impact:**

The chart now validates boolean values at render time and refuses to deploy if any of the listed variables contain non-standard spellings. If you were setting boolean values via `brSisbajud.extraEnvVars` or `brSisbajud.configmap`, ensure they use exactly `"true"` or `"false"` in lowercase.

> **Important:** Blank values are allowed and take the application default (e.g., `MULTI_TENANT_ENABLED=""` defaults to single-tenant mode). Only non-blank values that are not exactly `"true"` or `"false"` will cause a validation error.

#### Example validation error

If your `values.yaml` contains:

```yaml
brSisbajud:
  configmap:
    MULTI_TENANT_ENABLED: "TRUE"
```

The chart will refuse to render with:

```
ERROR: br-sisbajud: MULTI_TENANT_ENABLED must be exactly "true" or "false" in lowercase (got "TRUE"; the app refuses to boot).
  set: global.multiTenant.enabled
```

**Fix:**

```yaml
brSisbajud:
  configmap:
    MULTI_TENANT_ENABLED: "true"
```

Or use the grouped configuration:

```yaml
global:
  multiTenant:
    enabled: true
```

### Improved environment name normalization

The chart now trims whitespace and normalizes environment names to lowercase before checking whether the deployment is production-like or development-class.

**Before (v1.7.0):**

```yaml
{{- define "br-sisbajud.productionLike" -}}
{{- $env := include "br-sisbajud.envName" . -}}
{{- ternary "false" "true" (has $env (list "local" "development" "staging" "e2e" "test")) -}}
{{- end -}}
```

**After (v1.7.1):**

```yaml
{{- define "br-sisbajud.productionLike" -}}
{{- $env := include "br-sisbajud.envName" . -}}
{{- ternary "false" "true" (has (lower (trim $env)) (list "local" "development" "staging" "e2e" "test")) -}}
{{- end -}}
```

| Setting | v1.7.0 | v1.7.1 |
|---------|--------|--------|
| Environment name normalization | Case-sensitive, no trim | Trimmed and lowercased |
| `ENVIRONMENT_NAME=" Production "` | Treated as production-like | Treated as production-like |
| `ENVIRONMENT_NAME="DEVELOPMENT"` | Treated as production-like | Treated as development-class |

**Operational impact:**

No action required. This change makes environment name matching more robust. If you were setting `ENVIRONMENT_NAME` with mixed case or leading/trailing whitespace, the chart will now correctly classify it.

> **Note:** The application's `validateProductionConfig` function also trims and lowercases `ENVIRONMENT_NAME` before checking, so this change aligns the chart's behavior with the application's runtime validation.

### Enhanced PostgreSQL SSL validation

The chart now validates PostgreSQL SSL mode at render time for production-like environments and refuses to deploy if `POSTGRES_SSLMODE` is blank or `"disable"` outside of development-class environments.

**New validation logic:**

```yaml
{{- if $prodLike -}}
{{- if and (ne $ev.POSTGRES_SSLMODE "__valueFrom__") (or (eq $ev.POSTGRES_SSLMODE "") (eq $ev.POSTGRES_SSLMODE "disable")) -}}
{{- fail (printf "\n\nERROR: br-sisbajud: POSTGRES_SSLMODE=disable (or blank, which the app defaults to disable) is refused outside local, development, staging, e2e and test (ENVIRONMENT_NAME=%q; the app refuses to boot). The bundled postgresql serves no TLS, so it counts as disable.\n  set: global.datastores.postgres.ssl=require (or verify-full) on external Postgres, or a development-class global.env.name\n" $envName) -}}
{{- end -}}
{{- if eq (lower $ev.POSTGRES_REPLICA_SSLMODE) "disable" -}}
{{- fail (printf "\n\nERROR: br-sisbajud: POSTGRES_REPLICA_SSLMODE=disable is refused outside local, development, staging, e2e and test (ENVIRONMENT_NAME=%q; the app refuses to boot).\n  set: global.datastores.postgres.ssl=require (or verify-full), or a development-class global.env.name\n" $envName) -}}
{{- end -}}
{{- end -}}
```

**Operational impact:**

If you are deploying to a production-like environment (any `ENVIRONMENT_NAME` other than `local`, `development`, `staging`, `e2e`, or `test`), you must now explicitly set a secure SSL mode for PostgreSQL.

> **Warning:** The bundled PostgreSQL subchart serves no TLS, so enabling it in production will cause a validation error. Use external PostgreSQL with TLS for production deployments.

#### Example validation error

If your production `values.yaml` contains:

```yaml
brSisbajud:
  configmap:
    ENVIRONMENT_NAME: "production"
    POSTGRES_SSLMODE: "disable"
```

The chart will refuse to render with:

```
ERROR: br-sisbajud: POSTGRES_SSLMODE=disable (or blank, which the app defaults to disable) is refused outside local, development, staging, e2e and test (ENVIRONMENT_NAME="production"; the app refuses to boot). The bundled postgresql serves no TLS, so it counts as disable.
  set: global.datastores.postgres.ssl=require (or verify-full) on external Postgres, or a development-class global.env.name
```

**Fix:**

```yaml
brSisbajud:
  configmap:
    ENVIRONMENT_NAME: "production"
    POSTGRES_SSLMODE: "require"
```

Or use the grouped configuration:

```yaml
global:
  env:
    name: "production"
  datastores:
    postgres:
      ssl: "require"
```

### Enhanced STA object storage validation

The chart now validates that `STA_OBJECT_STORAGE_ENDPOINT` is set when either `STA_CONSUMER_ENABLED=true` or `STA_TRANSFERS_ENABLED=true`.

**New validation logic:**

```yaml
{{- if or (eq (include "br-sisbajud.isTrue" $ev.STA_CONSUMER_ENABLED) "true") (eq (include "br-sisbajud.isTrue" $ev.STA_TRANSFERS_ENABLED) "true") -}}
{{- include $req (dict "context" $ "key" "STA_OBJECT_STORAGE_ENDPOINT" "value" (index $data "STA_OBJECT_STORAGE_ENDPOINT") "why" "when STA_CONSUMER_ENABLED=true or STA_TRANSFERS_ENABLED=true (br-sta's S3 endpoint; it defaults to SEAWEEDFS_S3_ENDPOINT, which is empty without SeaweedFS or global.objectStorage.sisbajud.endpoint)" "set" "global.objectStorage.sta.endpoint (or brSisbajud.objectStorage.sta.endpoint, or enable the bundled seaweedfs)") -}}
{{- end -}}
```

**Operational impact:**

If you enable the STA consumer or transfers client, you must now provide the S3 endpoint for br-sta's object storage. The endpoint has no default and is not derived unless the bundled SeaweedFS subchart is enabled.

> **Important:** This validation prevents the application from booting with incomplete STA configuration. Previously, the pod would start but fail at runtime when attempting to access object storage.

#### Example validation error

If your `values.yaml` contains:

```yaml
brSisbajud:
  sta:
    consumerEnabled: true
```

Without setting the object storage endpoint, the chart will refuse to render with:

```
ERROR: br-sisbajud: STA_OBJECT_STORAGE_ENDPOINT is required when STA_CONSUMER_ENABLED=true or STA_TRANSFERS_ENABLED=true (br-sta's S3 endpoint; it defaults to SEAWEEDFS_S3_ENDPOINT, which is empty without SeaweedFS or global.objectStorage.sisbajud.endpoint)
  set: global.objectStorage.sta.endpoint (or brSisbajud.objectStorage.sta.endpoint, or enable the bundled seaweedfs)
```

**Fix:**

```yaml
brSisbajud:
  sta:
    consumerEnabled: true
  objectStorage:
    sta:
      endpoint: "https://s3.example.com"
```

Or use the global configuration:

```yaml
global:
  objectStorage:
    sta:
      endpoint: "https://s3.example.com"

brSisbajud:
  sta:
    consumerEnabled: true
```

## Preview changes before upgrading

```bash
helm diff upgrade br-sisbajud oci://ghcr.io/lerianstudio/br-sisbajud-helm -n br-sisbajud --version 1.7.1
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade br-sisbajud oci://ghcr.io/lerianstudio/br-sisbajud-helm -n br-sisbajud --version 1.7.1
```
<!-- {% endraw %} -->
