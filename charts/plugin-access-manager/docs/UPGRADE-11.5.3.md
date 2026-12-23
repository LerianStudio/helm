# Helm Upgrade from v11.5.2 to v11.5.3

# Topics

- **[Application Version Update](#application-version-update)**
  - [1. Auth Service Image](#1-auth-service-image)
  - [2. Identity Service Image](#2-identity-service-image)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

# Application Version Update

This release updates the application version from **3.24.3** to **3.24.4** for both auth and identity services. This is a patch-level application update with no chart configuration changes, template modifications, or schema updates.

### 1. Auth Service Image

**What changed:**

The auth service image tag has been updated to application version 3.24.4.

| Setting | v11.5.2 | v11.5.3 |
|---------|---------|---------|
| `auth.image.tag` | `3.24.3` | `3.24.4` |
| Chart `appVersion` | `3.24.3` | `3.24.4` |

**Before (v11.5.2):**

```yaml
auth:
  image:
    repository: ghcr.io/lerianstudio/plugin-auth
    pullPolicy: Always
    tag: "3.24.3"
```

**After (v11.5.3):**

```yaml
auth:
  image:
    repository: ghcr.io/lerianstudio/plugin-auth
    pullPolicy: Always
    tag: "3.24.4"
```

**What this means for operators:**

The auth service will pull and run application version 3.24.4. If you have pinned `auth.image.tag` in your values, your override remains effective and you must update it explicitly to adopt the new version.

### 2. Identity Service Image

**What changed:**

The identity service image tag has been updated to application version 3.24.4.

| Setting | v11.5.2 | v11.5.3 |
|---------|---------|---------|
| `identity.image.tag` | `3.24.3` | `3.24.4` |

**Before (v11.5.2):**

```yaml
identity:
  image:
    repository: ghcr.io/lerianstudio/plugin-identity
    pullPolicy: Always
    tag: "3.24.3"
```

**After (v11.5.3):**

```yaml
identity:
  image:
    repository: ghcr.io/lerianstudio/plugin-identity
    pullPolicy: Always
    tag: "3.24.4"
```

**What this means for operators:**

The identity service will pull and run application version 3.24.4. If you have pinned `identity.image.tag` in your values, your override remains effective and you must update it explicitly to adopt the new version.

**Migration steps:**

1. Verify registry access to the new image tags from your cluster:

```bash
kubectl run -n midaz-plugins --rm -it --restart=Never image-check --image=ghcr.io/lerianstudio/plugin-auth:3.24.4 -- /bin/sh -c "echo 'Auth image accessible'"
kubectl run -n midaz-plugins --rm -it --restart=Never image-check --image=ghcr.io/lerianstudio/plugin-identity:3.24.4 -- /bin/sh -c "echo 'Identity image accessible'"
```

2. If you have explicit image tag overrides in your values, update them:

```yaml
auth:
  image:
    tag: "3.24.4"

identity:
  image:
    tag: "3.24.4"
```

3. After upgrade, confirm the new images are running:

```bash
kubectl get pods -n midaz-plugins -l app.kubernetes.io/name=plugin-access-manager -o jsonpath='{range .items[*]}{.metadata.name}{"\t"}{.spec.containers[*].image}{"\n"}{end}'
```

> **Note:** This is a patch-level application update. No configuration changes, database migrations, or values adjustments are required beyond adopting the new image tags. The chart's templates, schema, and default configuration remain unchanged.

## Preview changes before upgrading

```bash
helm diff upgrade plugin-access-manager oci://registry-1.docker.io/lerianstudio/plugin-access-manager -n midaz-plugins --version 11.5.3
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade plugin-access-manager oci://registry-1.docker.io/lerianstudio/plugin-access-manager -n midaz-plugins --version 11.5.3
```
