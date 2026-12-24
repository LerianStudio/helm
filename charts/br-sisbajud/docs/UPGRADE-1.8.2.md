<!-- {% raw %} -->
# Helm Upgrade from v1.8.1 to v1.8.2

## Topics

- **[Fixes](#fixes)**
  - [Return file generation limit now optional](#return-file-generation-limit-now-optional)

## Fixes

### Return file generation limit now optional

The chart now allows the `RETURN_FILE_GENERATION_LIMIT` environment variable to be omitted, letting the application use its built-in default instead of forcing the chart's hardcoded value of `500`.

| Setting | v1.8.1 | v1.8.2 |
|---------|--------|--------|
| `RETURN_FILE_GENERATION_LIMIT` default | Always set to `500` | Optional (omitted if not configured) |
| Application behavior when unset | N/A (always set by chart) | Uses application's built-in default |

**Before (v1.8.1):**

```yaml
{{- /* _helpers.tpl template logic */}}
{{ include $kv (dict "cm" $cm "p" $w.returnFile "f" "limit" "k" "RETURN_FILE_GENERATION_LIMIT" "d" "500") }}
```

The chart always emitted `RETURN_FILE_GENERATION_LIMIT: "500"` in the ConfigMap, regardless of whether `brSisbajud.workers.returnFile.limit` was set in values.

**After (v1.8.2):**

```yaml
{{- /* _helpers.tpl template logic */}}
{{ include $kv (dict "cm" $cm "p" $w.returnFile "f" "limit" "k" "RETURN_FILE_GENERATION_LIMIT" "opt" true) }}
```

The chart now omits `RETURN_FILE_GENERATION_LIMIT` from the ConfigMap when `brSisbajud.workers.returnFile.limit` is not set, allowing the application to use its own default.

**values.yaml documentation update:**

**Before (v1.8.1):**

```yaml
#   returnFile:            { enabled, scanInterval, limit, environment }
```

**After (v1.8.2):**

```yaml
#   returnFile:            { enabled, scanInterval, limit, environment }
#                          limit unset = the app default of the deployed image
```

#### What changed

The template helper now uses `"opt" true` instead of `"d" "500"`, marking the field as optional. When `brSisbajud.workers.returnFile.limit` is not set in your values, the ConfigMap will not contain `RETURN_FILE_GENERATION_LIMIT`, and the application will use its built-in default (which may differ by image version).

#### Operational impact

**If you have not customized `brSisbajud.workers.returnFile.limit`:**

The ConfigMap will change from:

```yaml
RETURN_FILE_GENERATION_LIMIT: "500"
```

to having this key omitted entirely. The application will use its built-in default instead of the chart's hardcoded `500`.

> **Important:** The application's built-in default may differ from `500`. Check the application documentation or release notes for your deployed image version to understand the default behavior.

**If you have explicitly set `brSisbajud.workers.returnFile.limit`:**

No change. The ConfigMap will continue to contain your configured value:

```yaml
brSisbajud:
  workers:
    returnFile:
      limit: 1000
```

Results in:

```yaml
RETURN_FILE_GENERATION_LIMIT: "1000"
```

#### Migration steps

**Option 1: Keep the v1.8.1 behavior (explicit limit of 500)**

If you want to maintain the exact same behavior as v1.8.1, explicitly set the limit:

```yaml
brSisbajud:
  workers:
    returnFile:
      enabled: true
      scanInterval: 3600
      limit: 500
      environment: "PRODUCTION"
```

**Option 2: Use the application's built-in default**

If you want to let the application use its built-in default, ensure `limit` is not set:

```yaml
brSisbajud:
  workers:
    returnFile:
      enabled: true
      scanInterval: 3600
      # limit: not set - application will use its built-in default
      environment: "PRODUCTION"
```

> **Note:** The application's default may change between image versions. If you require a stable, predictable limit, use Option 1.

> **Warning:** If you previously relied on the chart's `500` default and your application's built-in default differs, this change may affect the number of return files generated per batch. Review your application's documentation before upgrading.

## Preview changes before upgrading

```bash
helm diff upgrade br-sisbajud oci://ghcr.io/lerianstudio/br-sisbajud-helm -n br-sisbajud --version 1.8.2
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade br-sisbajud oci://ghcr.io/lerianstudio/br-sisbajud-helm -n br-sisbajud --version 1.8.2
```
<!-- {% endraw %} -->
