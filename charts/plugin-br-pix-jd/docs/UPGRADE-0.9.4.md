# Helm Upgrade from v0.9.3 to v0.9.4

## Topics

- **[Overview](#overview)**
- **[What Changed](#what-changed)**
- **[Migration Impact](#migration-impact)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This is a patch version bump from v0.9.3 to v0.9.4 of the `plugin-br-pix-jd` Helm chart. The release updates the application version from 1.8.1 to 1.8.2 across all components (API, worker, and migrations), with no changes to chart templates, configuration structure, or default values.

| Setting | v0.9.3 | v0.9.4 |
|---------|--------|--------|
| Chart Version | 0.9.3 | 0.9.4 |
| App Version | 1.8.1 | 1.8.2 |
| API Image Tag | 1.8.1 | 1.8.2 |
| Worker Image Tag | 1.8.1 | 1.8.2 |
| Migrations Image Tag | 1.8.1 | 1.8.2 |

## What Changed

The upgrade from v0.9.3 to v0.9.4 contains only application version updates in `Chart.yaml` and corresponding image tag updates in `values.yaml`. There are:

- No changes to chart templates
- No changes to configuration structure or defaults
- No new features or deprecations
- No breaking changes
- No changes to resource definitions

### Application Version Update

The chart's `appVersion` field and all component image tags have been updated to `1.8.2`:

**Chart.yaml:**

| Field | v0.9.3 | v0.9.4 |
|-------|--------|--------|
| `version` | 0.9.3 | 0.9.4 |
| `appVersion` | 1.8.1 | 1.8.2 |

**values.yaml:**

| Component | Image Tag (v0.9.3) | Image Tag (v0.9.4) |
|-----------|-------------------|-------------------|
| `api.image.tag` | 1.8.1 | 1.8.2 |
| `worker.image.tag` | 1.8.1 | 1.8.2 |
| `migrations.image.tag` | 1.8.1 | 1.8.2 |

All three components now reference the same application version (1.8.2), maintaining version consistency across the API server, background worker, and database migrations.

> **Note:** The image repositories remain unchanged:
> - API: `ghcr.io/lerianstudio/plugin-br-pix-jd`
> - Worker: `ghcr.io/lerianstudio/plugin-br-pix-jd-worker`
> - Migrations: `ghcr.io/lerianstudio/plugin-br-pix-jd-migrations`

## Migration Impact

**No configuration changes required.** This upgrade can be applied directly to existing v0.9.3 installations without modifying your `values.yaml` or deployment configuration.

The upgrade will trigger a rolling update of the API and worker Deployments to pull the new `1.8.2` image tags. If the migrations Job is enabled (`migrations.enabled=true`), it will run with the updated migrations image during the upgrade hook phase.

### Expected Behavior During Upgrade

1. **API Deployment**: Pods will roll out with the new `1.8.2` image according to your configured `deploymentStrategy` (default: `RollingUpdate` with `maxSurge: 1`, `maxUnavailable: 0`)
2. **Worker Deployment** (if enabled): Pods will restart with the new image according to the worker's deployment strategy (default: `Recreate`)
3. **Migrations Job** (if enabled): Will execute with the `1.8.2` migrations image during the appropriate hook phase (`pre-install`/`pre-upgrade` for external PostgreSQL, `post-install`/`post-upgrade` for bundled PostgreSQL)

> **Important:** If you have explicitly pinned image tags in your `values.yaml` overrides, those pins will take precedence over the chart defaults. Review your values file to ensure you're not blocking the version update:

```yaml
# If you have this in your values.yaml, the upgrade will not update the image
api:
  image:
    tag: "1.8.1"  # Remove this line or update to "1.8.2" to use the new version
```

### Rollback Considerations

If you need to roll back to v0.9.3 after upgrading, use:

```bash
helm rollback plugin-br-pix-jd -n midaz-plugins
```

This will revert all components to the previous `1.8.1` image tags.

> **Warning:** If the v0.9.4 migrations Job introduced schema changes, rolling back the application version alone will not revert the database schema. Ensure you have a database backup before upgrading if you anticipate needing to roll back.

## Preview changes before upgrading

```bash
helm diff upgrade plugin-br-pix-jd oci://ghcr.io/lerianstudio/plugin-br-pix-jd-helm -n midaz-plugins --version 0.9.4
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade plugin-br-pix-jd oci://ghcr.io/lerianstudio/plugin-br-pix-jd-helm -n midaz-plugins --version 0.9.4
```
