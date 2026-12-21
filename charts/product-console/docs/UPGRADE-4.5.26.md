# Helm Upgrade from v4.5.25 to v4.5.26

## Topics

- **[Overview](#overview)**
- **[Changes](#changes)**
  - [1. Application version upgrade to 3.23.0](#1-application-version-upgrade-to-3230)
- **[Migration Steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This is a patch release that upgrades the product-console application from version 3.22.0 to 3.23.0. No configuration changes or breaking changes are introduced.

| Field | v4.5.25 | v4.5.26 |
|-------|--------|---------|
| Chart version | `4.5.25` | `4.5.26` |
| App version | `3.22.0` | `3.23.0` |
| Image tag | `3.22.0` | `3.23.0` |

## Changes

### 1. Application version upgrade to 3.23.0

The product-console application has been upgraded from version 3.22.0 to 3.23.0. The image tag is automatically updated to match the new appVersion.

| Setting | v4.5.25 | v4.5.26 |
|---------|---------|---------|
| `appVersion` | `"3.22.0"` | `"3.23.0"` |
| `image.tag` | `"3.22.0"` | `"3.23.0"` |

**Impact:**

No configuration changes are required for this upgrade. The new application version will be deployed automatically during the Helm upgrade.

## Migration Steps

This upgrade requires no configuration changes. Follow these steps to upgrade:

1. Preview the changes using the helm-diff plugin (see [Preview changes before upgrading](#preview-changes-before-upgrading)).

2. Run the upgrade command during a maintenance window.

3. Verify the deployment is healthy:

```bash
kubectl rollout status deployment/product-console -n product-console
kubectl get pods -n product-console -l app.kubernetes.io/name=product-console
```

4. Confirm the new image version is running:

```bash
kubectl get deployment product-console -n product-console -o jsonpath='{.spec.template.spec.containers[0].image}'
```

> **Note:** This upgrade only changes the application image version. All existing configuration and customizations will be preserved.

## Preview changes before upgrading

```bash
helm diff upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm -n product-console --version 4.5.26
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm -n product-console --version 4.5.26
```
