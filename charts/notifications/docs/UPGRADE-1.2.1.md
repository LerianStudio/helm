<!-- {% raw %} -->
# Helm Upgrade from v1.2.0 to v1.2.1

## Topics

- **[Overview](#overview)**
- **[Changes](#changes)**
  - [1. Application version promoted to stable](#1-application-version-promoted-to-stable)
  - [2. Swagger delimiter configuration removed](#2-swagger-delimiter-configuration-removed)
- **[Configuration Changes](#configuration-changes)**
- **[Migration Steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This guide covers the `notifications` chart upgrade from `1.2.0` to `1.2.1`. This is a **patch** release that promotes the application version from beta to stable (`1.2.0-beta.6` → `1.2.0`) and removes two Swagger-related configuration variables that are no longer needed by the application.

No action is required before or after the upgrade unless you have explicitly overridden `config.SWAGGER_LEFT_DELIM` or `config.SWAGGER_RIGHT_DELIM` in your values.

## Changes

### 1. Application version promoted to stable

The `appVersion` field in `Chart.yaml` has been updated from `1.2.0-beta.6` to `1.2.0`, indicating that the application has moved out of beta and into a stable release.

| Setting | v1.2.0 | v1.2.1 |
|---------|--------|--------|
| `appVersion` | `1.2.0-beta.6` | `1.2.0` |

#### Impact

- The container image tag will change from `1.2.0-beta.6` to `1.2.0` (unless you have overridden `image.tag` in your values).
- All pods (`api`, `worker-email`, `worker-sms`, `worker-webhook`) will restart once during the upgrade to pull the new stable image.
- The stable `1.2.0` release contains the same functionality as `1.2.0-beta.6`; this is a version label change only.

### 2. Swagger delimiter configuration removed

The following two environment variables have been removed from `values.yaml`:

```yaml
# Removed in v1.2.1:
SWAGGER_LEFT_DELIM: "{{"
SWAGGER_RIGHT_DELIM: "}}"
```

These variables were used to configure custom delimiters for Swagger template rendering. The application no longer requires or uses these settings; the Swagger documentation generator now uses fixed delimiters internally.

#### Impact

- If you have **not** overridden these values in your custom values file, no action is required. The variables will simply disappear from the ConfigMap.
- If you **have** overridden `config.SWAGGER_LEFT_DELIM` or `config.SWAGGER_RIGHT_DELIM` in your values, you should remove those overrides. The application will ignore them if present, but keeping them serves no purpose.

**Before (v1.2.0):**

```yaml
config:
  SWAGGER_TITLE: "Notifications"
  SWAGGER_VERSION: "1.0.0"
  SWAGGER_BASE_PATH: "/"
  SWAGGER_LEFT_DELIM: "{{"
  SWAGGER_RIGHT_DELIM: "}}"
```

**After (v1.2.1):**

```yaml
config:
  SWAGGER_TITLE: "Notifications"
  SWAGGER_VERSION: "1.0.0"
  SWAGGER_BASE_PATH: "/"
```

> **Note:** The remaining Swagger configuration variables (`SWAGGER_TITLE`, `SWAGGER_VERSION`, `SWAGGER_BASE_PATH`) are unchanged and continue to work as before.

## Configuration Changes

Summary of `values.yaml` and chart impact:

| Category | Detail |
|----------|--------|
| Changed | `appVersion` updated from `1.2.0-beta.6` to `1.2.0` |
| Removed | `config.SWAGGER_LEFT_DELIM` |
| Removed | `config.SWAGGER_RIGHT_DELIM` |

## Migration Steps

1. **Review your custom values file.** If you have overridden `config.SWAGGER_LEFT_DELIM` or `config.SWAGGER_RIGHT_DELIM`, remove those lines. They are no longer used by the application.

2. **Preview the rendered diff** using the helm-diff plugin (see [Preview changes before upgrading](#preview-changes-before-upgrading)). Verify that:
   - The image tag changes from `1.2.0-beta.6` to `1.2.0`
   - The two Swagger delimiter variables are removed from the ConfigMap
   - No other unexpected changes appear

3. **Run the upgrade.** The migrations Job will run as a `pre-upgrade` hook, then all Deployments will roll once to pick up the new stable image.

4. **Verify the rollout:**

```bash
kubectl rollout status -n notifications deploy/<api-deployment-name>
kubectl rollout status -n notifications deploy/<worker-email-deployment-name>
kubectl rollout status -n notifications deploy/<worker-sms-deployment-name>
kubectl rollout status -n notifications deploy/<worker-webhook-deployment-name>
```

## Preview changes before upgrading

```bash
helm diff upgrade notifications oci://registry-1.docker.io/lerianstudio/notifications-helm --version 1.2.1 -n notifications
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade notifications oci://registry-1.docker.io/lerianstudio/notifications-helm --version 1.2.1 -n notifications
```
<!-- {% endraw %} -->
