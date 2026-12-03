<!-- {% raw %} -->
# Helm Upgrade from v1.1.0 to v1.1.1

## Topics

- **[Overview](#overview)**
- **[Validation fixes](#validation-fixes)**
  - [1. OBJECT_STORAGE_*_DISABLE_SSL default handling](#1-object_storage__disable_ssl-default-handling)
  - [2. MULTI_TENANT_REDIS_TLS precedence correction](#2-multi_tenant_redis_tls-precedence-correction)
  - [3. Streaming SASL credential enforcement](#3-streaming-sasl-credential-enforcement)
- **[Migration scenarios](#migration-scenarios)**
  - [Scenario 1: Default configuration (no multi-tenant, no streaming SASL)](#scenario-1-default-configuration-no-multi-tenant-no-streaming-sasl)
  - [Scenario 2: Multi-tenant mode with Redis TLS](#scenario-2-multi-tenant-mode-with-redis-tls)
  - [Scenario 3: Streaming with SASL authentication](#scenario-3-streaming-with-sasl-authentication)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

Chart version 1.1.1 is a **patch release** that fixes three validation bugs in the `_validate.tpl` template. These fixes prevent false-positive validation failures when certain configuration values are empty strings or when precedence chains are not correctly resolved.

**No breaking changes.** Existing installations with valid configurations are unaffected. Installations that previously failed validation due to empty string handling or precedence issues will now pass validation correctly.

| Aspect | v1.1.0 | v1.1.1 |
|--------|--------|--------|
| Chart version | 1.1.0 | 1.1.1 |
| App version | 1.2.0 | 1.2.0 (unchanged) |
| Breaking changes | N/A | None |
| Template changes | N/A | `templates/_validate.tpl` (validation logic only) |
| New configuration fields | N/A | None |

## Validation fixes

### 1. OBJECT_STORAGE_*_DISABLE_SSL default handling

**Problem in v1.1.0:**

The validation check for `OBJECT_STORAGE_STA_DISABLE_SSL` and `OBJECT_STORAGE_CCS_DISABLE_SSL` in multi-tenant mode did not handle empty string values correctly. When the `br-ccs.envValue` helper returned an empty string (e.g., when the key was not set in `brCcs.configmap`), the comparison `ne ... "false"` would evaluate to `true`, causing a false-positive validation failure.

**Before (v1.1.0):**

```yaml
{{- if ne (include "br-ccs.envValue" (dict "context" $ctx "key" (printf "%s_DISABLE_SSL" $p) "default" "false")) "false" -}}
{{- fail (printf "br-ccs: brCcs.configmap.%s_DISABLE_SSL must be \"false\" in multi-tenant mode outside a development ENV_NAME; got ENV_NAME=%q." $p $envRaw) -}}
{{- end -}}
```

**After (v1.1.1):**

```yaml
{{- /* A blank value reads as the lib-commons default, false. */ -}}
{{- if ne (include "br-ccs.envValue" (dict "context" $ctx "key" (printf "%s_DISABLE_SSL" $p) "default" "false") | default "false") "false" -}}
{{- fail (printf "br-ccs: brCcs.configmap.%s_DISABLE_SSL must be \"false\" in multi-tenant mode outside a development ENV_NAME; got ENV_NAME=%q." $p $envRaw) -}}
{{- end -}}
```

**Impact:**

- **v1.1.0:** If `brCcs.configmap.OBJECT_STORAGE_STA_DISABLE_SSL` or `brCcs.configmap.OBJECT_STORAGE_CCS_DISABLE_SSL` was omitted (relying on the lib-commons default of `false`), the validation would incorrectly fail with an error message about requiring `"false"` in multi-tenant mode.
- **v1.1.1:** Empty string values are now coerced to `"false"` before comparison, matching the lib-commons default behavior. Validation passes correctly when the key is omitted.

### 2. MULTI_TENANT_REDIS_TLS precedence correction

**Problem in v1.1.0:**

The validation check for `MULTI_TENANT_REDIS_TLS` only consulted `brCcs.configmap.MULTI_TENANT_REDIS_TLS`, ignoring the higher-precedence `brCcs.extraEnvVars.MULTI_TENANT_REDIS_TLS` override. This caused validation to fail when operators set the value via `extraEnvVars` instead of `configmap`.

**Before (v1.1.0):**

```yaml
{{- $gmt := (.Values.global | default dict).multiTenant | default dict -}}
{{- $redisTls := $gmt.redisTls | default "true" | toString -}}
{{- if hasKey $cm "MULTI_TENANT_REDIS_TLS" -}}{{- $redisTls = toString (index $cm "MULTI_TENANT_REDIS_TLS") -}}{{- end -}}
{{- if ne $redisTls "true" -}}
{{- fail (printf "br-ccs: MULTI_TENANT_REDIS_TLS must be \"true\" in multi-tenant mode outside a development ENV_NAME (the tenant-event Redis needs TLS); got ENV_NAME=%q." $envRaw) -}}
{{- end -}}
```

**After (v1.1.1):**

```yaml
{{- $gmt := (.Values.global | default dict).multiTenant | default dict -}}
{{- $redisTls := $gmt.redisTls | default "true" | toString -}}
{{- if hasKey $extra "MULTI_TENANT_REDIS_TLS" -}}{{- $redisTls = toString (index $extra "MULTI_TENANT_REDIS_TLS") | trim -}}
{{- else if hasKey $cm "MULTI_TENANT_REDIS_TLS" -}}{{- $redisTls = toString (index $cm "MULTI_TENANT_REDIS_TLS") -}}{{- end -}}
{{- if ne $redisTls "true" -}}
{{- fail (printf "br-ccs: MULTI_TENANT_REDIS_TLS must be \"true\" in multi-tenant mode outside a development ENV_NAME (the tenant-event Redis needs TLS); got ENV_NAME=%q." $envRaw) -}}
{{- end -}}
```

**Impact:**

- **v1.1.0:** Setting `brCcs.extraEnvVars.MULTI_TENANT_REDIS_TLS: "true"` was ignored by validation, causing false failures when `brCcs.configmap.MULTI_TENANT_REDIS_TLS` was omitted.
- **v1.1.1:** Validation now checks `brCcs.extraEnvVars` first (with trimming to handle whitespace), then falls back to `brCcs.configmap`, matching the runtime precedence chain. The value is also trimmed to prevent whitespace-related validation failures.

### 3. Streaming SASL credential enforcement

**Problem in v1.1.0:**

The validation logic enforced `STREAMING_SASL_MECHANISM` in non-development environments but did not validate the presence of the required `STREAMING_SASL_USERNAME` and `STREAMING_SASL_PASSWORD` credentials. This allowed invalid configurations to pass validation and fail at application runtime.

**Before (v1.1.0):**

```yaml
{{- if not (include "br-ccs.streamingValue" (dict "context" $ctx "key" "STREAMING_SASL_MECHANISM" "field" "saslMechanism")) -}}
{{- fail "br-ccs: STREAMING_SASL_MECHANISM is required outside a development ENV_NAME (PLAIN, SCRAM-SHA-256 or SCRAM-SHA-512; brCcs.configmap.STREAMING_SASL_MECHANISM or global.streaming.saslMechanism)." -}}
{{- end -}}
```

**After (v1.1.1):**

```yaml
{{- if not (include "br-ccs.streamingValue" (dict "context" $ctx "key" "STREAMING_SASL_MECHANISM" "field" "saslMechanism")) -}}
{{- fail "br-ccs: STREAMING_SASL_MECHANISM is required outside a development ENV_NAME (PLAIN, SCRAM-SHA-256 or SCRAM-SHA-512; brCcs.configmap.STREAMING_SASL_MECHANISM or global.streaming.saslMechanism)." -}}
{{- end -}}
{{- /* lib-streaming refuses a mechanism without its username and password; the password only comes from brCcs.secrets (extraEnvVars is refused by check 0). */ -}}
{{- if not (include "br-ccs.streamingValue" (dict "context" $ctx "key" "STREAMING_SASL_USERNAME" "field" "saslUsername")) -}}
{{- fail "br-ccs: STREAMING_SASL_USERNAME is required outside a development ENV_NAME (brCcs.configmap.STREAMING_SASL_USERNAME, brCcs.extraEnvVars or global.streaming.saslUsername)." -}}
{{- end -}}
{{- if and (not $useExisting) (not (include "br-ccs.secretValue" (dict "context" $ctx "key" "STREAMING_SASL_PASSWORD"))) -}}
{{- fail "br-ccs: brCcs.secrets.STREAMING_SASL_PASSWORD is required outside a development ENV_NAME (or brCcs.useExistingSecret with the key in that Secret)." -}}
{{- end -}}
```

**Impact:**

- **v1.1.0:** Configurations with `STREAMING_SASL_MECHANISM` set but missing `STREAMING_SASL_USERNAME` or `STREAMING_SASL_PASSWORD` would pass validation and fail at application startup with authentication errors.
- **v1.1.1:** Validation now enforces the presence of all three SASL credentials when a mechanism is configured in non-development environments. The password must come from `brCcs.secrets.STREAMING_SASL_PASSWORD` or an existing secret referenced by `brCcs.useExistingSecret`.

## Migration scenarios

### Scenario 1: Default configuration (no multi-tenant, no streaming SASL)

**Current configuration (v1.1.0):**

```yaml
brCcs:
  configmap:
    ENV_NAME: "production"
    # OBJECT_STORAGE_*_DISABLE_SSL omitted (defaults to false)
    # MULTI_TENANT_REDIS_TLS omitted (not in multi-tenant mode)
    # STREAMING_SASL_MECHANISM omitted (SASL disabled)
```

**Action required:** None. The validation fixes do not affect installations without multi-tenant mode or streaming SASL authentication.

**Result after upgrade:** No configuration changes; validation passes as before.

---

### Scenario 2: Multi-tenant mode with Redis TLS

**Current configuration (v1.1.0):**

```yaml
global:
  multiTenant:
    enabled: true
    redisTls: "true"  # or omitted (defaults to "true")
brCcs:
  configmap:
    ENV_NAME: "production"
    # MULTI_TENANT_REDIS_TLS omitted, relying on global.multiTenant.redisTls
```

**Known issue in v1.1.0:** If `MULTI_TENANT_REDIS_TLS` was set via `brCcs.extraEnvVars` instead of `brCcs.configmap`, validation would fail with:

```
br-ccs: MULTI_TENANT_REDIS_TLS must be "true" in multi-tenant mode outside a development ENV_NAME
```

**Action required:** None if using `global.multiTenant.redisTls` or `brCcs.configmap.MULTI_TENANT_REDIS_TLS`. If you previously worked around the v1.1.0 bug by duplicating the value in both `extraEnvVars` and `configmap`, you can now remove the `configmap` entry:

**Before workaround (v1.1.0):**

```yaml
brCcs:
  configmap:
    MULTI_TENANT_REDIS_TLS: "true"  # Workaround for validation bug
  extraEnvVars:
    - name: MULTI_TENANT_REDIS_TLS
      value: "true"
```

**After (v1.1.1):**

```yaml
brCcs:
  extraEnvVars:
    - name: MULTI_TENANT_REDIS_TLS
      value: "true"
  # configmap entry no longer needed
```

**Result after upgrade:** Validation correctly resolves `MULTI_TENANT_REDIS_TLS` from `extraEnvVars` with precedence over `configmap`.

---

### Scenario 3: Streaming with SASL authentication

**Current configuration (v1.1.0):**

```yaml
global:
  streaming:
    saslMechanism: "SCRAM-SHA-256"
    saslUsername: "br-ccs-kafka-user"
brCcs:
  configmap:
    ENV_NAME: "production"
  secrets:
    STREAMING_SASL_PASSWORD: "kafka-password-here"
```

**Known issue in v1.1.0:** If `STREAMING_SASL_USERNAME` or `STREAMING_SASL_PASSWORD` was omitted, validation would pass but the application would fail at startup with authentication errors.

**Action required:** Ensure all three SASL credentials are configured when using streaming SASL authentication in non-development environments:

1. **`STREAMING_SASL_MECHANISM`** — Set via `brCcs.configmap.STREAMING_SASL_MECHANISM` or `global.streaming.saslMechanism`
2. **`STREAMING_SASL_USERNAME`** — Set via `brCcs.configmap.STREAMING_SASL_USERNAME`, `brCcs.extraEnvVars`, or `global.streaming.saslUsername`
3. **`STREAMING_SASL_PASSWORD`** — Set via `brCcs.secrets.STREAMING_SASL_PASSWORD` or an existing secret referenced by `brCcs.useExistingSecret`

**Example with all credentials:**

```yaml
global:
  streaming:
    saslMechanism: "SCRAM-SHA-256"
    saslUsername: "br-ccs-kafka-user"
brCcs:
  configmap:
    ENV_NAME: "production"
  secrets:
    STREAMING_SASL_PASSWORD: "kafka-password-here"
```

**Example with existing secret:**

```yaml
global:
  streaming:
    saslMechanism: "SCRAM-SHA-256"
    saslUsername: "br-ccs-kafka-user"
brCcs:
  useExistingSecret: "br-ccs-streaming-creds"
  # The existing secret must contain a key named STREAMING_SASL_PASSWORD
```

> **Important:** The `STREAMING_SASL_PASSWORD` must come from `brCcs.secrets` or an existing secret. Setting it via `brCcs.extraEnvVars` is refused by validation (check 0 in the template).

**Result after upgrade:** Validation enforces the presence of all three SASL credentials. Incomplete configurations that previously passed validation will now fail with a clear error message indicating which credential is missing.

## Preview changes before upgrading

```bash
helm diff upgrade br-ccs oci://registry-1.docker.io/lerianstudio/br-ccs-helm --version 1.1.1 -n br-ccs
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade br-ccs oci://registry-1.docker.io/lerianstudio/br-ccs-helm --version 1.1.1 -n br-ccs
```
<!-- {% endraw %} -->
