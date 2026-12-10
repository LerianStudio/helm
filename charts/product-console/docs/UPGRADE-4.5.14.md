# Helm Upgrade from v4.5.13 to v4.5.14

## Topics

- **[Overview](#overview)**
- **[Features](#features)**
  - [1. Application version updated to 3.13.0](#1-application-version-updated-to-3130)
- **[Configuration Changes](#configuration-changes)**
- **[Migration Steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This is a patch release that updates the product-console application from version 3.12.0 to 3.13.0. The chart version is bumped from 4.5.13 to 4.5.14. No breaking changes or configuration modifications are required.

| Field | v4.5.13 | v4.5.14 |
|-------|---------|---------|
| Chart version | `4.5.13` | `4.5.14` |
| App version | `3.12.0` | `3.13.0` |
| Image tag (default) | `3.12.0` | `3.13.0` |

## Features

### 1. Application version updated to 3.13.0

The product-console application has been updated from version 3.12.0 to 3.13.0. This minor version increment may contain bug fixes, performance improvements, and new features from the upstream application.

**Image tag change:**

| Setting | v4.5.13 | v4.5.14 |
|---------|---------|---------|
| `image.tag` | `"3.12.0"` | `"3.13.0"` |
| `appVersion` | `"3.12.0"` | `"3.13.0"` |

The default image tag is automatically set to match the `appVersion` field in Chart.yaml. If you have explicitly overridden `image.tag` in your values, you may want to update it to use the new version:

```yaml
image:
  tag: "3.13.0"
```

> **Note:** If you have pinned `image.tag` to `3.12.0` in your values file, the upgrade will not automatically update the running application version. Remove the explicit tag override to use the chart's default, or update it manually to `3.13.0`.

## Configuration Changes

No configuration keys were added, removed, or renamed in this release. All existing values remain compatible.

| Setting | v4.5.13 | v4.5.14 | Notes |
|---------|---------|---------|-------|
| `image.tag` | `"3.12.0"` | `"3.13.0"` | Default value updated; override preserved if set |

## Migration Steps

This upgrade requires no mandatory configuration changes. The Helm upgrade will update the deployment with the new image version and trigger a rolling restart.

**Recommended upgrade process:**

1. Review the changes using the helm-diff plugin (see [Preview changes before upgrading](#preview-changes-before-upgrading)).

2. Check the product-console application release notes for version 3.13.0 to understand new features, bug fixes, or behavioral changes that may affect your deployment.

3. Run the upgrade command during a maintenance window.

4. Verify all pods are running with the new image version:

```bash
kubectl get pods -n product-console -o jsonpath='{range .items[*]}{.metadata.name}{"\t"}{.spec.containers[0].image}{"\n"}{end}'
```

5. Check service logs for any startup issues or errors:

```bash
kubectl logs -n product-console -l app.kubernetes.io/name=product-console --tail=100
```

6. Validate application functionality by accessing the product-console service and testing critical workflows.

> **Important:** The upgrade triggers a rolling restart of the product-console deployment. Ensure your deployment has appropriate replica counts and PodDisruptionBudgets configured to maintain availability during the rollout.

## Preview changes before upgrading

```bash
helm diff upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm -n product-console --version 4.5.14
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm -n product-console --version 4.5.14
```
