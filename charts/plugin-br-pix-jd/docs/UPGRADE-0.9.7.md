# Helm Upgrade from v0.9.6 to v0.9.7

## Topics

- **[Overview](#overview)**
- **[What Changed](#what-changed)**
- **[Application Version Update](#application-version-update)**
- **[Migration Impact](#migration-impact)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This is a patch release that updates the application version from 1.9.0 to 1.9.1 across all components. The chart version increments from 0.9.6 to 0.9.7.

| Setting | v0.9.6 | v0.9.7 |
|---------|--------|--------|
| Chart Version | 0.9.6 | 0.9.7 |
| App Version | 1.9.0 | 1.9.1 |
| API Image Tag | 1.9.0 | 1.9.1 |
| Worker Image Tag | 1.9.0 | 1.9.1 |
| Migrations Image Tag | 1.9.0 | 1.9.1 |

## What Changed

The upgrade from v0.9.6 to v0.9.7 updates the default image tags for all three components to align with application version 1.9.1:

- **API component** (`api.image.tag`)
- **Worker component** (`worker.image.tag`)
- **Migrations job** (`migrations.image.tag`)

No changes were made to:
- Chart templates
- Configuration structure
- Default values (other than image tags)
- Schema validation rules

## Application Version Update

The chart now defaults to application version 1.9.1 for all components. This affects three image references in `values.yaml`:

**API Image:**

```yaml
api:
  image:
    repository: ghcr.io/lerianstudio/plugin-br-pix-jd
    tag: "1.9.1"
```

**Worker Image:**

```yaml
worker:
  image:
    repository: ghcr.io/lerianstudio/plugin-br-pix-jd-worker
    tag: "1.9.1"
```

**Migrations Image:**

```yaml
migrations:
  image:
    repository: ghcr.io/lerianstudio/plugin-br-pix-jd-migrations
    tag: "1.9.1"
```

> **Note:** If you have explicitly pinned image tags in your values file (recommended for production), those pins will continue to override the chart defaults. Review your pinned versions and update them to 1.9.1 if you want to adopt the new application version.

## Migration Impact

**No configuration changes required.** This upgrade can be applied directly to existing v0.9.6 installations.

### Impact by Deployment Type

#### Deployments Using Chart Default Tags

If your values file does **not** explicitly set `api.image.tag`, `worker.image.tag`, or `migrations.image.tag`, the upgrade will automatically pull version 1.9.1 images for all components.

**What happens during upgrade:**

1. The API Deployment will roll out new pods with the 1.9.1 image
2. The Worker Deployment (if enabled) will roll out new pods with the 1.9.1 image
3. The migrations Job will run with the 1.9.1 image (if `migrations.enabled=true`)

> **Important:** The rollout follows your configured deployment strategy. With the default `RollingUpdate` strategy and `maxUnavailable: 0`, the API will maintain availability during the upgrade.

#### Deployments With Pinned Image Tags

If your values file explicitly pins image tags:

```yaml
api:
  image:
    tag: "1.9.0"

worker:
  image:
    tag: "1.9.0"

migrations:
  image:
    tag: "1.9.0"
```

The upgrade will **not** change your running images. To adopt version 1.9.1, update your values file:

```yaml
api:
  image:
    tag: "1.9.1"

worker:
  image:
    tag: "1.9.1"

migrations:
  image:
    tag: "1.9.1"
```

> **Note:** This is the recommended approach for production environments, as it gives you explicit control over when application versions change.

## Preview changes before upgrading

```bash
helm diff upgrade plugin-br-pix-jd oci://ghcr.io/lerianstudio/plugin-br-pix-jd-helm -n midaz-plugins --version 0.9.7
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade plugin-br-pix-jd oci://ghcr.io/lerianstudio/plugin-br-pix-jd-helm -n midaz-plugins --version 0.9.7
```
