# Helm Upgrade from v4.5.6 to v4.5.7

## Topics

- **[Overview](#overview)**
- **[Application Version Update](#application-version-update)**
- **[Migration Steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This is a patch release that updates the application version from `3.6.0` to `3.8.0`. No configuration changes, breaking changes, or template modifications are included in this release.

| Field | v4.5.6 | v4.5.7 |
|-------|--------|--------|
| Chart version | `4.5.6` | `4.5.7` |
| App version | `3.6.0` | `3.8.0` |
| Image tag (default) | `3.6.0` | `3.8.0` |

## Application Version Update

The default container image tag has been updated to align with the new application version.

| Setting | v4.5.6 | v4.5.7 |
|---------|--------|--------|
| `image.tag` | `"3.6.0"` | `"3.8.0"` |
| `appVersion` | `"3.6.0"` | `"3.8.0"` |

**Impact:**

- The upgrade will pull and deploy the `3.8.0` image of product-console
- A rolling restart of the deployment will occur
- No values.yaml changes are required unless you have explicitly pinned `image.tag` to `3.6.0`

> **Note:** If you have overridden `image.tag` in your values.yaml to a specific version, review whether you want to keep that override or adopt the new default `3.8.0`.

## Migration Steps

This upgrade requires no configuration changes. The Helm upgrade will update the image tag and roll the deployment.

**Recommended upgrade process:**

1. Review the changes using the helm-diff plugin (see [Preview changes before upgrading](#preview-changes-before-upgrading)).

2. Verify that the `3.8.0` image is available in your container registry:

```bash
docker pull <your-registry>/product-console:3.8.0
```

3. Run the upgrade command during a maintenance window.

4. Verify all pods are running with the new image version:

```bash
kubectl get pods -n product-console -o jsonpath='{.items[*].spec.containers[*].image}'
```

5. Check service logs for any startup issues:

```bash
kubectl logs -n product-console -l app.kubernetes.io/name=product-console --tail=50
```

> **Important:** If you have pinned `image.tag` in your values.yaml, the upgrade will respect your override. To adopt the new version, either remove the override or explicitly set it to `"3.8.0"`.

## Preview changes before upgrading

```bash
helm diff upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm -n product-console --version 4.5.7
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm -n product-console --version 4.5.7
```
