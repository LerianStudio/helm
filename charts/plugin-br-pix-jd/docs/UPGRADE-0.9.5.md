# Helm Upgrade from v0.9.4 to v0.9.5

## Topics

- **[Overview](#overview)**
- **[Application Version Update](#application-version-update)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This is a **patch release** that updates the application version from 1.8.2 to 1.9.0 across all components. The chart version increments from 0.9.4 to 0.9.5.

| Setting | v0.9.4 | v0.9.5 |
|---------|--------|--------|
| Chart Version | 0.9.4 | 0.9.5 |
| App Version | 1.8.2 | 1.9.0 |
| API Image Tag | 1.8.2 | 1.9.0 |
| Worker Image Tag | 1.8.2 | 1.9.0 |
| Migrations Image Tag | 1.8.2 | 1.9.0 |

This release contains no changes to chart templates, values structure, or configuration options. The upgrade only updates the container image tags to pull the latest application version.

## Application Version Update

The upgrade bumps the application version from 1.8.2 to 1.9.0 across all three components:

### 1. API Component

The API image tag is updated to 1.9.0:

**Before (v0.9.4):**

```yaml
api:
  image:
    repository: ghcr.io/lerianstudio/plugin-br-pix-jd
    tag: "1.8.2"
    pullPolicy: IfNotPresent
```

**After (v0.9.5):**

```yaml
api:
  image:
    repository: ghcr.io/lerianstudio/plugin-br-pix-jd
    tag: "1.9.0"
    pullPolicy: IfNotPresent
```

### 2. Worker Component

The worker image tag is updated to 1.9.0:

**Before (v0.9.4):**

```yaml
worker:
  image:
    repository: ghcr.io/lerianstudio/plugin-br-pix-jd-worker
    tag: "1.8.2"
    pullPolicy: IfNotPresent
```

**After (v0.9.5):**

```yaml
worker:
  image:
    repository: ghcr.io/lerianstudio/plugin-br-pix-jd-worker
    tag: "1.9.0"
    pullPolicy: IfNotPresent
```

### 3. Migrations Component

The migrations image tag is updated to 1.9.0:

**Before (v0.9.4):**

```yaml
migrations:
  image:
    tag: "1.8.2"
    pullPolicy: IfNotPresent
```

**After (v0.9.5):**

```yaml
migrations:
  image:
    tag: "1.9.0"
    pullPolicy: IfNotPresent
```

> **Note:** The migrations image version must match the application version to ensure schema compatibility. This upgrade maintains that alignment by updating all three components to 1.9.0.

### Migration Impact

**No configuration changes required.** If you have not explicitly pinned image tags in your `values.yaml`, the upgrade will automatically pull version 1.9.0 for all components.

If you have pinned tags explicitly, update them to 1.9.0:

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

> **Important:** The upgrade will trigger a rolling restart of the API deployment and a recreation of the worker deployment (if enabled). The migrations job will run during the upgrade hook phase to apply any schema changes included in version 1.9.0.

## Preview changes before upgrading

```bash
helm diff upgrade plugin-br-pix-jd oci://ghcr.io/lerianstudio/plugin-br-pix-jd-helm -n midaz-plugins --version 0.9.5
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade plugin-br-pix-jd oci://ghcr.io/lerianstudio/plugin-br-pix-jd-helm -n midaz-plugins --version 0.9.5
```
