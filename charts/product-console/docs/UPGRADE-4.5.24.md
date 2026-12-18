# Helm Upgrade from v4.5.23 to v4.5.24

## Topics

- **[Overview](#overview)**
- **[Application Version Update](#application-version-update)**
- **[Configuration Changes](#configuration-changes)**
- **[Migration Steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This is a patch release that updates the product-console application from version 3.20.0 to 3.21.0. The chart version increments from 4.5.23 to 4.5.24. No breaking changes or configuration modifications are introduced.

| Field | v4.5.23 | v4.5.24 |
|-------|---------|---------|
| Chart version | `4.5.23` | `4.5.24` |
| App version | `3.20.0` | `3.21.0` |
| Image tag (default) | `3.20.0` | `3.21.0` |

## Application Version Update

The application version has been updated from `3.20.0` to `3.21.0`. This is reflected in both the `appVersion` field in `Chart.yaml` and the default `image.tag` value in `values.yaml`.

| Setting | v4.5.23 | v4.5.24 |
|---------|---------|---------|
| `appVersion` | `3.20.0` | `3.21.0` |
| `image.tag` | `3.20.0` | `3.21.0` |

The new image tag will be automatically applied during the upgrade unless you have explicitly overridden `image.tag` in your values file or via `--set` flags.

> **Note:** If you have pinned `image.tag` to a specific version in your values file, you will need to update it manually to `3.21.0` to receive the application update.

## Configuration Changes

No configuration keys were added, removed, or modified in this release. All existing `values.yaml` settings remain unchanged and compatible.

## Migration Steps

This upgrade requires no configuration changes or manual intervention. The Helm upgrade will automatically:

1. Update the deployment to use the new image tag `3.21.0`
2. Trigger a rolling restart of the product-console pods

**Recommended upgrade process:**

1. Review the changes using the helm-diff plugin (see [Preview changes before upgrading](#preview-changes-before-upgrading)).

2. Run the upgrade command during a maintenance window (if required by your change management policy).

3. Verify all pods are running with the new image version:

```bash
kubectl get pods -n product-console -l app.kubernetes.io/name=product-console -o jsonpath='{range .items[*]}{.metadata.name}{"\t"}{.spec.containers[0].image}{"\n"}{end}'
```

4. Check service logs for any startup issues:

```bash
kubectl logs -n product-console -l app.kubernetes.io/name=product-console --tail=50
```

> **Note:** The upgrade triggers a rolling restart of the product-console deployment. Existing configuration and environment variables are preserved.

## Preview changes before upgrading

```bash
helm diff upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm -n product-console --version 4.5.24
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm -n product-console --version 4.5.24
```
