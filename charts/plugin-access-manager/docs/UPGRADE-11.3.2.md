# Helm Upgrade from v11.3.1 to v11.3.2

# Topics

- **[Overview](#overview)**
- **[Application Version Update](#application-version-update)**
  - [1. Identity Service Image Update](#1-identity-service-image-update)
  - [2. Auth Service Image Update](#2-auth-service-image-update)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

# Overview

This is a patch release that increments the chart version from 11.3.1 to 11.3.2 and updates the application version from `3.21.0` to `3.22.0`. The upgrade updates the container images for the identity and auth services to the new application version. No template logic changes, no new configuration fields, and no dependency updates are included.

| Component | v11.3.1 | v11.3.2 |
|-----------|---------|---------|
| Chart version | 11.3.1 | 11.3.2 |
| App version | 3.21.0 | 3.22.0 |
| Identity image tag | 3.21.0 | 3.22.0 |
| Auth image tag | 3.21.0 | 3.22.0 |

**What this means for operators:**

The identity and auth pods will be replaced during the upgrade to run the new `3.22.0` image. The upgrade uses the standard rolling update strategy configured in your deployment. No configuration changes are required unless you have explicitly pinned image tags in your `values.yaml` overrides.

**Action required:**

None, unless you have overridden the default image tags. If you have set `identity.image.tag` or `auth.image.tag` explicitly in your values, you must update them to `3.22.0` or remove the override to use the chart default.

# Application Version Update

### 1. Identity Service Image Update

**What changed:**

The identity service container image tag has been updated from `3.21.0` to `3.22.0`.

| Setting | v11.3.1 | v11.3.2 |
|---------|---------|---------|
| `identity.image.tag` | `"3.21.0"` | `"3.22.0"` |

**Before (v11.3.1):**

```yaml
identity:
  image:
    tag: "3.21.0"
```

**After (v11.3.2):**

```yaml
identity:
  image:
    tag: "3.22.0"
```

**Why this matters:**

The identity service pods will be replaced during the upgrade to run the new application version. The identity Deployment uses a rolling update strategy. By default, identity runs with `replicaCount: 1`, which means the pod will be briefly unavailable during the rollout while the new pod starts and passes its readiness check.

**Operational impact:**

- **Single replica (default):** Expect brief unavailability during the pod replacement. The old pod terminates before the new pod is ready.
- **Multiple replicas:** If you run `identity.replicaCount > 1`, the rolling update maintains availability using the default `maxSurge: 1` and `maxUnavailable: 1` settings.

**What operators need to do:**

If you have explicitly set `identity.image.tag` in your `values.yaml`:

```yaml
identity:
  image:
    tag: "3.21.0"  # Your override
```

Update it to:

```yaml
identity:
  image:
    tag: "3.22.0"
```

Or remove the override entirely to use the chart default.

### 2. Auth Service Image Update

**What changed:**

The auth service container image tag has been updated from `3.21.0` to `3.22.0`.

| Setting | v11.3.1 | v11.3.2 |
|---------|---------|---------|
| `auth.image.tag` | `"3.21.0"` | `"3.22.0"` |

**Before (v11.3.1):**

```yaml
auth:
  image:
    tag: "3.21.0"
```

**After (v11.3.2):**

```yaml
auth:
  image:
    tag: "3.22.0"
```

**Why this matters:**

The auth service pods will be replaced during the upgrade to run the new application version. The auth Deployment uses a rolling update strategy with default values `maxSurge: 1` and `maxUnavailable: 1`. By default, auth runs with `replicaCount: 3`, so the rolling update maintains availability during the upgrade.

**Operational impact:**

- **Multiple replicas (default):** The rolling update replaces pods one at a time. At least 2 pods remain available throughout the upgrade.
- **Single replica:** If you have reduced `auth.replicaCount` to 1, expect brief unavailability during the pod replacement.

**What operators need to do:**

If you have explicitly set `auth.image.tag` in your `values.yaml`:

```yaml
auth:
  image:
    tag: "3.21.0"  # Your override
```

Update it to:

```yaml
auth:
  image:
    tag: "3.22.0"
```

Or remove the override entirely to use the chart default.

> **Note:** The pod templates for both identity and auth carry the label `helm.sh/chart: plugin-access-manager-<version>`, so the chart version bump alone triggers pod replacement even if no other changes exist in the pod spec.

# Preview changes before upgrading

```bash
helm diff upgrade plugin-access-manager oci://registry-1.docker.io/lerianstudio/plugin-access-manager -n midaz-plugins --version 11.3.2
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

# Command to upgrade

```bash
helm upgrade plugin-access-manager oci://registry-1.docker.io/lerianstudio/plugin-access-manager -n midaz-plugins --version 11.3.2
```
