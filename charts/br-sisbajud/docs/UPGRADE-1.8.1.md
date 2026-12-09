<!-- {% raw %} -->
# Helm Upgrade from v1.8.0 to v1.8.1

## Topics

- **[Changes](#changes)**
  - [Application version update](#application-version-update)
  - [Chart formatting cleanup](#chart-formatting-cleanup)
  - [Default image tags](#default-image-tags)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Changes

### Application version update

The chart now deploys application version 1.5.1, up from 1.5.0 in the previous release.

| Setting | v1.8.0 | v1.8.1 |
|---------|--------|--------|
| Chart version | `1.8.0` | `1.8.1` |
| Application version (`appVersion`) | `1.5.0` | `1.5.1` |
| Default `brSisbajud.image.tag` | `""` (uses `appVersion`) | `"1.5.1"` (explicit) |
| Default `migrations.image.tag` | `""` (uses `appVersion`) | `"1.5.1"` (explicit) |

**Before (v1.8.0):**

```yaml
brSisbajud:
  image:
    repository: ghcr.io/lerianstudio/br-sisbajud
    tag: ""
    pullPolicy: IfNotPresent

migrations:
  image:
    repository: ghcr.io/lerianstudio/br-sisbajud-migrations
    tag: ""
    pullPolicy: IfNotPresent
```

**After (v1.8.1):**

```yaml
brSisbajud:
  image:
    repository: ghcr.io/lerianstudio/br-sisbajud
    tag: "1.5.1"
    pullPolicy: IfNotPresent

migrations:
  image:
    repository: ghcr.io/lerianstudio/br-sisbajud-migrations
    tag: "1.5.1"
    pullPolicy: IfNotPresent
```

> **Note:** The image tag is now explicitly set to `"1.5.1"` in the default values. Previously, an empty tag (`""`) would fall back to `Chart.appVersion`. This change makes the default tag visible in the values file but does not alter runtime behavior — both versions deploy the same image when no override is provided.

#### For operators using custom image tags

If you have explicitly set `brSisbajud.image.tag` or `migrations.image.tag` in your `values.yaml`, no action is required. Your custom tags will continue to override the defaults.

```yaml
brSisbajud:
  image:
    tag: "1.5.0"  # Your custom tag remains active
```

#### For operators using default tags

The upgrade will automatically pull and deploy version 1.5.1 of both the application and migrations images. Verify that your image pull secrets and registry access are configured correctly.

### Chart formatting cleanup

The `Chart.yaml` file has been reformatted to remove extraneous blank lines. This is a cosmetic change with no operational impact — it does not affect rendered manifests, resource names, labels, or any runtime behavior.

**Changes:**
- Removed blank lines between top-level fields (`type`, `home`, `sources`, `maintainers`, `version`, `appVersion`, `keywords`, `icon`)
- No changes to field values or chart metadata

> **Note:** This cleanup improves chart readability and consistency but does not require any action from operators.

### Default image tags

The chart now includes explicit default image tags in `values.yaml` for both the application and migrations containers.

| Flag | v1.8.0 Default | v1.8.1 Default | Description |
|------|----------------|----------------|-------------|
| `brSisbajud.image.tag` | `""` | `"1.5.1"` | Application image tag (falls back to `appVersion` when empty) |
| `migrations.image.tag` | `""` | `"1.5.1"` | Migrations image tag (falls back to `appVersion` when empty) |

**Behavior:**

In both versions, when the tag is empty (`""`), the chart template uses `Chart.appVersion` as the fallback. The v1.8.1 change makes the default tag explicit in the values file, improving visibility for operators reviewing the configuration.

**Template logic (unchanged):**

```yaml
image: "{{ .Values.brSisbajud.image.repository }}:{{ .Values.brSisbajud.image.tag | default .Chart.AppVersion }}"
```

> **Important:** If you have set `brSisbajud.image.tag` or `migrations.image.tag` to an empty string (`""`) explicitly in your `values.yaml` to force the use of `Chart.appVersion`, you can now remove that line — the chart will continue to use `appVersion` (1.5.1) by default.

## Preview changes before upgrading

```bash
helm diff upgrade br-sisbajud oci://ghcr.io/lerianstudio/br-sisbajud-helm -n br-sisbajud --version 1.8.1
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade br-sisbajud oci://ghcr.io/lerianstudio/br-sisbajud-helm -n br-sisbajud --version 1.8.1
```
<!-- {% endraw %} -->
