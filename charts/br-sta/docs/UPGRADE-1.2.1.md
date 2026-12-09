# Helm Upgrade from v1.2.0 to v1.2.1

## Topics

- **[Application version update](#application-version-update)**
  - [Image tag changes](#image-tag-changes)
  - [Operational impact](#operational-impact)

## Application version update

### Image tag changes

This patch release updates the default application image tag from `1.5.0` to `1.6.0`. The chart version is incremented to `1.2.1` to reflect this change.

**What changed:**

| Setting | v1.2.0 | v1.2.1 |
|---------|--------|--------|
| Chart version | `1.2.0` | `1.2.1` |
| Default appVersion | `1.5.0` | `1.6.0` |

The `appVersion` field in `Chart.yaml` controls the default image tag for all br-sta components:

- Manager deployment (`manager.image.tag`)
- Worker deployment (`worker.image.tag`)
- Migrations job (`migrations.image.tag`)
- Mock STA server (`mockSta.image.tag`, dev-only)

**Before (v1.2.0):**

```yaml
# Chart.yaml
version: 1.2.0
appVersion: "1.5.0"
```

**After (v1.2.1):**

```yaml
# Chart.yaml
version: 1.2.1
appVersion: "1.6.0"
```

### Operational impact

Upgrading to chart v1.2.1 will automatically pull application image version `1.6.0` for all components unless you have explicitly overridden image tags in your `values.yaml`.

**If you have NOT overridden image tags:**

The upgrade will deploy application version `1.6.0` to all components. Review the [br-sta application release notes](https://github.com/lerianstudio/br-sta/releases/tag/1.6.0) for application-level changes, bug fixes, and new features included in this version.

**If you HAVE overridden image tags:**

Your explicit overrides will continue to take precedence. The `appVersion` change will not affect your deployment.

**Example of explicit override:**

```yaml
# values.yaml
manager:
  image:
    tag: "1.5.0"  # This will remain 1.5.0 after upgrade

worker:
  image:
    tag: "1.5.0"  # This will remain 1.5.0 after upgrade
```

> **Note:** If you maintain custom image tags, ensure they are compatible with chart version 1.2.1. The chart does not validate image tag compatibility.

> **Important:** The migrations job will run with the new image tag during upgrade. If you have overridden `manager.image.tag` and `worker.image.tag` but not `migrations.image.tag`, the migrations job will use version `1.6.0` while your application pods remain on the older version. To maintain version consistency, override all three image tags explicitly.

**Migration steps:**

1. **Check your current image tag overrides:**

```bash
helm get values br-sta -n br-sta -o yaml | grep -A 2 'image:'
```

2. **If no overrides are present**, the upgrade will automatically deploy version `1.6.0`. No action required.

3. **If overrides are present and you want to adopt the new default**, remove the explicit `tag` fields from your `values.yaml`:

```yaml
# Before: explicit override
manager:
  image:
    tag: "1.5.0"

# After: use chart default (1.6.0)
manager:
  image: {}
```

4. **If overrides are present and you want to keep your current version**, no action required. Your overrides will continue to work.

## Preview changes before upgrading

```bash
helm diff upgrade br-sta oci://ghcr.io/lerianstudio/br-sta-helm -n br-sta --version 1.2.1
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade br-sta oci://ghcr.io/lerianstudio/br-sta-helm -n br-sta --version 1.2.1
```
