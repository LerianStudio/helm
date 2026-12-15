<!-- {% raw %} -->
# Helm Upgrade from v3.2.0 to v3.3.0

## Topics

- **[Overview](#overview)**
- **[Features](#features)**
  - [1. Multi-provider support via ENABLED_PROVIDERS](#1-multi-provider-support-via-enabled_providers)
  - [2. Multi-tenant PCR rail bundle integration](#2-multi-tenant-pcr-rail-bundle-integration)
- **[Configuration Reference](#configuration-reference)**
- **[Migration Steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This guide covers the `plugin-br-payments` chart upgrade from `3.2.0` to `3.3.0`. The application version remains `1.8.0`; the chart bump to `3.3.0` is a minor release that introduces two new optional configuration flags: `ENABLED_PROVIDERS` for controlling which payment provider adapters are mounted at runtime, and `COLLECTIONS_PCR_RAIL_BUNDLE_ENABLED` for enabling multi-tenant PCR bearer token minting via the Access Manager of the tenant's br-sfn installation.

Both flags are optional. Existing deployments will continue to work without values changes; the application defaults to BTG provider support and single-tenant PCR authentication.

## Features

### 1. Multi-provider support via ENABLED_PROVIDERS

The chart now exposes the `ENABLED_PROVIDERS` environment variable, which controls which payment provider adapters the application mounts at startup. The value is a comma-separated list of provider names (e.g., `BTG`, `LERIAN`).

**Before (v3.2.0):**

The `ENABLED_PROVIDERS` variable was not exposed by the chart. The application always mounted the BTG provider adapter by default.

**After (v3.3.0):**

```yaml
{{- /* Providers this installation mounts, comma-separated (BTG, LERIAN). No chart
   default: unset, the app mounts BTG. LERIAN is the provider the collections
   module serves; the app refuses it without that module. */}}
{{- if hasKey $cm "ENABLED_PROVIDERS" }}
ENABLED_PROVIDERS: {{ index $cm "ENABLED_PROVIDERS" | quote }}
{{- end }}
```

**Operational impact:**

- If `app.configmap.ENABLED_PROVIDERS` is not set in your values overlay, the application will mount only the BTG provider adapter (application default behavior).
- If you set `app.configmap.ENABLED_PROVIDERS: "BTG,LERIAN"`, the application will mount both BTG and LERIAN provider adapters. The LERIAN provider requires the collections module to be enabled; the application will refuse to start if LERIAN is listed without the collections module.
- If you set `app.configmap.ENABLED_PROVIDERS: "BTG"`, the application will mount only the BTG provider adapter (explicit single-provider configuration).

**Configuration example:**

```yaml
app:
  configmap:
    # Optional: comma-separated list of provider adapters to mount (BTG, LERIAN)
    # Default (unset): BTG only
    ENABLED_PROVIDERS: "BTG,LERIAN"
```

> **Note:** The LERIAN provider is used by the collections module. If you enable LERIAN without the collections module, the application will fail to start. Verify that your deployment includes the collections module configuration before adding LERIAN to `ENABLED_PROVIDERS`.

> **Warning:** Changing `ENABLED_PROVIDERS` will trigger a rolling restart of the plugin pods. Plan the upgrade during a maintenance window if you are adding or removing providers.

### 2. Multi-tenant PCR rail bundle integration

The chart now exposes the `COLLECTIONS_PCR_RAIL_BUNDLE_ENABLED` environment variable, which enables multi-tenant PCR (Payment Collection Request) bearer token minting via the Access Manager of the tenant's br-sfn installation. This flag is only relevant for deployments that have `PLUGIN_AUTH_ENABLED` set to `true`.

**Before (v3.2.0):**

The `COLLECTIONS_PCR_RAIL_BUNDLE_ENABLED` variable was not exposed by the chart. The application always used single-tenant PCR authentication (application default: `false`).

**After (v3.3.0):**

```yaml
{{- /* Multi-tenant with PLUGIN_AUTH_ENABLED only. "true" mints the collections PCR
   bearer at the Access Manager of the tenant's br-sfn installation, from the
   Tenant Manager external credential br-sfn. No chart default (app default
   "false"). */}}
{{- if hasKey $cm "COLLECTIONS_PCR_RAIL_BUNDLE_ENABLED" }}
COLLECTIONS_PCR_RAIL_BUNDLE_ENABLED: {{ index $cm "COLLECTIONS_PCR_RAIL_BUNDLE_ENABLED" | quote }}
{{- end }}
```

**Operational impact:**

- If `app.configmap.COLLECTIONS_PCR_RAIL_BUNDLE_ENABLED` is not set in your values overlay, the application will use single-tenant PCR authentication (application default: `false`).
- If you set `app.configmap.COLLECTIONS_PCR_RAIL_BUNDLE_ENABLED: "true"`, the application will mint PCR bearer tokens at the Access Manager of the tenant's br-sfn installation, using the Tenant Manager external credential `br-sfn`. This requires `PLUGIN_AUTH_ENABLED: "true"` to be set.
- If you set `app.configmap.COLLECTIONS_PCR_RAIL_BUNDLE_ENABLED: "true"` without `PLUGIN_AUTH_ENABLED: "true"`, the flag will be ignored (multi-tenant PCR rail bundle is only active when plugin authentication is enabled).

**Configuration example:**

```yaml
app:
  configmap:
    # Required for multi-tenant PCR rail bundle
    PLUGIN_AUTH_ENABLED: "true"
    # Optional: enable multi-tenant PCR bearer token minting via Access Manager
    # Default (unset): false (single-tenant PCR authentication)
    COLLECTIONS_PCR_RAIL_BUNDLE_ENABLED: "true"
```

> **Important:** Multi-tenant PCR rail bundle integration requires the Tenant Manager external credential `br-sfn` to be configured in your br-sfn installation. Verify that the credential exists and is accessible by the Access Manager before enabling this flag.

> **Note:** This flag is only relevant for deployments that use the collections module with multi-tenant authentication. If you are running a single-tenant deployment or do not use the collections module, you do not need to set this flag.

## Configuration Reference

| Setting | v3.2.0 | v3.3.0 | Description |
|---------|--------|--------|-------------|
| `app.configmap.ENABLED_PROVIDERS` | not available | optional (no default) | Comma-separated list of provider adapters to mount (BTG, LERIAN). Application default: BTG only. |
| `app.configmap.COLLECTIONS_PCR_RAIL_BUNDLE_ENABLED` | not available | optional (no default) | Enable multi-tenant PCR bearer token minting via Access Manager. Application default: `false`. Requires `PLUGIN_AUTH_ENABLED: "true"`. |

### New environment variables

| Variable | Default | Description |
|----------|---------|-------------|
| `ENABLED_PROVIDERS` | unset (app mounts BTG) | Comma-separated list of payment provider adapters to mount at startup. Valid values: `BTG`, `LERIAN`. LERIAN requires the collections module. |
| `COLLECTIONS_PCR_RAIL_BUNDLE_ENABLED` | `false` | When `true`, mints PCR bearer tokens at the Access Manager of the tenant's br-sfn installation, using the Tenant Manager external credential `br-sfn`. Only active when `PLUGIN_AUTH_ENABLED` is `true`. |

## Migration Steps

1. **(Optional)** If you need to enable multiple payment providers, add `ENABLED_PROVIDERS` to your values overlay:

```yaml
app:
  configmap:
    ENABLED_PROVIDERS: "BTG,LERIAN"
```

2. **(Optional)** If you are running a multi-tenant deployment with `PLUGIN_AUTH_ENABLED: "true"` and need to enable PCR rail bundle integration, add `COLLECTIONS_PCR_RAIL_BUNDLE_ENABLED` to your values overlay:

```yaml
app:
  configmap:
    PLUGIN_AUTH_ENABLED: "true"
    COLLECTIONS_PCR_RAIL_BUNDLE_ENABLED: "true"
```

3. **(Optional)** If you are adding the LERIAN provider, verify that your deployment includes the collections module configuration. The application will refuse to start if LERIAN is listed in `ENABLED_PROVIDERS` without the collections module.

4. Preview the rendered diff with the helm-diff plugin (see [Preview changes before upgrading](#preview-changes-before-upgrading)).

5. Run the upgrade command during a maintenance window (see [Command to upgrade](#command-to-upgrade)).

6. Verify all pods are running and healthy after the upgrade:

```bash
kubectl get pods -n <namespace>
```

7. **(Optional)** If you enabled `ENABLED_PROVIDERS`, check the application logs to confirm the expected providers are mounted:

```bash
kubectl logs -n <namespace> -l app.kubernetes.io/name=plugin-br-payments-helm --tail=100 | grep -i provider
```

8. **(Optional)** If you enabled `COLLECTIONS_PCR_RAIL_BUNDLE_ENABLED`, check the application logs to confirm PCR bearer tokens are being minted via the Access Manager:

```bash
kubectl logs -n <namespace> -l app.kubernetes.io/name=plugin-br-payments-helm --tail=100 | grep -i "PCR\|rail bundle"
```

> **Note:** The upgrade triggers a rolling restart of the plugin pods only if you change `ENABLED_PROVIDERS` or `COLLECTIONS_PCR_RAIL_BUNDLE_ENABLED`. If you do not set these flags, the upgrade will not restart the pods (no ConfigMap changes).

## Preview changes before upgrading

```bash
helm diff upgrade my-payments oci://ghcr.io/lerianstudio/plugin-br-payments-helm --namespace midaz-plugins --version 3.3.0
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade my-payments oci://ghcr.io/lerianstudio/plugin-br-payments-helm --namespace midaz-plugins --version 3.3.0
```
<!-- {% endraw %} -->
