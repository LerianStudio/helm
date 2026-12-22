# Helm Upgrade from v4.5.28 to v4.5.29

## Topics

- **[Overview](#overview)**
- **[Application Version Update](#application-version-update)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This is a patch release that updates the application version from `3.25.0` to `3.25.1`. No configuration changes, breaking changes, or template modifications are included in this release.

| Field | v4.5.28 | v4.5.29 |
|-------|---------|---------|
| Chart version | `4.5.28` | `4.5.29` |
| App version | `3.25.0` | `3.25.1` |
| Image tag (default) | `3.25.0` | `3.25.1` |

## Application Version Update

The default container image tag has been updated to match the new application version.

| Setting | v4.5.28 | v4.5.29 |
|---------|---------|---------|
| `image.tag` | `"3.25.0"` | `"3.25.1"` |
| `appVersion` | `"3.25.0"` | `"3.25.1"` |

**Impact:**

- The upgrade will trigger a rolling restart of the `product-console` deployment with the new image version
- No configuration changes are required
- All existing `values.yaml` overrides remain compatible

> **Note:** If you have explicitly set `image.tag` in your `values.yaml` or via `--set`, that override will continue to take precedence over the new default.

## Preview changes before upgrading

```bash
helm diff upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm -n product-console --version 4.5.29
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm -n product-console --version 4.5.29
```
