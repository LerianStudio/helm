# Helm Upgrade from v4.5.18 to v4.5.19

## Topics

- **[Overview](#overview)**
- **[Application Version Update](#application-version-update)**
- **[Migration Steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This is a patch release that updates the application version from `3.16.0` to `3.17.0`. No configuration changes, breaking changes, or new features are introduced in the chart itself.

| Field | v4.5.18 | v4.5.19 |
|-------|---------|---------|
| Chart version | `4.5.18` | `4.5.19` |
| App version | `3.16.0` | `3.17.0` |
| Default image tag | `3.16.0` | `3.17.0` |

## Application Version Update

The default container image tag has been updated to match the new application version.

| Setting | v4.5.18 | v4.5.19 |
|---------|---------|---------|
| `image.tag` | `"3.16.0"` | `"3.17.0"` |
| `appVersion` | `"3.16.0"` | `"3.17.0"` |

**Impact:**

- The upgrade will trigger a rolling restart of the `product-console` deployment with the new image version
- All existing configuration values remain unchanged and compatible
- No values.yaml modifications are required unless you have explicitly pinned `image.tag` to a specific version

> **Note:** If you have overridden `image.tag` in your values.yaml or via `--set`, that override will continue to take precedence. Remove the override to use the new default `3.17.0` image.

## Migration Steps

This upgrade requires no configuration changes. The Helm upgrade will update the deployment with the new application version.

**Recommended upgrade process:**

1. Review the changes using the helm-diff plugin (see [Preview changes before upgrading](#preview-changes-before-upgrading)).

2. Run the upgrade command during a maintenance window.

3. Verify all pods are running with the new image version:

```bash
kubectl get pods -n product-console -l app.kubernetes.io/name=product-console -o jsonpath='{range .items[*]}{.metadata.name}{"\t"}{.spec.containers[0].image}{"\n"}{end}'
```

4. Check service logs for any startup issues:

```bash
kubectl logs -n product-console -l app.kubernetes.io/name=product-console --tail=50
```

5. Verify the deployment rollout completed successfully:

```bash
kubectl rollout status deployment/product-console -n product-console
```

> **Note:** The upgrade triggers a rolling restart of the `product-console` deployment. Ensure your deployment has appropriate replica counts and pod disruption budgets configured for zero-downtime upgrades.

## Preview changes before upgrading

```bash
helm diff upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm -n product-console --version 4.5.19
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm -n product-console --version 4.5.19
```
