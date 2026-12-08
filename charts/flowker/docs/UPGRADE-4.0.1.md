# Helm Upgrade from v4.0.0 to v4.0.1

## Topics

- **[Application Version Update](#application-version-update)**
- **[Values Formatting Changes](#values-formatting-changes)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Application Version Update

This patch release updates the bundled Flowker application from **1.7.0** to **1.9.0**.

| Setting | v4.0.0 | v4.0.1 |
|---------|--------|--------|
| `appVersion` | 1.7.0 | 1.9.0 |
| `flowker.image.tag` | 1.7.0 | 1.9.0 |

### What changed

The default container image tag has been updated to align with the new application version. This is a minor version bump of the Flowker application itself (1.7.0 → 1.9.0), packaged as a patch release of the Helm chart.

### Why it matters

- **Application features and fixes**: The new image includes two minor releases worth of application-level changes, bug fixes, and potential new features
- **Compatibility**: The chart continues to enforce the minimum image version of 1.7.0-beta.50 (the first image serving the health port 8099)
- **Worker binary**: The `/worker` entrypoint bundled in the same image is also updated to 1.9.0

### Migration steps

**If you are using the default image tag** (not overriding `flowker.image.tag` in your values):

The upgrade will automatically pull and deploy the new 1.9.0 image. No action required.

**If you have pinned a specific image tag** in your values:

1. Review your current override:

```yaml
flowker:
  image:
    tag: "1.7.0"  # or another pinned version
```

2. Decide whether to adopt the new default or continue pinning:

   - **Option A**: Remove the override to adopt 1.9.0 (recommended for most operators)
   - **Option B**: Update your pin to 1.9.0 explicitly
   - **Option C**: Keep your existing pin (ensure it is >= 1.7.0-beta.50)

3. If adopting the new version, update your values:

```yaml
flowker:
  image:
    tag: "1.9.0"
```

> **Note:** The worker Deployment inherits the API image by default. If you have overridden `worker.image.repository` or `worker.image.tag`, ensure those are also updated to a compatible version.

## Values Formatting Changes

This release includes cosmetic whitespace cleanup in `values.yaml`. **No functional changes** were made to configuration keys, defaults, or behavior.

### What changed

- Removed extraneous blank lines between configuration blocks
- Standardized indentation for comments (e.g., `# fsGroup: 2000` comment alignment)
- No keys were added, removed, or had their default values changed

### Why it matters

These changes improve the readability and maintainability of the values file but have **zero operational impact**. Your existing values overrides will continue to work without modification.

### Migration steps

**No action required.** Your existing `values.yaml` overrides are fully compatible.

If you maintain a custom values file derived from the chart's `values.yaml`, you may optionally apply the same whitespace cleanup for consistency, but this is purely cosmetic.

## Preview changes before upgrading

```bash
helm diff upgrade flowker oci://ghcr.io/lerianstudio/flowker-helm -n flowker --version 4.0.1
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade flowker oci://ghcr.io/lerianstudio/flowker-helm -n flowker --version 4.0.1
```
