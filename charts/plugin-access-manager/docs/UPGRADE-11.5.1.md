# Helm Upgrade from v11.5.0 to v11.5.1

# Topics

- **[Fixes](#fixes)**
  - [1. Application Version Updates](#1-application-version-updates)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

# Fixes

### 1. Application Version Updates

This release updates the application versions for the identity and auth services in the plugin-access-manager chart.

| Component | v11.5.0 | v11.5.1 |
|-----------|---------|---------|
| Chart appVersion | 3.24.0 | 3.24.1 |
| Identity service | 3.24.0 | 3.24.1 |
| Auth service | 3.24.0 | 3.24.1 |

**What this means for operators:**

This is a patch version update that includes bug fixes and improvements. The upgrade should be seamless with no configuration changes required.

**What changed:**

The image tags have been updated in `values.yaml`:

**Before (v11.5.0):**

```yaml
identity:
  image:
    tag: "3.24.0"

auth:
  image:
    tag: "3.24.0"
```

**After (v11.5.1):**

```yaml
identity:
  image:
    tag: "3.24.1"

auth:
  image:
    tag: "3.24.1"
```

> **Note:** If you have overridden the image tags in your custom values file, you may want to update them to use the new version or remove the override to use the chart defaults.

# Preview changes before upgrading

```bash
helm diff upgrade plugin-access-manager oci://registry-1.docker.io/lerianstudio/plugin-access-manager -n midaz-plugins --version 11.5.1
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

# Command to upgrade

```bash
helm upgrade plugin-access-manager oci://registry-1.docker.io/lerianstudio/plugin-access-manager -n midaz-plugins --version 11.5.1
```
