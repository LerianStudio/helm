# Helm Upgrade from v11.3.3 to v11.3.4

# Topics

- **[Fixes](#fixes)**
  - [1. Application Version Update](#1-application-version-update)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

# Fixes

### 1. Application Version Update

**What changed:**

This is a patch release that updates the application version from `3.22.0` to `3.22.1` for both the identity and auth components.

| Component | v11.3.3 | v11.3.4 |
|-----------|---------|---------|
| Chart version | `11.3.3` | `11.3.4` |
| App version | `3.22.0` | `3.22.1` |
| Identity image tag | `3.22.0` | `3.22.1` |
| Auth image tag | `3.22.0` | `3.22.1` |

**Why this matters:**

This patch release includes bug fixes and minor improvements in the underlying application containers. The chart version has been bumped to reflect the new application version.

**Operational impact:**

During the upgrade, Kubernetes will perform a rolling update of the identity and auth Deployments with the new image tags. No configuration changes are required.

**Image tag changes:**

```yaml
# Identity component
identity:
  image:
    tag: "3.22.1"

# Auth component
auth:
  image:
    tag: "3.22.1"
```

> **Note:** If you have pinned image tags in your `values.yaml`, they will override these defaults. Remove any explicit `identity.image.tag` or `auth.image.tag` overrides to use the chart's default version.

## Preview changes before upgrading

```bash
helm diff upgrade plugin-access-manager oci://registry-1.docker.io/lerianstudio/plugin-access-manager -n midaz-plugins --version 11.3.4
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade plugin-access-manager oci://registry-1.docker.io/lerianstudio/plugin-access-manager -n midaz-plugins --version 11.3.4
```
