# Helm Upgrade from v11.4.3 to v11.4.4

# Topics

- **[Application Version Update](#application-version-update)**
  - [1. Access Manager 3.23.0 → 3.24.0](#1-access-manager-3230--3240)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

# Application Version Update

## 1. Access Manager 3.23.0 → 3.24.0

Chart **11.4.4** updates the Access Manager application from **3.23.0** to **3.24.0** for both the **auth** and **identity** services.

**What changed:**

| Setting | v11.4.3 | v11.4.4 |
|---------|---------|---------|
| `appVersion` | `3.23.0` | `3.24.0` |
| `identity.image.tag` | `3.23.0` | `3.24.0` |
| `auth.image.tag` | `3.23.0` | `3.24.0` |

**Why this matters:**

This patch version bump includes bug fixes, performance improvements, or minor feature enhancements in the Access Manager application. The chart automatically updates both service images to maintain version alignment.

**Operational impact:**

- **No configuration changes required:** The upgrade only changes the container image tags
- **Explicit tag overrides still win:** If you have pinned `identity.image.tag` or `auth.image.tag` in your values, those overrides will continue to apply and the chart will not automatically update them to 3.24.0
- **Rolling update:** The deployment will perform a standard rolling update with zero downtime (assuming your replica count and readiness probes are properly configured)

**If you have pinned image tags:**

Check your values file for explicit image tag overrides:

```yaml
identity:
  image:
    tag: "3.23.0"  # explicit override

auth:
  image:
    tag: "3.23.0"  # explicit override
```

If present, update them to match the new application version:

```yaml
identity:
  image:
    tag: "3.24.0"

auth:
  image:
    tag: "3.24.0"
```

> **Important:** Keeping auth and identity on the same application version is recommended. If you override one, override both to the same tag.

**Default behavior (no overrides):**

If you have not set explicit image tags, the chart will automatically use the new defaults:

```yaml
# No action needed - chart defaults apply
identity:
  image:
    repository: ghcr.io/lerianstudio/plugin-identity
    pullPolicy: Always
    # tag: defaults to 3.24.0

auth:
  image:
    repository: ghcr.io/lerianstudio/plugin-auth
    pullPolicy: Always
    # tag: defaults to 3.24.0
```

> **Note:** Consult the Access Manager 3.24.0 release notes for application-level changes, API modifications, or new features introduced in this version. This chart upgrade guide covers only the Helm deployment changes.

## Preview changes before upgrading

```bash
helm diff upgrade plugin-access-manager oci://registry-1.docker.io/lerianstudio/plugin-access-manager -n midaz-plugins --version 11.4.4
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade plugin-access-manager oci://registry-1.docker.io/lerianstudio/plugin-access-manager -n midaz-plugins --version 11.4.4
```
