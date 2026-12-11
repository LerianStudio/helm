# Helm Upgrade from v4.5.14 to v4.5.15

## Topics

- **[Overview](#overview)**
- **[Application Version Update](#application-version-update)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This is a patch release that updates the application version from `3.13.0` to `3.14.0`. No configuration changes, breaking changes, or template modifications are included in this release.

| Field | v4.5.14 | v4.5.15 |
|-------|---------|---------|
| Chart version | `4.5.14` | `4.5.15` |
| App version | `3.13.0` | `3.14.0` |
| Image tag (default) | `3.13.0` | `3.14.0` |

## Application Version Update

The default container image tag has been updated to match the new application version.

| Setting | v4.5.14 | v4.5.15 |
|---------|---------|---------|
| `image.tag` | `"3.13.0"` | `"3.14.0"` |
| `appVersion` | `"3.13.0"` | `"3.14.0"` |

**Impact:**

- The upgrade will trigger a rolling restart of the `product-console` deployment with the new image version
- No configuration changes are required
- All existing `values.yaml` overrides remain compatible

> **Note:** If you have explicitly set `image.tag` in your `values.yaml` or via `--set`, that override will continue to take precedence over the new default.

## Preview changes before upgrading

```bash
helm diff upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm -n product-console --version 4.5.15
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm -n product-console --version 4.5.15
```
