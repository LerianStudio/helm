# Helm Upgrade from v4.5.17 to v4.5.18

## Topics

- **[Overview](#overview)**
- **[Application Version Update](#application-version-update)**
- **[Migration Steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This is a patch release that updates the application version from `3.15.1` to `3.16.0`. No configuration changes, breaking changes, or new features are introduced at the chart level.

| Field | v4.5.17 | v4.5.18 |
|-------|---------|---------|
| Chart version | `4.5.17` | `4.5.18` |
| App version | `3.15.1` | `3.16.0` |
| Image tag (default) | `3.15.1` | `3.16.0` |

## Application Version Update

The default container image tag has been updated to align with the new application version.

| Setting | v4.5.17 | v4.5.18 |
|---------|---------|---------|
| `image.tag` | `"3.15.1"` | `"3.16.0"` |
| `appVersion` | `"3.15.1"` | `"3.16.0"` |

**Impact:**

- The upgrade will trigger a rolling restart of the `product-console` deployment with the new image version
- If you have explicitly set `image.tag` in your `values.yaml` or via `--set`, that override will continue to take precedence
- No configuration changes are required unless you want to pin to a specific version

**Example override to use a different image tag:**

```yaml
image:
  tag: "3.15.1"
```

## Migration Steps

This upgrade requires no configuration changes. The Helm upgrade will update the deployment with the new application version.

**Recommended upgrade process:**

1. Review the changes using the helm-diff plugin (see [Preview changes before upgrading](#preview-changes-before-upgrading)).

2. Run the upgrade command during a maintenance window.

3. Verify all pods are running and healthy after the upgrade:

```bash
kubectl get pods -n product-console
```

4. Check the deployed image version:

```bash
kubectl get deployment product-console -n product-console -o jsonpath='{.spec.template.spec.containers[0].image}'
```

5. Monitor service logs for any issues with the new application version:

```bash
kubectl logs -n product-console -l app.kubernetes.io/name=product-console --tail=50
```

> **Note:** The upgrade triggers a rolling restart of the `product-console` deployment. Ensure your application has appropriate readiness probes configured to minimize downtime.

## Preview changes before upgrading

```bash
helm diff upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm -n product-console --version 4.5.18
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm -n product-console --version 4.5.18
```
