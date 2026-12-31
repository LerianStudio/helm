# Helm Upgrade from v1.8.2 to v1.8.3

## Table of Contents

- **[Overview](#overview)**
- **[Documentation Changes](#documentation-changes)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

Chart 1.8.3 is a documentation-only patch release that corrects the `imagePullSecrets` comment in `values.yaml`. No application version, template, or configuration changes are included.

| Setting | v1.8.2 | v1.8.3 |
|---------|--------|--------|
| Chart version | `1.8.2` | `1.8.3` |
| Application version | (unchanged) | (unchanged) |
| Templates | (unchanged) | (unchanged) |
| Configuration schema | (unchanged) | (unchanged) |

**Backward compatibility.** This release is fully backward compatible. The rendered manifests differ only in the `helm.sh/chart` label value (`br-sisbajud-1.8.3` instead of `br-sisbajud-1.8.2`). No pod restart is triggered unless other configuration changes are made during the upgrade.

## Documentation Changes

The `imagePullSecrets` comment in `values.yaml` has been corrected to reflect that the `ghcr.io/lerianstudio/br-sisbajud*` images are **not public**. Operators must provide a valid pull secret with read access to these images.

**Before (v1.8.2):**

```yaml
# -- Pull secrets for the app + migrations/bucket pods. The
# ghcr.io/lerianstudio/br-sisbajud* images are public, so none is needed; set one
# only to pull from a private mirror/registry (e.g. [{name: my-registry}]).
imagePullSecrets: []
```

**After (v1.8.3):**

```yaml
# -- Pull secrets for the app + migrations/bucket pods. The
# ghcr.io/lerianstudio/br-sisbajud* images are not public: ask Lerian for read
# access and name a ghcr.io pull secret here (e.g. [{name: ghcr-pull}]).
imagePullSecrets: []
```

> **Important:** If your current installation relies on the images being public, verify that your `imagePullSecrets` configuration includes a valid secret with read access to `ghcr.io/lerianstudio/br-sisbajud*`. Without a valid pull secret, pods will remain in `ImagePullBackOff` state.

### Action Required

If you have not already configured `imagePullSecrets`, add a valid pull secret to your values file:

```yaml
imagePullSecrets:
  - name: ghcr-pull
```

The secret must exist in the namespace where the chart is deployed and must have a token with the `read:packages` scope for the `ghcr.io/lerianstudio` organization. See the [Install](../README.md#install) section of the README for instructions on creating the secret.

## Preview changes before upgrading

```bash
helm diff upgrade br-sisbajud oci://ghcr.io/lerianstudio/br-sisbajud-helm -n br-sisbajud --version 1.8.3
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade br-sisbajud oci://ghcr.io/lerianstudio/br-sisbajud-helm -n br-sisbajud --version 1.8.3
```
