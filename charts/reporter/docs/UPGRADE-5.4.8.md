# Helm Upgrade from v5.4.7 to v5.4.8

## Topics

- **[Overview](#overview)**
- **[Fixes](#fixes)**
  - [1. Application version bump to 4.14.0](#1-application-version-bump-to-4140)
- **[Migration Steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This is a patch release that updates the application version from `4.13.0` to `4.14.0` for both manager and worker components. No configuration changes, breaking changes, or new features are introduced.

| Field | v5.4.7 | v5.4.8 |
|-------|--------|--------|
| Chart version | `5.4.7` | `5.4.8` |
| App version | `4.13.0` | `4.14.0` |
| Manager image tag | `4.13.0` | `4.14.0` |
| Worker image tag | `4.13.0` | `4.14.0` |

## Fixes

### 1. Application version bump to 4.14.0

The manager and worker image tags have been updated from `4.13.0` to `4.14.0`. This patch release includes bug fixes and minor improvements in the application layer.

| Component | v5.4.7 | v5.4.8 |
|-----------|--------|--------|
| `manager.image.tag` | `"4.13.0"` | `"4.14.0"` |
| `worker.image.tag` | `"4.13.0"` | `"4.14.0"` |
| Chart `appVersion` | `"4.13.0"` | `"4.14.0"` |

**Before (v5.4.7):**

```yaml
manager:
  image:
    tag: "4.13.0"

worker:
  image:
    tag: "4.13.0"
```

**After (v5.4.8):**

```yaml
manager:
  image:
    tag: "4.14.0"

worker:
  image:
    tag: "4.14.0"
```

> **Note:** If you have pinned image tags in your values overrides, update them to `4.14.0` or remove the override to use the chart default.

## Migration Steps

This upgrade requires no configuration changes. The Helm upgrade will trigger a rolling restart of both manager and worker deployments to pull the new image tags.

**Recommended upgrade process:**

1. Review the changes using the helm-diff plugin (see [Preview changes before upgrading](#preview-changes-before-upgrading)).

2. Run the upgrade command during a maintenance window.

3. Verify all pods are running and healthy after the upgrade:

```bash
kubectl get pods -n <namespace>
```

4. Check manager and worker logs to confirm the new version is running:

```bash
kubectl logs -n <namespace> -l app.kubernetes.io/name=reporter-manager --tail=50
kubectl logs -n <namespace> -l app.kubernetes.io/name=reporter-worker --tail=50
```

5. Verify the deployed image tags:

```bash
kubectl describe pod -n <namespace> -l app.kubernetes.io/name=reporter-manager | grep Image:
kubectl describe pod -n <namespace> -l app.kubernetes.io/name=reporter-worker | grep Image:
```

> **Note:** The upgrade triggers a rolling restart of both the manager and worker deployments. Existing connections and in-flight requests will be handled gracefully according to the configured termination grace period.

## Preview changes before upgrading

```bash
helm diff upgrade reporter oci://registry-1.docker.io/lerianstudio/reporter-helm -n reporter --version 5.4.8
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade reporter oci://registry-1.docker.io/lerianstudio/reporter-helm -n reporter --version 5.4.8
```
