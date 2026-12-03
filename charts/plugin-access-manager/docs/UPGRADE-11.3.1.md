# Helm Upgrade from v11.3.0 to v11.3.1

## Topics

- **[Fixes](#fixes)**
  - [1. Caradhras Image Tag Updated to 2.6.0](#1-caradhras-image-tag-updated-to-260)
- **[Action Required](#action-required)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Fixes

### 1. Caradhras Image Tag Updated to 2.6.0

The default Caradhras image tag has been updated from `2.1.0` to `2.6.0`. This is a minor version bump that includes bug fixes and improvements to the Caradhras authentication backend.

| Setting | v11.3.0 | v11.3.1 |
|---------|---------|---------|
| `caradhras.image.tag` | `2.1.0` | `2.6.0` |
| Default in `_helpers.tpl` | `2.1.0` | `2.6.0` |

**What changed:**

The chart's `values.yaml` and the `caradhras.imageTag` helper template both now default to `2.6.0`:

**Before (v11.3.0):**

```yaml
caradhras:
  image:
    repository: ghcr.io/lerianstudio/caradhras
    pullPolicy: Always
    tag: "2.1.0"
```

**After (v11.3.1):**

```yaml
caradhras:
  image:
    repository: ghcr.io/lerianstudio/caradhras
    pullPolicy: Always
    tag: "2.6.0"
```

**Why this matters:**

1. **Bug fixes**: Caradhras 2.6.0 includes fixes for authentication edge cases and improved error handling
2. **Compatibility**: This version maintains full backward compatibility with the existing API surface used by identity and auth services
3. **No breaking changes**: The upgrade from 2.1.0 to 2.6.0 requires no configuration changes or data migrations

**Operational impact:**

- The Caradhras deployment will perform a rolling update to the new image version
- Existing sessions and authentication state are preserved during the rollout
- No downtime is expected during the upgrade (assuming multiple replicas are configured)

> **Note:** If you have explicitly pinned `caradhras.image.tag` to `2.1.0` in your `values.yaml`, that override will continue to work. However, we recommend removing the explicit pin to adopt the new default, or updating it to `2.6.0`.

> **Important:** If you are using `auth.initUser.enabled=true`, the version validation logic requires Caradhras >= 2.1.0. The new default of 2.6.0 satisfies this requirement and provides a better experience for first-admin creation.

## Action Required

**For most operators:** No action is required. The upgrade will automatically pull the new Caradhras 2.6.0 image and perform a rolling update.

**If you have pinned the Caradhras version:**

Check your current `values.yaml` for an explicit `caradhras.image.tag` override:

```bash
helm get values plugin-access-manager -n midaz-plugins
```

If you see:

```yaml
caradhras:
  image:
    tag: "2.1.0"
```

You have two options:

#### Option 1: Remove the pin and adopt the new default

Remove the `caradhras.image.tag` line from your `values.yaml` to use the chart's new default of `2.6.0`:

```yaml
caradhras:
  image:
    # tag: "2.1.0"  # Remove this line
    repository: ghcr.io/lerianstudio/caradhras
    pullPolicy: Always
```

#### Option 2: Explicitly upgrade to 2.6.0

Update your `values.yaml` to explicitly set the new version:

```yaml
caradhras:
  image:
    tag: "2.6.0"
    repository: ghcr.io/lerianstudio/caradhras
    pullPolicy: Always
```

> **Warning:** Staying on Caradhras 2.1.0 is not recommended. While it will continue to work, you will miss bug fixes and improvements included in 2.6.0.

## Preview changes before upgrading

```bash
helm diff upgrade plugin-access-manager oci://registry-1.docker.io/lerianstudio/plugin-access-manager -n midaz-plugins --version 11.3.1
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade plugin-access-manager oci://registry-1.docker.io/lerianstudio/plugin-access-manager -n midaz-plugins --version 11.3.1
```
