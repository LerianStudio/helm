<!-- {% raw %} -->
# Helm Upgrade from v1.1.0 to v1.1.1

## Topics

- **[Template Logic Improvements](#template-logic-improvements)**
  - [Boolean Parsing Alignment](#boolean-parsing-alignment)
  - [ALLOW_INSECURE_REDIS Override Support](#allow_insecure_redis-override-support)

## Template Logic Improvements

This patch release refines internal template helper functions to improve consistency between Helm chart boolean parsing and the application's runtime configuration parsing. No values schema changes are introduced, and no operator action is required for standard configurations.

### Boolean Parsing Alignment

**What changed:**

The chart introduces a new helper template `br-sta.libTrue` that mirrors the boolean parsing logic used by the application's `lib-commons` library (`parseBool` from `commons/security.go`). This helper recognizes `true`, `1`, `yes`, and `on` (case-insensitive, trimmed) as truthy values, matching the application's runtime behavior.

The chart now uses `br-sta.libTrue` instead of `br-sta.isTrue` when evaluating configuration keys that the application image reads directly:

- `ALLOW_CORS_WILDCARD`
- `ALLOW_INSECURE_REDIS`

**Before (v1.1.0):**

```yaml
{{- if and (has "*" (splitList "," (nospace (toString (index $data "CORS_ALLOWED_ORIGINS"))))) (ne (include $isTrue (index $data "ALLOW_CORS_WILDCARD" | default "")) "true") -}}
{{- fail "..." -}}
{{- end -}}
```

**After (v1.1.1):**

```yaml
{{- if and (has "*" (splitList "," (nospace (toString (index $data "CORS_ALLOWED_ORIGINS"))))) (ne (include "br-sta.libTrue" (index $data "ALLOW_CORS_WILDCARD" | default "")) "true") -}}
{{- fail "..." -}}
{{- end -}}
```

**Why it matters:**

The previous helper (`br-sta.isTrue`) accepted `true`, `1`, `t`, `T`, `TRUE`, and `True` as truthy. The application's runtime parser accepts `true`, `1`, `yes`, and `on` (case-insensitive). This mismatch could cause the chart's validation logic to pass while the application silently falls back to a deny-all CORS policy or attempts TLS connections when the operator intended plaintext.

**Operational impact:**

For standard configurations using `true` or `false` string literals, behavior is unchanged. If your values file sets `ALLOW_CORS_WILDCARD` or `ALLOW_INSECURE_REDIS` using non-standard truthy values (e.g., `t`, `T`), the chart may now reject the configuration at render time or behave differently:

| Value | v1.1.0 (br-sta.isTrue) | v1.1.1 (br-sta.libTrue) | Application Runtime |
|-------|------------------------|-------------------------|---------------------|
| `true` | truthy | truthy | truthy |
| `1` | truthy | truthy | truthy |
| `yes` | falsy | truthy | truthy |
| `on` | falsy | truthy | truthy |
| `t` | truthy | falsy | falsy |
| `T` | truthy | falsy | falsy |

> **Note:** If you have set `common.security.allowCorsWildcard` or `common.security.allowInsecureRedis` to non-standard values like `t` or `T`, update them to `true` or `false` before upgrading.

### ALLOW_INSECURE_REDIS Override Support

**What changed:**

The `br-sta.allowInsecureRedis` helper now checks for an explicit `ALLOW_INSECURE_REDIS` value in `common.extraEnv` before falling back to the standard resolution path (`common.security.allowInsecureRedis`, `common.configmap.ALLOW_INSECURE_REDIS`, or the Valkey-enabled default).

**Before (v1.1.0):**

```yaml
{{- define "br-sta.allowInsecureRedis" -}}
{{- $cm := .Values.common.configmap | default dict -}}
{{- include "lerian-common.cfgValue" (dict "configmap" $cm "nativeKey" "ALLOW_INSECURE_REDIS" "params" .Values.common.security "field" "allowInsecureRedis" "default" (include "br-sta.valkeyEnabled" .)) -}}
{{- end -}}
```

**After (v1.1.1):**

```yaml
{{- define "br-sta.allowInsecureRedis" -}}
{{- $cm := .Values.common.configmap | default dict -}}
{{- $e := toString (index (include "br-sta.extraEnv" . | fromYaml) "ALLOW_INSECURE_REDIS" | default "") -}}
{{- if and $e (ne $e "__valueFrom__") -}}{{- $e -}}{{- else -}}
{{- include "lerian-common.cfgValue" (dict "configmap" $cm "nativeKey" "ALLOW_INSECURE_REDIS" "params" .Values.common.security "field" "allowInsecureRedis" "default" (include "br-sta.valkeyEnabled" .)) -}}
{{- end -}}
{{- end -}}
```

**Why it matters:**

Operators can now override `ALLOW_INSECURE_REDIS` via `common.extraEnv` (or component-specific `extraEnv`) without the chart's validation logic ignoring that override. Previously, the helper only consulted `common.security.allowInsecureRedis` and `common.configmap.ALLOW_INSECURE_REDIS`, causing validation failures or incorrect TLS enforcement when the override was set elsewhere.

**Operational impact:**

If you have set `ALLOW_INSECURE_REDIS` in `common.extraEnv`, `manager.extraEnv`, or `worker.extraEnv`, the chart now respects that value during validation. Ensure the value is consistent across all components and matches your intended Redis/Valkey TLS configuration.

**Example:**

```yaml
common:
  extraEnv:
    ALLOW_INSECURE_REDIS: "true"
  datastores:
    redis:
      tls: false
```

> **Warning:** Setting `ALLOW_INSECURE_REDIS=true` in multi-tenant mode outside a development-class environment will cause the chart to fail rendering. This is intentional: the application refuses plaintext Redis in production multi-tenant deployments.

## Preview changes before upgrading

```bash
helm diff upgrade br-sta oci://ghcr.io/lerianstudio/br-sta-helm -n br-sta --version 1.1.1
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade br-sta oci://ghcr.io/lerianstudio/br-sta-helm -n br-sta --version 1.1.1
```
<!-- {% endraw %} -->
