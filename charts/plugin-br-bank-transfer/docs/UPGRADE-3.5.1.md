# Helm Upgrade from v3.5.0 to v3.5.1

## Topics

- **[Overview](#overview)**
- **[Application Version Update](#application-version-update)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

Version 3.5.1 is a patch release that updates the application from version `3.12.1` to `3.13.1`. This upgrade contains no configuration changes, no template modifications, and no breaking changes. The release updates the application image to the latest patch version.

## Application Version Update

**What changed:**  
The chart now deploys the `3.13.1` application image instead of the `3.12.1` version.

| Setting | v3.5.0 | v3.5.1 |
|---------|--------|--------|
| `appVersion` (Chart.yaml) | `3.12.1` | `3.13.1` |
| `bankTransfer.image.tag` | `3.12.1` | `3.13.1` |

**Why it matters:**  
The `3.13.1` release contains bug fixes or improvements over `3.12.1`. This upgrade ensures you are running the latest patch version of the application with any fixes made since the previous release.

**Migration required:**  
No — the upgrade is automatic when you deploy chart version 3.5.1. The application container will be updated to the new image tag during the rolling update.

> **Note:** If you have explicitly overridden `bankTransfer.image.tag` in your values file to pin to `3.12.1`, remove that override to adopt the new default, or update it to `3.13.1`.

## Preview changes before upgrading

```bash
helm diff upgrade plugin-br-bank-transfer oci://registry-1.docker.io/lerianstudio/plugin-br-bank-transfer-helm -n midaz-plugins --version 3.5.1
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade plugin-br-bank-transfer oci://registry-1.docker.io/lerianstudio/plugin-br-bank-transfer-helm -n midaz-plugins --version 3.5.1
```
