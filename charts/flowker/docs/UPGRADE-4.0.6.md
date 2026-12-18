# Helm Upgrade from v4.0.5 to v4.0.6

## Topics

- **[Application Version Update](#application-version-update)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Application Version Update

This patch release updates the bundled Flowker application from **1.12.0** to **1.12.1**.

| Setting | v4.0.5 | v4.0.6 |
|---------|--------|--------|
| `appVersion` | 1.12.0 | 1.12.1 |
| `flowker.image.tag` | 1.12.0 | 1.12.1 |

### What changed

The default container image tag has been updated to align with the new application version. This is a patch version bump of the Flowker application itself (1.12.0 → 1.12.1), packaged as a patch release of the Helm chart.

### Why it matters

- **Application fixes**: The new image includes a patch release worth of application-level bug fixes and stability improvements
- **Compatibility**: The chart continues to enforce the minimum image version of 1.7.0-beta.50 (the first image serving the health port 8099)
- **Worker binary**: The `/worker` entrypoint bundled in the same image is also updated to 1.12.1

### Migration steps

**If you are using the default image tag** (not overriding `flowker.image.tag` in your values):

The upgrade will automatically pull and deploy the new 1.12.1 image. No action required.

**If you have pinned a specific image tag** in your values:

1. Review your current override:

```yaml
flowker:
  image:
    tag: "1.12.0"  # or another pinned version
```

2. Decide whether to adopt the new default or continue pinning:

   - **Option A**: Remove the override to adopt 1.12.1 (recommended for most operators)
   - **Option B**: Update your pin to 1.12.1 explicitly
   - **Option C**: Keep your existing pin (ensure it is >= 1.7.0-beta.50)

3. If adopting the new version, update your values:

```yaml
flowker:
  image:
    tag: "1.12.1"
```

> **Note:** The worker Deployment inherits the API image by default. If you have overridden `worker.image.repository` or `worker.image.tag`, ensure those are also updated to a compatible version.

## Preview changes before upgrading

```bash
helm diff upgrade flowker oci://ghcr.io/lerianstudio/flowker-helm -n flowker --version 4.0.6
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade flowker oci://ghcr.io/lerianstudio/flowker-helm -n flowker --version 4.0.6
```
