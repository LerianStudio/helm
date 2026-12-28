# Helm Upgrade from v4.5.30 to v4.5.31

## Topics

- **[Overview](#overview)**
- **[Application Version Update](#application-version-update)**
  - [1. Application version updated to 3.30.0](#1-application-version-updated-to-3300)
- **[Migration Steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This is a patch release that updates the product-console application from version 3.27.0 to 3.30.0. The chart version is incremented to reflect the new application version. No configuration changes, template modifications, or operator action is required.

| Field | v4.5.30 | v4.5.31 |
|-------|---------|---------|
| Chart version | `4.5.30` | `4.5.31` |
| App version | `3.27.0` | `3.30.0` |
| Image tag (default) | `3.27.0` | `3.30.0` |

## Application Version Update

### 1. Application version updated to 3.30.0

The default container image tag has been updated to `3.30.0`, which includes bug fixes and improvements from the upstream application.

| Setting | v4.5.30 | v4.5.31 |
|---------|---------|---------|
| `appVersion` | `3.27.0` | `3.30.0` |
| `image.tag` | `3.27.0` | `3.30.0` |

**What changed:**

The default container image tag in `values.yaml` has been updated from `3.27.0` to `3.30.0`. This change is reflected in both the `appVersion` field in `Chart.yaml` and the `image.tag` field in `values.yaml`.

**Before (v4.5.30):**

```yaml
image:
  repository: lerianstudio/product-console
  pullPolicy: IfNotPresent
  tag: "3.27.0"
```

**After (v4.5.31):**

```yaml
image:
  repository: lerianstudio/product-console
  pullPolicy: IfNotPresent
  tag: "3.30.0"
```

**Impact:**

- The Helm upgrade will update the Deployment to use the new image tag
- Kubernetes will perform a rolling update of the product-console pods
- If you have explicitly set `image.tag` in your values overrides, your override will continue to take precedence and the upgrade will use your specified tag instead of `3.30.0`

> **Note:** Review the product-console application release notes for version 3.30.0 to understand what application-level changes, features, or fixes are included in this update.

## Migration Steps

This upgrade requires no configuration changes or operator action. The Helm upgrade will update the Deployment with the new image tag and Kubernetes will perform a standard rolling update.

**Recommended upgrade process:**

1. Review the changes using the helm-diff plugin (see [Preview changes before upgrading](#preview-changes-before-upgrading)).
2. Run the upgrade command.
3. Monitor the pod rollout to confirm the new version deploys successfully:

```bash
kubectl rollout status deployment/product-console -n product-console
```

4. Verify the new image version is running:

```bash
kubectl get pods -n product-console -l app.kubernetes.io/name=product-console -o jsonpath='{.items[*].spec.containers[*].image}'
```

## Preview changes before upgrading

```bash
helm diff upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm -n product-console --version 4.5.31
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm -n product-console --version 4.5.31
```
