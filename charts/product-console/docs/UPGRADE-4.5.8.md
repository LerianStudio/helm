# Helm Upgrade from v4.5.7 to v4.5.8

## Topics

- **[Overview](#overview)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This is a patch release that increments the chart version from `4.5.7` to `4.5.8`. No changes were made to the application version, values, templates, or any other chart files. This release exists solely to bump the chart version number.

| Field | v4.5.7 | v4.5.8 |
|-------|--------|--------|
| Chart version | `4.5.7` | `4.5.8` |
| App version | `3.8.0` | `3.8.0` |

**Impact:**

- No configuration changes are required
- No template changes will be applied
- No pod restarts will occur
- The upgrade will only update the chart metadata in your Helm release

> **Note:** This upgrade is a no-op from an operational perspective. All deployed resources will remain unchanged.

## Preview changes before upgrading

```bash
helm diff upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm -n product-console --version 4.5.8
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm -n product-console --version 4.5.8
```
