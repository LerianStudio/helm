# Helm Upgrade from v0.9.1 to v0.9.2

## Topics

- **[Overview](#overview)**
- **[What Changed](#what-changed)**
  - [1. Chart Version Bump](#1-chart-version-bump)
- **[Migration Impact](#migration-impact)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This is a **patch release** that increments the chart version from 0.9.1 to 0.9.2. No application version, configuration, or template changes are included in this release.

| Setting | v0.9.1 | v0.9.2 |
|---------|--------|--------|
| Chart Version | 0.9.1 | 0.9.2 |
| App Version | 1.8.0 | 1.8.0 |

## What Changed

### 1. Chart Version Bump

The chart version has been incremented from `0.9.1` to `0.9.2` in `Chart.yaml`. The application version remains unchanged at `1.8.0`.

**Before (v0.9.1):**

```yaml
version: 0.9.1
appVersion: "1.8.0"
```

**After (v0.9.2):**

```yaml
version: 0.9.2
appVersion: "1.8.0"
```

**Operational impact:**

- No image tags are updated — the API, worker, and migrations components continue to use the same `1.8.0` images
- No configuration changes are required in your `values.yaml`
- No pod restarts will occur unless you have modified other values during the upgrade

> **Note:** This release contains only chart metadata changes. It is safe to apply without reviewing configuration or planning downtime.

## Migration Impact

**No action required.** This upgrade can be applied directly to existing installations without any configuration changes or operational impact.

The upgrade will:

1. Update the chart metadata in the Helm release
2. **Not** modify any deployed resources (Deployments, ConfigMaps, Services, etc.)
3. **Not** trigger pod restarts or migrations

> **Important:** If you have customized your `values.yaml` or use `--set` flags, ensure you pass them again during the upgrade to preserve your configuration.

## Preview changes before upgrading

```bash
helm diff upgrade plugin-br-pix-jd oci://ghcr.io/lerianstudio/plugin-br-pix-jd-helm -n midaz-plugins --version 0.9.2
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade plugin-br-pix-jd oci://ghcr.io/lerianstudio/plugin-br-pix-jd-helm -n midaz-plugins --version 0.9.2
```
