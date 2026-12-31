# Helm Upgrade from v5.5.2 to v5.5.3

## Topics

- **[Overview](#overview)**
- **[Fixes](#fixes)**
  - [1. Manager image updated to 4.17.1](#1-manager-image-updated-to-4171)
  - [2. Worker image updated to 4.17.1](#2-worker-image-updated-to-4171)
- **[Migration Steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This is a patch release that updates the manager and worker application images from `4.17.0` to `4.17.1`. No configuration changes, breaking changes, or new features are introduced. The upgrade triggers a rolling restart of both deployments.

| Field | v5.5.2 | v5.5.3 |
|-------|--------|--------|
| Chart version | `5.5.2` | `5.5.3` |
| App version | `4.17.0` | `4.17.1` |
| Manager image tag | `4.17.0` | `4.17.1` |
| Worker image tag | `4.17.0` | `4.17.1` |

## Fixes

### 1. Manager image updated to 4.17.1

The manager deployment now uses image tag `4.17.1`, which includes bug fixes and stability improvements from the upstream application release.

| Setting | v5.5.2 | v5.5.3 |
|---------|--------|--------|
| `manager.image.tag` | `"4.17.0"` | `"4.17.1"` |

**Before (v5.5.2):**

```yaml
manager:
  image:
    tag: "4.17.0"
```

**After (v5.5.3):**

```yaml
manager:
  image:
    tag: "4.17.1"
```

### 2. Worker image updated to 4.17.1

The worker deployment now uses image tag `4.17.1`, which includes bug fixes and stability improvements from the upstream application release.

| Setting | v5.5.2 | v5.5.3 |
|---------|--------|--------|
| `worker.image.tag` | `"4.17.0"` | `"4.17.1"` |

**Before (v5.5.2):**

```yaml
worker:
  image:
    tag: "4.17.0"
```

**After (v5.5.3):**

```yaml
worker:
  image:
    tag: "4.17.1"
```

## Migration Steps

This upgrade requires no configuration changes. The Helm upgrade will perform a rolling restart of both the manager and worker deployments to deploy the new image tags.

**Recommended upgrade process:**

1. Review the changes using the helm-diff plugin (see [Preview changes before upgrading](#preview-changes-before-upgrading)).

2. Run the upgrade command:

```bash
helm upgrade reporter oci://registry-1.docker.io/lerianstudio/reporter-helm -n reporter --version 5.5.3
```

3. Verify all pods are running and healthy after the upgrade:

```bash
kubectl get pods -n reporter
```

4. Check manager and worker logs to confirm the new version is deployed:

```bash
kubectl logs -n reporter -l app.kubernetes.io/name=reporter-manager --tail=50
kubectl logs -n reporter -l scaledjob.keda.sh/name=reporter-worker --tail=50
```

> **Note:** The upgrade triggers a rolling restart of both the manager and worker deployments. Existing connections and in-flight requests will be gracefully terminated according to the configured termination grace period. By default the worker runs as a KEDA `ScaledJob` (`worker.keda.scaledJob.enabled: true`), not a Deployment. KEDA labels its Job pods with `scaledjob.keda.sh/name`, not `app.kubernetes.io/name`, and they exist only while there is queued work, so the worker command can print nothing on an idle install.

## Preview changes before upgrading

```bash
helm diff upgrade reporter oci://registry-1.docker.io/lerianstudio/reporter-helm -n reporter --version 5.5.3
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade reporter oci://registry-1.docker.io/lerianstudio/reporter-helm -n reporter --version 5.5.3
```
