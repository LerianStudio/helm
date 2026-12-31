# Helm Upgrade from v11.5.6 to v11.5.7

# Topics

- **[Overview](#overview)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

# Overview

Version 11.5.7 is a patch release that updates the application version for both the Identity and Auth services. This release contains no configuration changes, template modifications, or schema updates.

| Setting | v11.5.6 | v11.5.7 |
|---------|---------|---------|
| Chart version | 11.5.6 | 11.5.7 |
| App version | 3.27.0 | 3.27.1 |
| Identity image tag | 3.27.0 | 3.27.1 |
| Auth image tag | 3.27.0 | 3.27.1 |

**What changed:**

- The chart version in `Chart.yaml` was incremented from `11.5.6` to `11.5.7`
- The application version (`appVersion`) was updated from `3.27.0` to `3.27.1`
- The Identity service image tag was updated from `3.27.0` to `3.27.1`
- The Auth service image tag was updated from `3.27.0` to `3.27.1`
- No changes to configuration values, template logic, or schema validation rules

**Why this matters:**

This is an application version update. The upgrade will trigger pod restarts for both the Identity and Auth services as they pull the new `3.27.1` image tags. No configuration changes or values file adjustments are required.

**Operational impact:**

- **Pod restarts:** Both Identity and Auth pods will be recreated with the new image version
- **Downtime:** Expect brief service interruption during pod rollout (mitigated by rolling update strategy if configured)
- **No configuration action required:** Your existing values file remains valid without modification

**Migration steps:**

No action is required beyond running the upgrade command. The new image versions will be pulled automatically based on the updated default values.

> **Note:** If you have explicitly pinned image tags in your values file (e.g., `identity.image.tag` or `auth.image.tag`), those overrides will take precedence over the chart defaults. Review your values to ensure you're not preventing the upgrade to `3.27.1`.

# Preview changes before upgrading

```bash
helm diff upgrade plugin-access-manager oci://registry-1.docker.io/lerianstudio/plugin-access-manager -n midaz-plugins --version 11.5.7
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

# Command to upgrade

```bash
helm upgrade plugin-access-manager oci://registry-1.docker.io/lerianstudio/plugin-access-manager -n midaz-plugins --version 11.5.7
```
