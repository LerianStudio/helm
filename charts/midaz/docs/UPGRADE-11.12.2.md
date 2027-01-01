# Helm Upgrade from v11.12.1 to v11.12.2

## Topics

- **[Overview](#overview)**
- **[Fixes](#fixes)**
  - [1. Application version bump to 4.9.0](#1-application-version-bump-to-490)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This is a patch release that updates the Midaz application components from version `4.8.0` to `4.9.0`. The chart version increments from `11.12.1` to `11.12.2`.

| Component | v11.12.1 | v11.12.2 |
|-----------|----------|----------|
| Chart version | 11.12.1 | 11.12.2 |
| App version | 4.8.0 | 4.9.0 |
| Ledger image tag | 4.8.0 | 4.9.0 |
| Tracer image tag | 4.8.0 | 4.9.0 |
| Ledger migrations image tag | 4.8.0 | 4.9.0 |
| Tracer migrations image tag | 4.8.0 | 4.9.0 |

This upgrade requires no configuration changes or operator action beyond running the upgrade command. For application-level changes, refer to the Midaz changelog.

## Fixes

### 1. Application version bump to 4.9.0

The Midaz application components have been updated from version `4.8.0` to `4.9.0` across all services.

**Image tag changes:**

| Service | v11.12.1 | v11.12.2 |
|---------|----------|----------|
| ledger.image.tag | 4.8.0 | 4.9.0 |
| tracer.image.tag | 4.8.0 | 4.9.0 |
| midaz-ledger-migrations.image.tag | 4.8.0 | 4.9.0 |
| midaz-tracer-migrations.image.tag | 4.8.0 | 4.9.0 |

**Before (v11.12.1):**

```yaml
ledger:
  image:
    tag: "4.8.0"

tracer:
  image:
    tag: "4.8.0"

midaz-ledger-migrations:
  image:
    tag: 4.8.0

midaz-tracer-migrations:
  image:
    tag: 4.8.0
```

**After (v11.12.2):**

```yaml
ledger:
  image:
    tag: "4.9.0"

tracer:
  image:
    tag: "4.9.0"

midaz-ledger-migrations:
  image:
    tag: 4.9.0

midaz-tracer-migrations:
  image:
    tag: 4.9.0
```

This is a patch release that includes bug fixes and improvements. The upgrade will trigger a rolling restart of the ledger and tracer pods to deploy the new image versions. Migration jobs will also run with the updated image tags.

> **Note:** If you have pinned image tags in your values overrides, update them to `4.9.0` or remove the override to use the chart default.

## Preview changes before upgrading

```bash
helm diff upgrade midaz oci://registry-1.docker.io/lerianstudio/midaz-helm -n midaz --version 11.12.2
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade midaz oci://registry-1.docker.io/lerianstudio/midaz-helm -n midaz --version 11.12.2
```
