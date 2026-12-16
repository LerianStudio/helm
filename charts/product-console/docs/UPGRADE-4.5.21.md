# Helm Upgrade from v4.5.20 to v4.5.21

## Topics

- **[Overview](#overview)**
- **[Fixes](#fixes)**
  - [1. Application version updated to 3.18.1](#1-application-version-updated-to-3181)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This is a patch release that updates the application version from 3.18.1 to 3.18.1. No configuration changes, breaking changes, or operator actions are required.

| Field | v4.5.20 | v4.5.21 |
|-------|---------|---------|
| Chart version | `4.5.20` | `4.5.21` |
| App version | `3.18.0` | `3.18.1` |
| Image tag (default) | `3.18.0` | `3.18.1` |

## Fixes

### 1. Application version updated to 3.18.1

The default container image tag has been updated to `3.18.1`, which includes bug fixes and improvements from the upstream application.

| Setting | v4.5.20 | v4.5.21 |
|---------|---------|---------|
| `appVersion` | `3.18.0` | `3.18.1` |
| `image.tag` | `3.18.0` | `3.18.1` |

**Impact:**

- The upgrade will trigger a rolling restart of the `product-console` deployment with the new image version
- No configuration changes are required
- If you have explicitly set `image.tag` in your `values.yaml`, you may want to update it to `3.18.1` or remove the override to use the chart default

**Example values override (optional):**

```yaml
image:
  tag: "3.18.1"
```

> **Note:** If you are using a custom image tag, this upgrade will not affect your deployment unless you update your values to use the new default tag.

## Preview changes before upgrading

```bash
helm diff upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm -n product-console --version 4.5.21
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm -n product-console --version 4.5.21
```
