# Helm Upgrade from v4.5.37 to v4.5.38

## Topics

- **[Overview](#overview)**
- **[Application Version Update](#application-version-update)**
- **[Migration Steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This is a patch release that updates the application version from `3.34.0` to `3.34.1`. The chart does not introduce new configuration keys or change existing chart structure.

| Field | v4.5.37 | v4.5.38 |
|-------|--------|--------|
| Chart version | `4.5.37` | `4.5.38` |
| App version | `3.34.0` | `3.34.1` |
| Image tag (default) | `3.34.0` | `3.34.1` |

**Key changes:**

- Application version bumped from `3.34.0` to `3.34.1`
- Default `image.tag` updated from `3.34.0` to `3.34.1` to match the new application version

> **Important:** This release updates the application version. Review the product-console application release notes for `3.34.1` to understand what changed in the application itself. This guide covers only the Helm chart configuration changes.

## Application Version Update

The default container image tag has been updated to match the new application version.

| Setting | v4.5.37 | v4.5.38 |
|---------|--------|--------|
| `image.tag` | `"3.34.0"` | `"3.34.1"` |
| `appVersion` | `"3.34.0"` | `"3.34.1"` |

**What changed:**

The chart now deploys `product-console:3.34.1` by default. If you have explicitly set `image.tag` in your values override file, you may want to update it to `3.34.1` or remove the override to use the chart default.

**Before (v4.5.37):**

```yaml
image:
  repository: lerianstudio/product-console
  pullPolicy: IfNotPresent
  tag: "3.34.0"
```

**After (v4.5.38):**

```yaml
image:
  repository: lerianstudio/product-console
  pullPolicy: IfNotPresent
  tag: "3.34.1"
```

**Impact:**

- Operators who did not override `image.tag` in their values will automatically receive the new `3.34.1` image
- Operators who explicitly set `image.tag` in their values override file will continue to use their specified version

> **Note:** The chart defaults to a rolling update. When `image.tag` changes, the deployment will trigger a rolling restart of the product-console pods. Plan the upgrade during a maintenance window if your environment requires zero downtime.

## Migration Steps

No new chart value keys are required. This is a straightforward application version update.

**Recommended upgrade process:**

1. **Export current values** (optional, for reference):

```bash
umask 077
helm get values product-console -n product-console -o yaml > current-values.yaml
```

> **Note:** Treat this file as sensitive if it contains credentials. Do not commit or share it publicly.

2. **Review your existing configuration**. If you have explicitly pinned `image.tag` in your values override file, decide whether to:
   - Update it to `"3.34.1"` to adopt the new application version
   - Remove the override to use the chart default
   - Keep your existing pin (the upgrade will still update the chart version and metadata)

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

Expected output: `lerianstudio/product-console:3.34.1` (or your pinned version if you overrode `image.tag`)

## Preview changes before upgrading

```bash
helm diff upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm -n product-console --version 4.5.38
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade product-console oci://registry-1.docker.io/lerianstudio/product-console-helm -n product-console --version 4.5.38
```
