# Helm Upgrade from v4.5.16 to v4.5.17

## Topics

- **[Overview](#overview)**
- **[Changes](#changes)**
  - [Application version updated to 3.15.1](#application-version-updated-to-3151)
- **[Migration Steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This is a patch release that updates the application version from 3.15.0 to 3.15.1. No configuration changes, breaking changes, or operator actions are required.

| Field | v4.5.16 | v4.5.17 |
|-------|---------|---------|
| Chart version | `4.5.16` | `4.5.17` |
| App version | `3.15.0` | `3.15.1` |
| Image tag (default) | `3.15.0` | `3.15.1` |

## Changes

### Application version updated to 3.15.1

The chart now deploys application version 3.15.1 by default. The image tag in `values.yaml` has been updated accordingly.

| Setting | v4.5.16 | v4.5.17 |
|---------|---------|---------|
| `appVersion` | `3.15.0` | `3.15.1` |
| `image.tag` | `3.15.0` | `3.15.1` |

**Impact:**

- If you are using the default `image.tag` value (not explicitly overriding it in your values), the upgrade will automatically pull and deploy version 3.15.1
- If you have explicitly set `image.tag` in your values file or via `--set`, your override will continue to be respected and no image change will occur

**Example default configuration:**

```yaml
image:
  repository: ghcr.io/lerianstudio/product-console
  pullPolicy: IfNotPresent
  tag: "3.15.1"
```

> **Note:** This is a patch-level application update. Review the application's release notes for 3.15.1 to understand bug fixes or minor improvements included in this version.

## Migration Steps

No migration steps are required for this upgrade. The chart will automatically use the new application version if you are relying on the default `image.tag` value.

**Recommended upgrade process:**

1. Review the changes using the helm-diff plugin (see [Preview changes before upgrading](#preview-changes-before-upgrading)).
2. Run the upgrade command during your standard deployment window.
3. Verify all pods are running the new version:

```bash
kubectl get pods -n product-console -o jsonpath='{range .items[*]}{.metadata.name}{"\t"}{.spec.containers[0].image}{"\n"}{end}'
```

4. Check service logs for any startup issues:

```bash
kubectl logs -n product-console -l app.kubernetes.io/name=product-console --tail=50
```

> **Note:** The upgrade triggers a rolling restart of the `product-console` deployment. Existing connections will be gracefully terminated according to your configured `terminationGracePeriodSeconds`.

## Preview changes before upgrading

```bash
helm diff upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm -n product-console --version 4.5.17
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm -n product-console --version 4.5.17
```
