# Helm Upgrade from v4.5.8 to v4.5.9

## Topics

- **[Overview](#overview)**
- **[Application Version Update](#application-version-update)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This is a patch release that updates the application version from `3.8.0` to `3.9.0`. No configuration changes, breaking changes, or new features are introduced at the chart level.

| Field | v4.5.8 | v4.5.9 |
|-------|--------|--------|
| Chart version | `4.5.8` | `4.5.9` |
| App version | `3.8.0` | `3.9.0` |
| Image tag (default) | `3.8.0` | `3.9.0` |

## Application Version Update

The default container image tag has been updated to `3.9.0`. This change affects the `image.tag` value in `values.yaml`.

| Setting | v4.5.8 | v4.5.9 |
|---------|--------|--------|
| `image.tag` | `"3.8.0"` | `"3.9.0"` |

**Impact:**

- The upgrade will trigger a rolling restart of the `product-console` deployment with the new image version
- If you have explicitly set `image.tag` in your values override file, your custom tag will continue to be used
- If you rely on the default tag (by omitting `image.tag` or setting it to `""`), the deployment will automatically pull version `3.9.0`

> **Note:** Review the application release notes for version `3.9.0` to understand what changes are included in the new image. This chart upgrade does not modify any Kubernetes resource configurations, environment variables, or probe settings.

**No action required** unless you need to:

- Pin to the previous version `3.8.0` temporarily
- Verify application-level changes before upgrading

To temporarily stay on version `3.8.0`:

```yaml
image:
  tag: "3.8.0"
```

## Preview changes before upgrading

```bash
helm diff upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm -n product-console --version 4.5.9
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm -n product-console --version 4.5.9
```
