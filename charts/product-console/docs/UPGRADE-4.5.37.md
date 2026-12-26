# Helm Upgrade from v4.5.36 to v4.5.37

## Topics

- **[Overview](#overview)**
- **[Application Version Update](#application-version-update)**
- **[Migration Steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This is a patch release that updates the application version from `3.33.0` to `3.34.0`. No configuration changes, breaking changes, or new features are introduced at the chart level.

| Field | v4.5.36 | v4.5.37 |
|-------|---------|---------|
| Chart version | `4.5.36` | `4.5.37` |
| App version | `3.33.0` | `3.34.0` |
| Image tag (default) | `3.33.0` | `3.34.0` |

## Application Version Update

The default container image tag has been updated to `3.34.0`. This change affects the `image.tag` field in `values.yaml`.

| Setting | v4.5.36 | v4.5.37 |
|---------|---------|---------|
| `image.tag` | `"3.33.0"` | `"3.34.0"` |

The upgrade will pull and deploy the new application image. Refer to the product-console application release notes for `3.34.0` to understand application-level changes, bug fixes, or new features included in this version.

> **Note:** If you have explicitly set `image.tag` in your `values.yaml` or via `--set`, your override will take precedence and the upgrade will not change the deployed image version.

## Migration Steps

This upgrade requires no configuration changes. The Helm upgrade will trigger a rolling restart of the deployment with the new image version.

**Recommended upgrade process:**

1. Review the changes using the helm-diff plugin (see [Preview changes before upgrading](#preview-changes-before-upgrading)).

2. Run the upgrade command during a maintenance window.

3. Verify all pods are running and healthy after the upgrade:

```bash
kubectl get pods -n product-console
```

4. Check service logs for any startup issues:

```bash
kubectl logs -n product-console -l app.kubernetes.io/name=product-console --tail=50
```

> **Important:** The upgrade triggers a rolling restart of the `product-console` deployment. Ensure your deployment strategy and replica count support zero-downtime upgrades if required.

## Preview changes before upgrading

```bash
helm diff upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm -n product-console --version 4.5.37
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm -n product-console --version 4.5.37
```
