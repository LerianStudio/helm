<!-- {% raw %} -->
# Helm Upgrade from v11.3.2 to v11.3.3

## Topics

- **[Fixes](#fixes)**
  - [1. Caradhras Backend Image Tag Updated](#1-caradhras-backend-image-tag-updated)
  - [2. Caradhras UI Image Configuration Now Explicit in values.yaml](#2-caradhras-ui-image-configuration-now-explicit-in-valuesyaml)
  - [3. Empty Caradhras Image Tag Now Fails Render with Clear Error](#3-empty-caradhras-image-tag-now-fails-render-with-clear-error)
  - [4. Caradhras UI Image Tag Now Required When UI is Enabled](#4-caradhras-ui-image-tag-now-required-when-ui-is-enabled)
- **[Action Required](#action-required)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Fixes

### 1. Caradhras Backend Image Tag Updated

The Caradhras backend image has been updated from `2.6.0` to `2.6.1`.

| Setting | v11.3.2 | v11.3.3 |
|---------|---------|---------|
| `caradhras.image.tag` | `2.6.0` | `2.6.1` |

**What this means for operators:**

This is a patch version update that includes bug fixes and stability improvements for the Caradhras backend service. The upgrade will trigger a rolling restart of Caradhras pods.

**No action required** unless you have explicitly pinned `caradhras.image.tag` to `2.6.0` in your values overrides. If you have, you can either:

- Remove the override to use the chart default (`2.6.1`), or
- Update your override to `2.6.1`

### 2. Caradhras UI Image Configuration Now Explicit in values.yaml

The Caradhras UI image configuration has been moved from template defaults into `values.yaml`, making it visible and easier to override.

**Before (v11.3.2):**

```yaml
caradhras:
  ui:
    enabled: false
    # No image configuration visible in values.yaml
    # Defaults lived in templates/caradhras/ui-*.yaml
```

**After (v11.3.3):**

```yaml
caradhras:
  ui:
    enabled: false
    image:
      repository: ghcr.io/lerianstudio/caradhras-ui
      # -- The UI ships on its own version line; the chart bump from a Caradhras
      # -- release leaves it alone. Required when the UI is enabled.
      tag: "1.4.0"
      pullPolicy: Always
```

**What this means for operators:**

1. **Better visibility**: The UI image configuration is now documented in `values.yaml` alongside other image settings
2. **Explicit versioning**: The comment clarifies that the UI follows its own version line, independent of the Caradhras backend version
3. **No behavioral change**: The default values remain the same (`ghcr.io/lerianstudio/caradhras-ui:1.4.0` with `Always` pull policy)

**Action required:**

None. If you have `caradhras.ui.enabled=false` (the default), this change has no effect. If you have `caradhras.ui.enabled=true` and were relying on template defaults, the behavior is unchanged.

If you want to override the UI image, you can now do so explicitly in your values:

```yaml
caradhras:
  ui:
    enabled: true
    image:
      repository: my-registry.example.com/caradhras-ui
      tag: "1.4.0"
      pullPolicy: IfNotPresent
```

### 3. Empty Caradhras Image Tag Now Fails Render with Clear Error

The chart now validates that `caradhras.image.tag` is set before rendering, preventing accidental deployments with an outdated or missing image tag.

**Before (v11.3.2):**

The `caradhras.imageTag` helper had a hardcoded fallback default of `2.6.0`:

```yaml
{{- define "caradhras.imageTag" -}}
{{- include "caradhras.value" (dict "newVal" .Values.caradhras.image.tag "oldVal" (dig "backend" "image" "tag" "" .Values.auth) "default" "2.6.0") -}}
{{- end }}
```

If both `caradhras.image.tag` and the legacy `auth.backend.image.tag` were empty, the chart would silently fall back to `2.6.0`.

**After (v11.3.3):**

The hardcoded default has been removed, and the helper now fails the render with a clear error message if no tag is set:

```yaml
{{- define "caradhras.imageTag" -}}
{{- $tag := include "caradhras.value" (dict "newVal" .Values.caradhras.image.tag "oldVal" (dig "backend" "image" "tag" "" .Values.auth) "default" "") -}}
{{- if not $tag -}}
{{- fail "\n\nERROR: caradhras.image.tag is empty and no legacy auth.backend.image.tag is set, so there is no Caradhras image to deploy.\n   Set caradhras.image.tag (values.yaml ships the chart default), or auth.backend.image.tag on an install that still uses the legacy path.\n" -}}
{{- end -}}
{{- $tag -}}
{{- end }}
```

**What this means for operators:**

1. **Prevents stale deployments**: The chart will refuse to render if the image tag is missing, rather than silently falling back to an old version
2. **Clear error messages**: If you accidentally clear `caradhras.image.tag`, you'll get a helpful error explaining what to set
3. **No impact on normal upgrades**: The chart's `values.yaml` ships with `caradhras.image.tag: "2.6.1"`, so standard upgrades are unaffected

**When this error appears:**

You will see this error if:

- You explicitly set `caradhras.image.tag: ""` or `caradhras.image.tag: null` in your values overrides
- You are using the legacy `auth.backend.image.tag` path and it is also empty

**How to fix it:**

Set `caradhras.image.tag` in your values:

```yaml
caradhras:
  image:
    tag: "2.6.1"
```

Or, if you are still using the legacy configuration path, set `auth.backend.image.tag`:

```yaml
auth:
  backend:
    image:
      tag: "2.6.1"
```

> **Note:** The legacy `auth.backend` configuration path is deprecated. New deployments should use `caradhras.*` fields directly.

### 4. Caradhras UI Image Tag Now Required When UI is Enabled

The Caradhras UI deployment template now enforces that `caradhras.ui.image.tag` is set when `caradhras.ui.enabled=true`, preventing accidental deployments with a missing tag.

**Before (v11.3.2):**

The UI deployment template had a hardcoded fallback default:

```yaml
image: "{{ $img.repository | default "ghcr.io/lerianstudio/caradhras-ui" }}:{{ $img.tag | default "1.4.0" }}"
```

If `caradhras.ui.image.tag` was empty, the chart would silently fall back to `1.4.0`.

**After (v11.3.3):**

The fallback has been replaced with a `required` check:

```yaml
image: "{{ $img.repository | default "ghcr.io/lerianstudio/caradhras-ui" }}:{{ required "caradhras.ui.image.tag is empty: set the Caradhras UI image tag to deploy (values.yaml ships the chart default)" $img.tag }}"
```

**What this means for operators:**

1. **Explicit configuration**: The chart will refuse to render if `caradhras.ui.enabled=true` but `caradhras.ui.image.tag` is empty
2. **Prevents stale UI deployments**: You cannot accidentally deploy the UI without specifying which version to use
3. **No impact when UI is disabled**: If `caradhras.ui.enabled=false` (the default), this check does not run

**When this error appears:**

You will see this error if:

- You set `caradhras.ui.enabled=true`
- You explicitly set `caradhras.ui.image.tag: ""` or `caradhras.ui.image.tag: null`

**How to fix it:**

Set `caradhras.ui.image.tag` in your values:

```yaml
caradhras:
  ui:
    enabled: true
    image:
      tag: "1.4.0"
```

> **Important:** The chart's `values.yaml` now ships with `caradhras.ui.image.tag: "1.4.0"` as the default. If you enable the UI without overriding the tag, the chart default will be used.

## Action Required

None. This is a patch release with no breaking changes.

**Expected behavior after upgrade:**

1. Caradhras backend pods will restart once with the new `2.6.1` image (rolling update)
2. If you have `caradhras.ui.enabled=true`, the UI pods will continue running with the same `1.4.0` image (no restart unless you change the tag)
3. All validation checks will pass if you are using the chart defaults or have explicitly set image tags in your values

**Optional actions:**

- If you have pinned `caradhras.image.tag: "2.6.0"` in your values overrides, consider removing the override to use the chart default, or update it to `2.6.1`
- If you are using the legacy `auth.backend.image.tag` configuration path, consider migrating to `caradhras.image.tag` for consistency with current chart conventions

## Preview changes before upgrading

```bash
helm diff upgrade plugin-access-manager oci://registry-1.docker.io/lerianstudio/plugin-access-manager -n midaz-plugins --version 11.3.3
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade plugin-access-manager oci://registry-1.docker.io/lerianstudio/plugin-access-manager -n midaz-plugins --version 11.3.3
```
<!-- {% endraw %} -->
