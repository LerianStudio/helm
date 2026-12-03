# Helm Upgrade from v1.1.1 to v1.1.2

## Topics

- **[Removed validation logic](#removed-validation-logic)**
  - [Deprecated key warnings removed](#deprecated-key-warnings-removed)
  - [Template helper cleanup](#template-helper-cleanup)
  - [Documentation updates](#documentation-updates)
- **[Strict boolean validation added](#strict-boolean-validation-added)**
  - [Affected environment variables](#affected-environment-variables)
  - [Migration steps](#migration-steps)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Removed validation logic

### Deprecated key warnings removed

Chart v1.1.1 included logic to detect and warn about environment variable keys that the br-sta application image no longer reads. This validation has been removed in v1.1.2.

**What changed:**

| Component | v1.1.1 | v1.1.2 |
|-----------|--------|--------|
| Deprecated key detection | Active — chart warned about ~50 removed keys in NOTES.txt | Removed — deprecated keys are now silently ignored |
| Template helpers | `br-sta.removedKeys` and `br-sta.removedKey` defined | Helpers deleted |
| ConfigMap/Secret filtering | Keys filtered out if marked as removed | All user-provided keys emitted verbatim |

**Before (v1.1.1):**

```yaml
# NOTES.txt output example
WARNING: these keys are set but the image no longer reads them, so the chart no
longer emits them: POSTGRES_MAX_CONNECTIONS, TRUST_STORE_S3_BUCKET, OUTBOX_ENABLED.
```

**After (v1.1.2):**

No warning is displayed. Deprecated keys in `common.configmap`, `common.secrets`, or `worker.configmap` are passed through to the ConfigMap/Secret resources but remain inert at runtime.

### Template helper cleanup

The following template helpers have been removed from `templates/_helpers.tpl`:

- `br-sta.removedKeys` — previously returned a JSON array of ~50 deprecated environment variable names
- `br-sta.removedKey` — previously returned `"true"` if a key was deprecated or had the `OUTBOX_` prefix

These helpers were referenced in:
- `templates/NOTES.txt` (warning generation)
- `templates/common/configmap.yaml` (filtering logic)
- `templates/common/secrets.yaml` (filtering logic)
- `templates/worker/configmap.yaml` (filtering logic)

All filtering logic has been removed. User-provided keys are now emitted directly without deprecation checks.

### Documentation updates

The `values.yaml` documentation for `common.secrets` has been updated:

**Before (v1.1.1):**

```yaml
# Any other key is emitted verbatim, except the keys
# the image no longer reads (br-sta.removedKeys; NOTES lists any still set).
```

**After (v1.1.2):**

```yaml
# A key the image does not read is not modeled: any other
# key is emitted verbatim, and a retired key left here is inert.
```

> **Note:** If your `values.yaml` contains deprecated environment variables from older chart versions, they will now be included in the rendered ConfigMap/Secret but will have no effect on application behavior. You may clean them up at your convenience.

## Strict boolean validation added

### Affected environment variables

Chart v1.1.2 adds strict validation for boolean environment variables that the br-sta application reads as exact string matches (`"true"` or `"false"` only, with no case folding or alternative spellings like `"1"`, `"t"`, or `"TRUE"`).

The following environment variables are now validated:

| Variable | Default | Description |
|----------|---------|-------------|
| `MULTI_TENANT_ENABLED` | `false` | Enables multi-tenant mode |
| `STREAMING_TLS_ENABLED` | `false` | Enables TLS for streaming connections |
| `STREAMING_SASL_ALLOW_PLAINTEXT` | `false` | Allows plaintext SASL authentication |
| `MULTI_TENANT_ALLOW_INSECURE_HTTP` | `false` | Allows insecure HTTP for multi-tenant API |
| `MULTI_TENANT_REDIS_TLS` | `false` | Enables TLS for multi-tenant Redis |
| `IDP_DECLARATION_ENABLED` | `false` | Enables IDP declaration mode |
| `STREAMING_TOPIC_AUTO_PROVISION` | `false` | Enables automatic topic provisioning |
| `ENABLE_TELEMETRY` | `false` | Enables observability telemetry |

**Validation rule:**

Each variable must be set to exactly `"true"` or `"false"` (as strings). The chart will fail template rendering if any of these variables contain:
- Uppercase variants (`"TRUE"`, `"FALSE"`)
- Numeric equivalents (`"1"`, `"0"`)
- Single-letter abbreviations (`"t"`, `"f"`)
- Padded values (`" true "`, `"false "`)
- Empty strings (unless the variable is omitted entirely)

**Error example:**

```yaml
# This will fail validation:
common:
  configmap:
    MULTI_TENANT_ENABLED: "TRUE"
```

```bash
Error: FAILED: template: br-sta/templates/common/configmap.yaml:1:3: executing "br-sta/templates/common/configmap.yaml" at <include "br-sta.validate" .>: error calling include: template: br-sta/templates/_helpers.tpl:954:5: executing "br-sta.configmapData" at <fail (printf "\n\nERROR: br-sta: %s must be exactly true or false (got %q): the image reads no 1, t or uppercase spelling, and the chart takes no padded one.\n" $k $bv)>: template: br-sta/templates/_helpers.tpl:954:10: executing "br-sta.configmapData" at <printf "\n\nERROR: br-sta: %s must be exactly true or false (got %q): the image reads no 1, t or uppercase spelling, and the chart takes no padded one.\n" $k $bv>:

ERROR: br-sta: MULTI_TENANT_ENABLED must be exactly true or false (got "TRUE"): the image reads no 1, t or uppercase spelling, and the chart takes no padded one.
```

### Migration steps

1. **Audit your current values** for any of the eight validated boolean variables:

```bash
helm get values br-sta -n br-sta -o yaml | grep -E '(MULTI_TENANT_ENABLED|STREAMING_TLS_ENABLED|STREAMING_SASL_ALLOW_PLAINTEXT|MULTI_TENANT_ALLOW_INSECURE_HTTP|MULTI_TENANT_REDIS_TLS|IDP_DECLARATION_ENABLED|STREAMING_TOPIC_AUTO_PROVISION|ENABLE_TELEMETRY)'
```

2. **Correct any non-compliant values** in your `values.yaml`:

```yaml
# Before: non-compliant values
common:
  configmap:
    MULTI_TENANT_ENABLED: "TRUE"        # ❌ Uppercase
    STREAMING_TLS_ENABLED: "1"          # ❌ Numeric
    IDP_DECLARATION_ENABLED: " true "   # ❌ Padded

# After: compliant values
common:
  configmap:
    MULTI_TENANT_ENABLED: "true"        # ✅ Exact string
    STREAMING_TLS_ENABLED: "true"       # ✅ Exact string
    IDP_DECLARATION_ENABLED: "true"     # ✅ Exact string
```

3. **Validate your corrected values** using `helm template` before upgrading:

```bash
helm template br-sta oci://ghcr.io/lerianstudio/br-sta-helm \
  --version 1.1.2 -n br-sta -f values.yaml > /dev/null
```

If validation passes, the command will exit silently. If validation fails, you will see the specific variable and invalid value in the error message.

> **Important:** The validation applies to values set in `common.configmap`, `common.secrets`, and `worker.configmap`. It also applies to the `observability.enabled` global value when it controls `ENABLE_TELEMETRY`.

> **Warning:** If you use `--set` flags to override boolean variables, ensure the values are quoted and exact: `--set common.configmap.MULTI_TENANT_ENABLED="true"` (not `--set common.configmap.MULTI_TENANT_ENABLED=true` without quotes, which may be interpreted as a boolean type by Helm).

## Preview changes before upgrading

```bash
helm diff upgrade br-sta oci://ghcr.io/lerianstudio/br-sta-helm -n br-sta --version 1.1.2
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade br-sta oci://ghcr.io/lerianstudio/br-sta-helm -n br-sta --version 1.1.2
```
