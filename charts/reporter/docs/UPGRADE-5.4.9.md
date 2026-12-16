# Helm Upgrade from v5.4.8 to v5.4.9

## Topics

- **[Overview](#overview)**
- **[Fixes](#fixes)**
  - [1. Application version bump to 4.15.0](#1-application-version-bump-to-4150)
- **[Migration Steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This is a patch release that updates the application version from `4.14.0` to `4.15.0` for both the manager and worker components. No configuration changes, breaking changes, or new features are introduced.

| Field | v5.4.8 | v5.4.9 |
|-------|--------|--------|
| Chart version | `5.4.8` | `5.4.9` |
| App version | `4.14.0` | `4.15.0` |
| Manager image tag | `4.14.0` | `4.15.0` |
| Worker image tag | `4.14.0` | `4.15.0` |

## Fixes

### 1. Application version bump to 4.15.0

The manager and worker container image tags have been updated from `4.14.0` to `4.15.0`. This update includes bug fixes and improvements in the upstream application.

| Component | v5.4.8 | v5.4.9 |
|-----------|--------|--------|
| `manager.image.tag` | `"4.14.0"` | `"4.15.0"` |
| `worker.image.tag` | `"4.14.0"` | `"4.15.0"` |
| Chart `appVersion` | `"4.14.0"` | `"4.15.0"` |

**Before (v5.4.8):**

```yaml
manager:
  image:
    tag: "4.14.0"

worker:
  image:
    tag: "4.14.0"
```

**After (v5.4.9):**

```yaml
manager:
  image:
    tag: "4.15.0"

worker:
  image:
    tag: "4.15.0"
```

> **Note:** The upgrade will trigger a rolling restart of both the manager and worker deployments to pull and deploy the new image versions.

## Migration Steps

This upgrade requires no configuration changes. The Helm upgrade will automatically update the image tags and perform a rolling restart of the manager and worker deployments.

**Recommended upgrade process:**

1. Review the changes using the helm-diff plugin (see [Preview changes before upgrading](#preview-changes-before-upgrading)).

2. Run the upgrade command during a maintenance window if desired, though the rolling restart should not cause downtime.

3. Verify all pods are running with the new image version:

```bash
kubectl get pods -n <namespace> -o jsonpath='{range .items[*]}{.metadata.name}{"\t"}{.spec.containers[*].image}{"\n"}{end}'
```

4. Check manager and worker logs to confirm successful startup:

```bash
kubectl logs -n <namespace> -l app.kubernetes.io/name=reporter-manager --tail=50
kubectl logs -n <namespace> -l app.kubernetes.io/name=reporter-worker --tail=50
```

> **Note:** The rolling restart ensures zero-downtime deployment. Existing pods will continue serving traffic until new pods are ready.

## Preview changes before upgrading

```bash
helm diff upgrade reporter oci://registry-1.docker.io/lerianstudio/reporter-helm -n reporter --version 5.4.9
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade reporter oci://registry-1.docker.io/lerianstudio/reporter-helm -n reporter --version 5.4.9
```
