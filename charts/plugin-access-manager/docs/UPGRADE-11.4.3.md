# Helm Upgrade from v11.4.2 to v11.4.3

# Topics

- **[Updates](#updates)**
  - [1. Caradhras Image Version Update](#1-caradhras-image-version-update)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

# Updates

### 1. Caradhras Image Version Update

This release updates the Caradhras component from version 2.7.0 to 2.8.0. This is a patch release that includes bug fixes and minor improvements to the Caradhras service.

**What changed:**

The default container image tag for the Caradhras component has been updated:

| Setting | v11.4.2 | v11.4.3 |
|---------|---------|---------|
| `caradhras.image.tag` | `"2.7.0"` | `"2.8.0"` |

**Before (v11.4.2):**

```yaml
caradhras:
  image:
    repository: ghcr.io/lerianstudio/caradhras
    pullPolicy: Always
    tag: "2.7.0"
```

**After (v11.4.3):**

```yaml
caradhras:
  image:
    repository: ghcr.io/lerianstudio/caradhras
    pullPolicy: Always
    tag: "2.8.0"
```

**Why this matters:**

- **Bug fixes**: Version 2.8.0 includes fixes and improvements from the Caradhras upstream project
- **Automatic rollout**: The upgrade will trigger a rolling update of the Caradhras deployment pods
- **Backward compatible**: This is a minor version update that maintains API compatibility

**Operational impact:**

- **New installations**: Will deploy Caradhras 2.8.0 by default
- **Upgrades from v11.4.2**: The Caradhras deployment will perform a rolling update to the new image version
- **Custom image tags**: If you have explicitly set `caradhras.image.tag` in your values, your override will be preserved and the chart will continue using your specified version

**Default behavior:**

No action is required. The upgrade will automatically pull and deploy the new Caradhras 2.8.0 image. The rolling update strategy ensures zero downtime during the upgrade.

**Custom image tag:**

If you need to continue using Caradhras 2.7.0 or pin to a specific version, override the tag in your values:

```yaml
caradhras:
  image:
    tag: "2.7.0"
```

> **Note:** The chart uses `pullPolicy: Always` by default, which means Kubernetes will always pull the image to verify it has the latest version with that tag. Ensure your image registry is accessible during the upgrade.

**Rollback:**

If you need to rollback to the previous version after upgrading:

```bash
helm rollback plugin-access-manager -n midaz-plugins
```

This will revert the Caradhras image to version 2.7.0 and trigger another rolling update.

## Preview changes before upgrading

```bash
helm diff upgrade plugin-access-manager oci://registry-1.docker.io/lerianstudio/plugin-access-manager -n midaz-plugins --version 11.4.3
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade plugin-access-manager oci://registry-1.docker.io/lerianstudio/plugin-access-manager -n midaz-plugins --version 11.4.3
```
