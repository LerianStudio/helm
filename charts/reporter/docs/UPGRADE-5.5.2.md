<!-- {% raw %} -->
# Helm Upgrade from v5.5.1 to v5.5.2

## Topics

- **[Overview](#overview)**
- **[Application Version Update](#application-version-update)**
  - [1. Reporter application upgraded to v4.17.0](#1-reporter-application-upgraded-to-v4170)
- **[Configuration Changes](#configuration-changes)**
  - [1. MongoDB existingSecret formatting normalized](#1-mongodb-existingsecret-formatting-normalized)
- **[Migration Steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This is a patch release that upgrades the reporter application from v4.15.1 to v4.17.0 and normalizes the formatting of the MongoDB `existingSecret` field. No new configuration fields are added, and no breaking changes are introduced.

| Field | v5.5.1 | v5.5.2 |
|-------|--------|--------|
| Chart version | `5.5.1` | `5.5.2` |
| App version | `4.15.1` | `4.17.0` |

## Application Version Update

### 1. Reporter application upgraded to v4.17.0

The reporter application has been upgraded from v4.15.1 to v4.17.0. Both the manager and worker components now use the new application version. This upgrade includes bug fixes and improvements from the upstream application.

| Component | v5.5.1 | v5.5.2 |
|-----------|--------|--------|
| `manager.image.tag` | `4.15.1` | `4.17.0` |
| `worker.image.tag` | `4.15.1` | `4.17.0` |
| `appVersion` | `4.15.1` | `4.17.0` |

**Manager image before (v5.5.1):**

```yaml
manager:
  image:
    repository: lerianstudio/reporter
    pullPolicy: IfNotPresent
    tag: "4.15.1"
```

**Manager image after (v5.5.2):**

```yaml
manager:
  image:
    repository: lerianstudio/reporter
    pullPolicy: IfNotPresent
    tag: "4.17.0"
```

**Worker image before (v5.5.1):**

```yaml
worker:
  image:
    repository: lerianstudio/reporter
    pullPolicy: IfNotPresent
    tag: "4.15.1"
```

**Worker image after (v5.5.2):**

```yaml
worker:
  image:
    repository: lerianstudio/reporter
    pullPolicy: IfNotPresent
    tag: "4.17.0"
```

**Operational impact:**

- The manager deployment will perform a rolling update to the new image version. Pods will restart with the default `RollingUpdate` strategy.
- With `keda.enabled: true` (default), the worker ScaledJob spec will be updated. New Jobs created by KEDA after the upgrade will use the new image version. Existing Jobs continue running with the old image until they complete.
- With `keda.enabled: false`, the worker deployment will perform a rolling update to the new image version.
- The upgrade triggers pod restarts for both components. Plan the upgrade during a maintenance window if you need to avoid service interruption.

> **Note:** Review the reporter application release notes for v4.16.0 and v4.17.0 to understand what changes are included in the new application version. The chart itself does not introduce new configuration requirements for this application upgrade.

## Configuration Changes

### 1. MongoDB existingSecret formatting normalized

The `mongodb.auth.existingSecret` field formatting has been normalized to improve readability. The template logic remains identical, but the YAML is now formatted on a single line instead of being split across multiple lines.

**Before (v5.5.1):**

```yaml
mongodb:
  auth:
    existingSecret: '{{ if eq .Chart.Name "mongodb" }}{{ include "common.names.fullname"
      . }}{{ end }}'
```

**After (v5.5.2):**

```yaml
mongodb:
  auth:
    existingSecret: '{{ if eq .Chart.Name "mongodb" }}{{ include "common.names.fullname" . }}{{ end }}'
```

**Operational impact:**

- This is a cosmetic change only. The rendered value is identical in both versions.
- No MongoDB pods will restart due to this change.
- No action is required from operators.

> **Note:** The `existingSecret` field uses a template expression that evaluates to the MongoDB secret name when the chart being rendered is the MongoDB subchart itself. When rendering the reporter chart, this expression evaluates to an empty string, and the MongoDB subchart uses its default secret name. This behavior is unchanged.

## Migration Steps

This upgrade requires no mandatory configuration changes. The application version update is handled automatically by Helm.

**Recommended upgrade process:**

1. Review the reporter application release notes for v4.16.0 and v4.17.0 to understand what changes are included in the new application version.

2. Review the changes using the helm-diff plugin (see [Preview changes before upgrading](#preview-changes-before-upgrading)).

3. Run the upgrade command during a maintenance window. Both manager and worker pods will restart with the new application version.

4. Verify all pods are running and healthy after the upgrade:

```bash
kubectl get pods -n <namespace> -l app.kubernetes.io/instance=reporter
```

5. Verify the new image version is deployed:

```bash
kubectl get deployment reporter-manager -n <namespace> -o jsonpath='{.spec.template.spec.containers[0].image}'
```

For the worker with `keda.enabled: true` (default):

```bash
kubectl get scaledjob reporter-worker -n <namespace> -o jsonpath='{.spec.jobTargetRef.template.spec.containers[0].image}'
```

For the worker with `keda.enabled: false`:

```bash
kubectl get deployment reporter-worker -n <namespace> -o jsonpath='{.spec.template.spec.containers[0].image}'
```

6. Check manager and worker logs to confirm the application is running correctly:

```bash
kubectl logs -n <namespace> -l app.kubernetes.io/name=reporter-manager --tail=50
kubectl logs -n <namespace> -l app.kubernetes.io/name=reporter-worker --tail=50
```

> **Note:** If you have pinned the image tags in your values file (e.g., `manager.image.tag: "4.15.1"`), you must update them to `"4.17.0"` or remove the override to use the chart default. Without updating pinned tags, the upgrade will continue using the old application version.

## Preview changes before upgrading

```bash
helm diff upgrade reporter oci://registry-1.docker.io/lerianstudio/reporter-helm -n reporter --version 5.5.2
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade reporter oci://registry-1.docker.io/lerianstudio/reporter-helm -n reporter --version 5.5.2
```
<!-- {% endraw %} -->
