# Helm Upgrade from v3.4.6 to v3.4.7

## Topics

- **[Overview](#overview)**
- **[Fixes](#fixes)**
  - [1. Application Image Version Update](#1-application-image-version-update)
- **[Configuration Reference](#configuration-reference)**
  - [Updated Image Tag](#updated-image-tag)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

Chart **3.4.7** is a **patch release** that updates the default application image from **3.11.5** to **3.11.7**. This release contains bug fixes and minor improvements in the application layer. No configuration changes, breaking changes, or migration steps are required. The chart structure, templates, and schema remain unchanged.

## Fixes

### 1. Application Image Version Update

**What changed:**  
The default application image tag has been updated from `3.11.5` to `3.11.7`.

**Before (v3.4.6):**

| Setting | v3.4.6 |
|---------|--------|
| `appVersion` (Chart.yaml) | `3.11.5` |
| `bankTransfer.image.tag` (values.yaml) | `3.11.5` |

**After (v3.4.7):**

| Setting | v3.4.7 |
|---------|--------|
| `appVersion` (Chart.yaml) | `3.11.7` |
| `bankTransfer.image.tag` (values.yaml) | `3.11.7` |

**Why it matters:**  
Application version 3.11.7 includes bug fixes and stability improvements over 3.11.5. This is a routine maintenance update with no breaking changes or configuration requirements.

**Operational impact:**
- **Pod restarts:** The Deployment will roll out new pods with the updated image tag. Existing pods will be terminated and replaced according to the configured rolling update strategy (`maxUnavailable`, `maxSurge`).
- **Image pull:** Kubernetes will pull the `3.11.7` image from the configured registry. Ensure the image is available in your registry before upgrading.
- **Downtime:** With default rolling update settings, the upgrade should have no downtime. Monitor pod readiness during the rollout.

**Image override behavior:**  
If you have explicitly set `bankTransfer.image.tag` in your values overrides, your pinned version will continue to be used. The chart default change only affects deployments that rely on the chart's default image tag.

**Example: Check if you have an image tag override:**

```bash
helm get values plugin-br-bank-transfer -n midaz-plugins -o yaml | grep -A 2 "image:"
```

If the output shows an explicit `tag:` value under `bankTransfer.image`, your override will be preserved and the chart default will not apply.

## Configuration Reference

### Updated Image Tag

The default image tag for the bank-transfer application has been updated:

```yaml
bankTransfer:
  image:
    # -- Image repository
    repository: "lerianstudio/bank-transfer"
    # -- Image pull policy
    pullPolicy: IfNotPresent
    # -- Image tag used for deployment
    tag: "3.11.7"
```

| Field | v3.4.6 Default | v3.4.7 Default | Description |
|-------|----------------|----------------|-------------|
| `bankTransfer.image.tag` | `3.11.5` | `3.11.7` | Application image tag. Operators with explicit overrides will continue using their pinned version. |

**No action required** unless you want to adopt the new default image version. If you have pinned `bankTransfer.image.tag` to `3.11.5` in your values overrides and want to upgrade to `3.11.7`, update your override:

```yaml
bankTransfer:
  image:
    tag: "3.11.7"
```

Or remove the override to use the chart default:

```yaml
bankTransfer:
  image:
    # tag: "3.11.5"  # Remove this line to use chart default (3.11.7)
```

## Preview changes before upgrading

```bash
helm diff upgrade plugin-br-bank-transfer oci://registry-1.docker.io/lerianstudio/plugin-br-bank-transfer-helm -n midaz-plugins --version 3.4.7
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade plugin-br-bank-transfer oci://registry-1.docker.io/lerianstudio/plugin-br-bank-transfer-helm -n midaz-plugins --version 3.4.7
```
