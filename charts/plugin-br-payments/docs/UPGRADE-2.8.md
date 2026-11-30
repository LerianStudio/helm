<!-- {% raw %} -->
# Helm Upgrade from v2.7.2 to v2.8.0

## Topics

- **[Overview](#overview)**
- **[Features](#features)**
  - [1. New accounting routes source configuration](#1-new-accounting-routes-source-configuration)
  - [2. New systemplane integration flag](#2-new-systemplane-integration-flag)
- **[Configuration Changes](#configuration-changes)**
- **[Migration Steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This guide covers the `plugin-br-payments` chart upgrade from `2.7.2` to `2.8.0`. The application version remains `1.6.0`; the chart bump to `2.8.0` is a minor release that introduces two new optional configuration flags for accounting routes source selection and systemplane integration enablement.

This upgrade requires no operator action beyond running the upgrade command. Existing deployments will continue to work without values changes. Both new configuration flags are optional and will only be set in the ConfigMap if explicitly provided in your values overlay.

## Features

### 1. New accounting routes source configuration

The chart now supports an optional `ACCOUNTING_ROUTES_SOURCE` environment variable that allows operators to configure where the plugin fetches accounting route definitions. This flag is rendered in the ConfigMap only when explicitly set in `app.configmap`.

**Template change (v2.8.0):**

```yaml
{{- if hasKey $cm "ACCOUNTING_ROUTES_SOURCE" }}
ACCOUNTING_ROUTES_SOURCE: {{ index $cm "ACCOUNTING_ROUTES_SOURCE" | quote }}
{{- end }}
```

**Operational impact:**

By default, the plugin uses its built-in accounting routes source. If your deployment requires a custom source (e.g., an external configuration service or a different internal endpoint), you can now configure it via this flag.

**Example values override:**

```yaml
app:
  configmap:
    ACCOUNTING_ROUTES_SOURCE: "https://config-service.example.com/routes"
```

> **Note:** This flag is optional. If not set, the plugin will use its default accounting routes source as configured in the application binary.

| Flag | Default | Description |
|------|---------|-------------|
| `ACCOUNTING_ROUTES_SOURCE` | not set | URL or identifier for the accounting routes configuration source |

### 2. New systemplane integration flag

The chart now supports an optional `SYSTEMPLANE_ENABLED` environment variable that allows operators to enable or disable systemplane integration. This flag is rendered in the ConfigMap only when explicitly set in `app.configmap`.

**Template change (v2.8.0):**

```yaml
{{- if hasKey $cm "SYSTEMPLANE_ENABLED" }}
SYSTEMPLANE_ENABLED: {{ index $cm "SYSTEMPLANE_ENABLED" | quote }}
{{- end }}
```

**Operational impact:**

By default, systemplane integration is controlled by the application's internal logic. If your deployment requires explicit control over systemplane integration (e.g., to disable it in specific environments or enable it for testing), you can now configure it via this flag.

**Example values override:**

```yaml
app:
  configmap:
    SYSTEMPLANE_ENABLED: "true"
```

> **Note:** This flag is optional. If not set, the plugin will use its default systemplane integration behavior as configured in the application binary. The value should be a string representation of a boolean (`"true"` or `"false"`).

| Flag | Default | Description |
|------|---------|-------------|
| `SYSTEMPLANE_ENABLED` | not set | Enable or disable systemplane integration (`"true"` or `"false"`) |

## Configuration Changes

| Setting | v2.7.2 | v2.8.0 |
|---------|--------|--------|
| `app.configmap.ACCOUNTING_ROUTES_SOURCE` | not available | optional |
| `app.configmap.SYSTEMPLANE_ENABLED` | not available | optional |

No existing configuration values were modified or removed. The two new flags are optional and will only appear in the rendered ConfigMap if explicitly set in your values overlay.

## Migration Steps

1. Review your current deployment to determine if you need to set either of the new optional flags:
   - `ACCOUNTING_ROUTES_SOURCE`: Set this if you require a custom accounting routes configuration source
   - `SYSTEMPLANE_ENABLED`: Set this if you need explicit control over systemplane integration

2. **(Optional)** If you want to configure either flag, update your values overlay:

```yaml
app:
  configmap:
    # Optional: custom accounting routes source
    ACCOUNTING_ROUTES_SOURCE: "https://config-service.example.com/routes"
    # Optional: explicit systemplane integration control
    SYSTEMPLANE_ENABLED: "true"
```

3. Run the upgrade command during a maintenance window (see [Command to upgrade](#command-to-upgrade)).

4. Verify all pods are running and healthy after the upgrade:

```bash
kubectl get pods -n <namespace>
```

5. **(Optional)** If you configured either of the new flags, verify they appear in the ConfigMap:

```bash
kubectl get configmap -n <namespace> -l app.kubernetes.io/name=plugin-br-payments -o yaml | grep -E 'ACCOUNTING_ROUTES_SOURCE|SYSTEMPLANE_ENABLED'
```

6. Check service logs to confirm the plugin is using the configured values (if set):

```bash
kubectl logs -n <namespace> -l app.kubernetes.io/name=plugin-br-payments --tail=100
```

> **Important:** The upgrade triggers a rolling restart of the plugin pods. Depending on your replica count and readiness probe configuration, this may cause brief request handling interruptions.

## Preview changes before upgrading

```bash
helm diff upgrade my-payments oci://ghcr.io/lerianstudio/plugin-br-payments-helm --namespace midaz-plugins --version 2.8.0
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade my-payments oci://ghcr.io/lerianstudio/plugin-br-payments-helm --namespace midaz-plugins --version 2.8.0
```
<!-- {% endraw %} -->
