# Helm Upgrade from v4.5.32 to v4.5.33

## Topics

- **[Overview](#overview)**
- **[Application Version Update](#application-version-update)**
- **[Migration Steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This is a patch release that updates the application version from `3.31.0` to `3.31.1`. The chart does not introduce new configuration keys or template changes.

| Field | v4.5.32 | v4.5.33 |
|-------|--------|--------|
| Chart version | `4.5.32` | `4.5.33` |
| App version | `3.31.0` | `3.31.1` |
| Image tag (default) | `3.31.0` | `3.31.1` |

**Key changes:**

- Application version bumped from `3.31.0` to `3.31.1`
- Default `image.tag` updated from `3.31.0` to `3.31.1` to match the new application version

> **Important:** This release updates the application version. Review the product-console application release notes for `3.31.1` to understand what changed in the application itself. This guide covers only the Helm chart configuration changes.

## Application Version Update

The default container image tag has been updated to match the new application version.

| Setting | v4.5.32 | v4.5.33 |
|---------|--------|--------|
| `image.tag` | `"3.31.0"` | `"3.31.1"` |
| `appVersion` | `"3.31.0"` | `"3.31.1"` |

**What changed:**

The chart now deploys `product-console:3.31.1` by default. If you have explicitly set `image.tag` in your values override file, you may want to update it to `3.31.1` or remove the override to use the chart default.

**Before (v4.5.32):**

```yaml
image:
  repository: lerianstudio/product-console
  pullPolicy: IfNotPresent
  tag: "3.31.0"
```

**After (v4.5.33):**

```yaml
image:
  repository: lerianstudio/product-console
  pullPolicy: IfNotPresent
  tag: "3.31.1"
```

**Impact:**

- Operators who did not override `image.tag` in their values will automatically receive the new `3.31.1` image
- Operators who explicitly set `image.tag` in their values override file will continue to use their specified version

> **Note:** This upgrade triggers a rolling restart of the product-console deployment because the image tag changes. Plan the upgrade during a maintenance window if your environment requires zero downtime.

## Migration Steps

No new chart value keys are required for this upgrade. The application version update is the only change.

**Recommended upgrade process:**

1. **Export current values privately**:

```bash
umask 077
helm get values product-console -n product-console -o yaml > current-values.private.yaml
```

Treat this file as sensitive: it may contain credentials. Do not commit, upload or paste it.

2. **(Optional) Update the image tag explicitly** in your values override file if you have pinned it:

```yaml
image:
  tag: "3.31.1"
```

If you do not override `image.tag`, the chart default will automatically use `3.31.1`.

3. **Preview the changes** using the helm-diff plugin (see [Preview changes before upgrading](#preview-changes-before-upgrading)).

4. **Run the upgrade command** (see [Command to upgrade](#command-to-upgrade)).

5. **Verify the deployment rolls successfully**:

```bash
kubectl rollout status deployment/product-console -n product-console
```

6. **Confirm the new image is running**:

```bash
kubectl get pods -n product-console -l app.kubernetes.io/name=product-console,app.kubernetes.io/instance=product-console -o jsonpath='{.items[0].spec.containers[0].image}'
```

Expected output: `lerianstudio/product-console:3.31.1` (or your pinned version if you overrode `image.tag`)

## Preview changes before upgrading

```bash
helm diff upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm -n product-console --version 4.5.33
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm -n product-console --version 4.5.33
```
