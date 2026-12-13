# Helm Upgrade from v3.4.1 to v3.4.2

## Topics

- **[Overview](#overview)**
- **[Application Version Update](#application-version-update)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

Version 3.4.2 is a patch release that updates the application version from 3.9.0 to 3.10.0. This release contains no configuration changes, no template modifications, and no breaking changes. The upgrade only updates the container image tag to match the new application version.

## Application Version Update

**What changed:**  
The application version (`appVersion`) and default container image tag have been updated to 3.10.0.

| Setting | v3.4.1 | v3.4.2 |
|---------|--------|--------|
| `appVersion` | `3.9.0` | `3.10.0` |
| `bankTransfer.image.tag` | `3.9.0` | `3.10.0` |

**Why it matters:**  
The new application version includes bug fixes, performance improvements, or new features in the bank-transfer application itself. The chart automatically uses the new image tag unless you have explicitly overridden `bankTransfer.image.tag` in your values.

**Operational impact:**  
- The deployment will pull the new container image (`3.10.0`) during the upgrade
- If you have overridden `bankTransfer.image.tag` in your values file, you may want to update it to `3.10.0` or remove the override to use the chart default
- No configuration changes are required — the new image is a drop-in replacement

**Migration required:**  
No — the upgrade is automatic. If you have pinned the image tag in your values, review whether you want to adopt the new default:

```yaml
bankTransfer:
  image:
    tag: "3.10.0"  # Optional: explicitly set to new version, or omit to use chart default
```

## Preview changes before upgrading

```bash
helm diff upgrade plugin-br-bank-transfer oci://registry-1.docker.io/lerianstudio/plugin-br-bank-transfer-helm -n midaz-plugins --version 3.4.2
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade plugin-br-bank-transfer oci://registry-1.docker.io/lerianstudio/plugin-br-bank-transfer-helm -n midaz-plugins --version 3.4.2
```
