# Helm Upgrade from v3.4.8 to v3.4.9

## Topics

- **[Overview](#overview)**
- **[Changes](#changes)**
  - [1. Application Version Update](#1-application-version-update)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

Version 3.4.9 is a patch release that updates the application version from 3.11.9 to 3.12.1. The default container image tag has been updated accordingly. No configuration changes are required, and no migration steps are needed before or after the upgrade.

## Changes

### 1. Application Version Update

**What changed:**  
The default container image tag has been updated to align with the new application version.

| Setting | v3.4.8 | v3.4.9 |
|---------|--------|--------|
| `appVersion` (Chart.yaml) | `3.11.9` | `3.12.1` |
| `bankTransfer.image.tag` | `3.11.9` | `3.12.1` |

**Why it matters:**  
The application container will be updated to version 3.12.1, which includes bug fixes and improvements from the upstream application.

**Operational impact:**  
- The bank-transfer deployment will perform a rolling update to the new image version
- If you have explicitly set `bankTransfer.image.tag` in your values, that override will continue to be respected

**Migration required:**  
No — the chart automatically uses the new default image tag. If you have overridden `bankTransfer.image.tag` in your values and want to use the new default, remove the override:

```yaml
# Remove this override to use the chart's new default (3.12.1)
bankTransfer:
  image:
    tag: "3.11.9"  # Delete this line to use 3.12.1
```

## Preview changes before upgrading

```bash
helm diff upgrade plugin-br-bank-transfer oci://registry-1.docker.io/lerianstudio/plugin-br-bank-transfer-helm -n midaz-plugins --version 3.4.9
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade plugin-br-bank-transfer oci://registry-1.docker.io/lerianstudio/plugin-br-bank-transfer-helm -n midaz-plugins --version 3.4.9
```
