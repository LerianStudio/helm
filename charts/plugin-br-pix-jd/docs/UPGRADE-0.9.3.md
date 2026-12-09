# Helm Upgrade from v0.9.2 to v0.9.3

## Topics

- **[Overview](#overview)**
- **[What Changed](#what-changed)**
- **[Migration Impact](#migration-impact)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This is a patch version bump from v0.9.2 to v0.9.3 of the `plugin-br-pix-jd` chart. The release updates the application version from 1.8.0 to 1.8.1 across all components (API, worker, and migrations), with no changes to chart templates, values structure, or configuration options.

| Setting | v0.9.2 | v0.9.3 |
|---------|--------|--------|
| Chart Version | 0.9.2 | 0.9.3 |
| App Version | 1.8.0 | 1.8.1 |
| API Image Tag | 1.8.0 | 1.8.1 |
| Worker Image Tag | 1.8.0 | 1.8.1 |
| Migrations Image Tag | 1.8.0 | 1.8.1 |

## What Changed

The upgrade from v0.9.2 to v0.9.3 contains only application version updates:

### Image Tag Updates

All three component images have been updated to version 1.8.1:

**API component:**

```yaml
api:
  image:
    repository: ghcr.io/lerianstudio/plugin-br-pix-jd
    tag: "1.8.1"  # Previously: "1.8.0"
```

**Worker component:**

```yaml
worker:
  image:
    repository: ghcr.io/lerianstudio/plugin-br-pix-jd-worker
    tag: "1.8.1"  # Previously: "1.8.0"
```

**Migrations component:**

```yaml
migrations:
  image:
    tag: "1.8.1"  # Previously: "1.8.0"
```

### What Did Not Change

- No changes to `values.yaml` structure or configuration options
- No changes to template files
- No changes to default configuration values
- No new features, deprecations, or breaking changes
- No changes to resource requests, limits, or probe configurations

This release maintains full compatibility with existing v0.9.2 deployments.

## Migration Impact

**No action required.** This upgrade can be applied directly to existing installations without configuration changes or manual intervention.

The upgrade will trigger a rolling update of the API and worker Deployments to pull the new 1.8.1 image tags. If the migrations Job is enabled (`migrations.enabled=true`), it will run with the 1.8.1 migrations image during the upgrade hook phase.

> **Note:** Since only image tags have changed, the upgrade will redeploy pods with the new application version. Existing configuration, secrets, and environment variables remain unchanged.

> **Important:** If you have explicitly pinned image tags in your `values.yaml` overrides (e.g., `api.image.tag: "1.8.0"`), you must update them to `"1.8.1"` or remove the override to inherit the new chart default. Otherwise, your deployment will continue running the old 1.8.0 images.

**Example values override to adopt new version:**

```yaml
api:
  image:
    tag: "1.8.1"

worker:
  image:
    tag: "1.8.1"

migrations:
  image:
    tag: "1.8.1"
```

Alternatively, remove explicit tag overrides to use the chart's `appVersion` default:

```yaml
api:
  image:
    tag: ""  # Falls back to .Chart.AppVersion (1.8.1)

worker:
  image:
    tag: ""

migrations:
  image:
    tag: ""
```

## Preview changes before upgrading

```bash
helm diff upgrade plugin-br-pix-jd oci://ghcr.io/lerianstudio/plugin-br-pix-jd-helm -n midaz-plugins --version 0.9.3
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade plugin-br-pix-jd oci://ghcr.io/lerianstudio/plugin-br-pix-jd-helm -n midaz-plugins --version 0.9.3
```
