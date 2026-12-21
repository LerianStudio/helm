# Helm Upgrade from v4.5.26 to v4.5.27

## Topics

- **[Overview](#overview)**
- **[Application Version Update](#application-version-update)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This is a patch release that updates the application version from `3.23.0` to `3.24.0`. No configuration changes, breaking changes, or template modifications are included in this release.

| Field | v4.5.26 | v4.5.27 |
|-------|---------|---------|
| Chart version | `4.5.26` | `4.5.27` |
| App version | `3.23.0` | `3.24.0` |
| Image tag (default) | `3.23.0` | `3.24.0` |

## Application Version Update

The default container image tag has been updated to match the new application version.

| Setting | v4.5.26 | v4.5.27 |
|---------|---------|---------|
| `image.tag` | `"3.23.0"` | `"3.24.0"` |
| `appVersion` | `"3.23.0"` | `"3.24.0"` |

**Impact:**

- The upgrade will trigger a rolling restart of the `product-console` deployment with the new image version
- No configuration changes are required
- All existing `values.yaml` overrides remain compatible

> **Note:** If you have explicitly set `image.tag` in your `values.yaml` or via `--set`, that override will continue to take precedence over the new default.

## Preview changes before upgrading

```bash
helm diff upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm -n product-console --version 4.5.27
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm -n product-console --version 4.5.27
```
