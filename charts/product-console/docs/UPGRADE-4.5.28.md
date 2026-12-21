# Helm Upgrade from v4.5.27 to v4.5.28

## Topics

- **[Overview](#overview)**
- **[Application Version Update](#application-version-update)**
  - [1. Application image upgraded to 3.25.0](#1-application-image-upgraded-to-3250)
- **[Migration Steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This is a patch release that updates the application version from `3.24.0` to `3.25.0`. No chart configuration changes, template modifications, or new features have been introduced.

| Field | v4.5.27 | v4.5.28 |
|-------|---------|---------|
| Chart version | `4.5.27` | `4.5.28` |
| App version | `3.24.0` | `3.25.0` |

## Application Version Update

### 1. Application image upgraded to 3.25.0

The default application image tag has been updated from `3.24.0` to `3.25.0`. This change affects the container image deployed by the chart.

| Setting | v4.5.27 | v4.5.28 |
|---------|---------|---------|
| `appVersion` | `3.24.0` | `3.25.0` |
| `image.tag` (default) | `3.24.0` | `3.25.0` |

**What changed:**

The chart now deploys application version `3.25.0` by default. The image tag in `values.yaml` has been updated to match the new `appVersion`.

**Operational impact:**

- Upgrading to chart version `4.5.28` will trigger a rolling update of the `product-console` deployment
- Pods will be replaced with containers running the `3.25.0` application image
- The upgrade follows Kubernetes rolling update strategy: new pods are created and become Ready before old pods are terminated

> **Note:** If you have explicitly overridden `image.tag` in your values, your override will continue to take precedence. The chart will not automatically update your custom image tag.

> **Important:** Review the application release notes for version `3.25.0` to understand any application-level changes, bug fixes, or new features included in this image. This chart upgrade guide covers only the Helm chart changes.

**If you want to remain on application version 3.24.0:**

Override the image tag in your values:

```yaml
image:
  tag: "3.24.0"
```

Then upgrade the chart:

```bash
helm upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm --version 4.5.28 -n product-console -f your-values.yaml
```

## Migration Steps

This upgrade requires no configuration changes. The chart will automatically deploy the new application version.

**Recommended upgrade process:**

1. **Review your current image tag override** (if any):

```bash
helm get values product-console -n product-console
```

If you see `image.tag` explicitly set, decide whether to keep your override or adopt the new default `3.25.0`.

2. **Preview the changes** using the helm-diff plugin (see [Preview changes before upgrading](#preview-changes-before-upgrading)).

3. **Run the upgrade** during a maintenance window:

```bash
helm upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm --version 4.5.28 -n product-console
```

4. **Monitor the rolling update**:

```bash
kubectl rollout status deployment/product-console -n product-console
```

5. **Verify all pods are running the new image**:

```bash
kubectl get pods -n product-console -l app.kubernetes.io/name=product-console -o jsonpath='{.items[*].spec.containers[0].image}'
```

Expected output should include `3.25.0`.

6. **Check pod health** after the upgrade:

```bash
kubectl get pods -n product-console -l app.kubernetes.io/name=product-console
```

All pods should show `Running` status with `1/1` ready containers.

> **Note:** The upgrade triggers a rolling restart of the `product-console` deployment. Expect brief service interruption if you are running a single replica. For zero-downtime upgrades, ensure `replicaCount` is set to 2 or more and `podDisruptionBudget` is configured.

## Preview changes before upgrading

```bash
helm diff upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm -n product-console --version 4.5.28
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm -n product-console --version 4.5.28
```
