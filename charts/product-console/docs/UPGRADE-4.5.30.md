# Helm Upgrade from v4.5.29 to v4.5.30

## Topics

- **[Overview](#overview)**
- **[Application Version Update](#application-version-update)**
- **[Migration Steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This is a patch release that upgrades the product-console application from version 3.25.1 to 3.27.0. No configuration changes or breaking changes are introduced.

| Field | v4.5.29 | v4.5.30 |
|-------|---------|---------|
| Chart version | `4.5.29` | `4.5.30` |
| App version | `3.25.1` | `3.27.0` |
| Image tag | `3.25.1` | `3.27.0` |

## Application Version Update

The product-console application has been upgraded from version 3.25.1 to 3.27.0. The default container image tag has been updated to match the new application version.

| Setting | v4.5.29 | v4.5.30 |
|---------|---------|---------|
| `appVersion` | `"3.25.1"` | `"3.27.0"` |
| `image.tag` | `"3.25.1"` | `"3.27.0"` |

**What changed:**

The chart now deploys `product-console:3.27.0` by default. If you have explicitly set `image.tag` in your values override file, you may want to update it to `3.27.0` or remove the override to use the chart default.

**Example override (if you want to pin the version explicitly):**

```yaml
image:
  tag: "3.27.0"
```

> **Note:** The chart defaults to a rolling update. Ensure your selected images are available in your configured registry before upgrading.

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
helm diff upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm -n product-console --version 4.5.30
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm -n product-console --version 4.5.30
```
