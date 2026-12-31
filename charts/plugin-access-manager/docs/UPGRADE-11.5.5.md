# Helm Upgrade from v11.5.4 to v11.5.5

# Topics

- **[Application Version Update](#application-version-update)**
  - [1. Identity Service Image Update](#1-identity-service-image-update)
  - [2. Auth Service Image Update](#2-auth-service-image-update)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

# Application Version Update

This release updates the application version from 3.25.0 to 3.26.0 for both the identity and auth services. This is a patch-level chart update that tracks the upstream application release.

### 1. Identity Service Image Update

The identity service container image has been updated to application version 3.26.0.

**What changed:**

| Setting | v11.5.4 | v11.5.5 |
|---------|---------|---------|
| `identity.image.tag` | `3.25.0` | `3.26.0` |
| Chart `appVersion` | `3.25.0` | `3.26.0` |

**Why this matters:**

The identity service will pull and run the 3.26.0 image on upgrade. This application version may include bug fixes, security patches, or minor feature enhancements from the upstream project.

**Migration steps:**

No configuration changes are required. The image tag is updated automatically by the chart.

**Before (v11.5.4):**

```yaml
identity:
  image:
    repository: lerianstudio/identity
    pullPolicy: Always
    tag: "3.25.0"
```

**After (v11.5.5):**

```yaml
identity:
  image:
    repository: lerianstudio/identity
    pullPolicy: Always
    tag: "3.26.0"
```

> **Note:** If you have explicitly set `identity.image.tag` in your values file to pin to version 3.25.0, you should remove that override to allow the chart to manage the version, or update it to `"3.26.0"` to match the chart default.

### 2. Auth Service Image Update

The auth service container image has been updated to application version 3.26.0.

**What changed:**

| Setting | v11.5.4 | v11.5.5 |
|---------|---------|---------|
| `auth.image.tag` | `3.25.0` | `3.26.0` |

**Why this matters:**

The auth service will pull and run the 3.26.0 image on upgrade. This keeps the auth and identity services at the same application version, which is required for compatibility.

**Migration steps:**

No configuration changes are required. The image tag is updated automatically by the chart.

**Before (v11.5.4):**

```yaml
auth:
  image:
    repository: lerianstudio/auth
    pullPolicy: Always
    tag: "3.25.0"
```

**After (v11.5.5):**

```yaml
auth:
  image:
    repository: lerianstudio/auth
    pullPolicy: Always
    tag: "3.26.0"
```

> **Note:** If you have explicitly set `auth.image.tag` in your values file to pin to version 3.25.0, you should remove that override to allow the chart to manage the version, or update it to `"3.26.0"` to match the chart default.

**Rollout behavior:**

Both the identity and auth Deployments will perform a rolling update when you run `helm upgrade`. Pods running 3.25.0 will be replaced with pods running 3.26.0 according to the `strategy` and `rollingUpdate` settings in each Deployment.

Default rolling update configuration:

```yaml
# identity
identity:
  strategy:
    type: RollingUpdate
    rollingUpdate:
      maxSurge: 1
      maxUnavailable: 0

# auth
auth:
  strategy:
    type: RollingUpdate
    rollingUpdate:
      maxSurge: 1
      maxUnavailable: 0
```

> **Important:** The `maxUnavailable: 0` setting ensures that at least one replica of each service remains available during the upgrade. If you have only one replica configured, the new pod must reach Ready state before the old pod is terminated.

## Preview changes before upgrading

```bash
helm diff upgrade plugin-access-manager oci://registry-1.docker.io/lerianstudio/plugin-access-manager -n midaz-plugins --version 11.5.5
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade plugin-access-manager oci://registry-1.docker.io/lerianstudio/plugin-access-manager -n midaz-plugins --version 11.5.5
```
