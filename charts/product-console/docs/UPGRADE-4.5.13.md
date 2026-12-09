# Helm Upgrade from v4.5.12 to v4.5.13

## Topics

- **[Overview](#overview)**
- **[Application Version Update](#application-version-update)**
- **[Migration Steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This is a patch release that updates the product-console application from version 3.11.0 to 3.12.0. No Helm chart configuration changes are required.

| Field | v4.5.12 | v4.5.13 |
|-------|---------|---------|
| Chart version | `4.5.12` | `4.5.13` |
| App version | `3.11.0` | `3.12.0` |
| Image tag (default) | `3.11.0` | `3.12.0` |

## Application Version Update

The default container image tag has been updated to match the new application version.

| Setting | v4.5.12 | v4.5.13 |
|---------|---------|---------|
| `image.tag` | `"3.11.0"` | `"3.12.0"` |
| `appVersion` | `"3.11.0"` | `"3.12.0"` |

The upgrade will pull the new image version and perform a rolling update of the deployment. If you have explicitly set `image.tag` in your `values.yaml` or via `--set`, you should update it to `"3.12.0"` or remove the override to use the chart default.

**Example override (if needed):**

```yaml
image:
  tag: "3.12.0"
```

> **Note:** If you are using a custom image tag or a different registry, ensure the `3.12.0` image is available before upgrading.

## Migration Steps

This upgrade requires no configuration changes. The Helm upgrade will update the image tag and trigger a rolling restart of the deployment.

**Recommended upgrade process:**

1. Review the changes using the helm-diff plugin (see [Preview changes before upgrading](#preview-changes-before-upgrading)).
2. Ensure the `3.12.0` application image is available in your configured registry.
3. Run the upgrade command during a maintenance window.
4. Verify all pods are running with the new image version:

```bash
kubectl get pods -n product-console -o jsonpath='{range .items[*]}{.metadata.name}{"\t"}{.spec.containers[0].image}{"\n"}{end}'
```

5. Check service logs for any startup issues:

```bash
kubectl logs -n product-console -l app.kubernetes.io/name=product-console --tail=50
```

> **Note:** The upgrade triggers a rolling restart of the `product-console` deployment. Existing connections may be briefly interrupted during the pod rollover.

## Preview changes before upgrading

```bash
helm diff upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm -n product-console --version 4.5.13
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm -n product-console --version 4.5.13
```
