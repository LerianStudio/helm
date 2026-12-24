# Helm Upgrade from v1.7.0 to v1.8.0

This guide covers the upgrade of the `plugin-br-sisbajud` Helm chart from version **1.7.0** to **1.8.0**. This is a minor release that introduces optional integration with the TED plugin (plugin-br-ted-lerian) for external judicial transfers in multi-tenant installations.

## Table of Contents

- **[Overview](#overview)**
- **[Features](#features)**
  - [1. TED Plugin Integration](#1-ted-plugin-integration)
- **[Configuration Reference](#configuration-reference)**
  - [TED Plugin Configuration](#ted-plugin-configuration)
  - [Environment Variables](#environment-variables)
- **[Migration Steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

Version 1.8.0 introduces optional support for the TED plugin (plugin-br-ted-lerian), which handles external judicial transfers (TED - Transferência Eletrônica Disponível) in multi-tenant SISBAJUD installations. This integration is opt-in and only affects deployments where the application image includes TED plugin support.

**What changed:**

| Component | Change |
|-----------|--------|
| `values.yaml` | Added `sisbajud.ted.baseUrl` configuration block |
| `templates/_env.tpl` | Added `TED_BASE_URL` environment variable emission |
| `templates/_validate.tpl` | Added validation for `TED_BASE_URL` format |
| `values.schema.json` | Added `TED_BASE_URL` to accepted ConfigMap keys |

**Migration impact:**

- **No action required** for existing deployments
- The TED plugin integration is **optional** and disabled by default
- Application images without TED plugin support will ignore the configuration
- All existing `values.yaml` configurations remain valid

## Features

### 1. TED Plugin Integration

The chart now supports optional integration with the TED plugin (plugin-br-ted-lerian) for handling external judicial transfers in multi-tenant environments.

**Key characteristics:**

- **Optional feature**: Only enabled when `sisbajud.ted.baseUrl` is set
- **Image compatibility**: Application images without TED plugin support ignore this configuration
- **HTTPS required**: The TED plugin base URL must use HTTPS protocol
- **Multi-tenant only**: This feature is designed for multi-tenant SISBAJUD installations

**When to use TED plugin integration:**

| Scenario | Use TED Plugin | Reason |
|----------|----------------|--------|
| Multi-tenant SISBAJUD with external transfers | Yes | TED plugin handles judicial transfers across tenant boundaries |
| Single-tenant deployment | No | External transfers not applicable |
| Application image without TED support | No | Feature not available in the application |
| Development/testing without TED service | No | TED service not deployed |

**Configuration example:**

```yaml
sisbajud:
  ted:
    baseUrl: "https://ted.internal.example.com"
```

**Validation rules:**

The chart validates the TED base URL when set:

- Must use HTTPS protocol (HTTP is rejected)
- Must include a hostname
- Must not include path, query, or fragment components
- AVP placeholders (e.g., `<path:...>`) are allowed for ArgoCD Vault Plugin integration

**Invalid configurations:**

```yaml
# ❌ HTTP protocol not allowed
sisbajud:
  ted:
    baseUrl: "http://ted.internal.example.com"

# ❌ Missing hostname
sisbajud:
  ted:
    baseUrl: "https://"

# ❌ Includes path component
sisbajud:
  ted:
    baseUrl: "https://ted.internal.example.com/api"
```

**Valid configurations:**

```yaml
# ✅ HTTPS with hostname
sisbajud:
  ted:
    baseUrl: "https://ted.internal.example.com"

# ✅ HTTPS with port
sisbajud:
  ted:
    baseUrl: "https://ted.internal.example.com:8443"

# ✅ AVP placeholder for ArgoCD Vault Plugin
sisbajud:
  ted:
    baseUrl: "<path:secret/data/sisbajud#ted_base_url>"
```

## Configuration Reference

### TED Plugin Configuration

The chart introduces a new configuration block for TED plugin integration:

| Flag | Default | Description |
|------|---------|-------------|
| `sisbajud.ted.baseUrl` | `""` (empty, feature disabled) | TED plugin base URL (HTTPS). When blank, the `TED_BASE_URL` environment variable is not emitted. |

**Configuration block structure:**

```yaml
sisbajud:
  ted:
    # -- TED plugin (plugin-br-ted-lerian): the external judicial transfer of a
    #    multi-tenant install. Only an app image with that feature reads it.
    baseUrl: ""
```

**To enable TED plugin integration:**

```yaml
sisbajud:
  ted:
    baseUrl: "https://ted.internal.example.com"
```

**To disable TED plugin integration (default):**

```yaml
sisbajud:
  ted:
    baseUrl: ""
```

> **Note:** When `sisbajud.ted.baseUrl` is empty or not set, the `TED_BASE_URL` environment variable is not added to the application container. This is the default behavior and maintains backward compatibility with v1.7.0.

### Environment Variables

The chart now emits the following additional environment variable when configured:

| Variable | Source | Description | Emitted When |
|----------|--------|-------------|--------------|
| `TED_BASE_URL` | `sisbajud.ted.baseUrl` | TED plugin HTTPS endpoint for external judicial transfers | `sisbajud.ted.baseUrl` is not empty |

**Environment variable emission:**

The `TED_BASE_URL` variable is emitted in the executor configuration section of the ConfigMap, immediately after the `EXECUTOR_ORDER_SWEEP_ENABLED` variable:

**Before (v1.7.0):**

```yaml
# --- Executor: result processing -----------------------------------------------
EXECUTOR_RESULT_MAX_ATTEMPTS: "12"
EXECUTOR_ORDER_SWEEP_ENABLED: "false"
# --- Direct channel: drainer alarms + permanent-block switch -------------------
EXECUTOR_DIRECT_DRAINER_INFRA_ALARM_THRESHOLD: "3"
```

**After (v1.8.0):**

```yaml
# --- Executor: result processing -----------------------------------------------
EXECUTOR_RESULT_MAX_ATTEMPTS: "12"
EXECUTOR_ORDER_SWEEP_ENABLED: "false"
# --- Executor: TED plugin (external judicial transfer; emitted only when set) --
TED_BASE_URL: "https://ted.internal.example.com"
# --- Direct channel: drainer alarms + permanent-block switch -------------------
EXECUTOR_DIRECT_DRAINER_INFRA_ALARM_THRESHOLD: "3"
```

> **Important:** The `TED_BASE_URL` variable is only emitted when `sisbajud.ted.baseUrl` is set to a non-empty value. If the value is empty (default), the variable is not added to the ConfigMap.

**Schema changes:**

The `values.schema.json` now accepts `TED_BASE_URL` as a valid key in the `sisbajud.configmap` object. This allows operators to override the environment variable directly via the ConfigMap if needed (advanced use case):

```yaml
sisbajud:
  configmap:
    TED_BASE_URL: "https://ted-override.example.com"
```

> **Note:** Setting `TED_BASE_URL` via `sisbajud.configmap` bypasses the validation rules applied to `sisbajud.ted.baseUrl`. Use `sisbajud.ted.baseUrl` for standard configuration to ensure proper validation.

## Migration Steps

This upgrade requires no mandatory migration steps. The TED plugin integration is optional and disabled by default.

**For operators who do NOT need TED plugin integration:**

1. No action required. Upgrade to v1.8.0 using your existing `values.yaml` configuration.

**For operators who want to enable TED plugin integration:**

1. Verify that your application image includes TED plugin support (check release notes or image documentation).

2. Obtain the TED plugin service HTTPS endpoint from your infrastructure team.

3. Add the TED plugin configuration to your `values.yaml`:

```yaml
sisbajud:
  ted:
    baseUrl: "https://ted.internal.example.com"
```

4. Validate the configuration before upgrading:

```bash
helm template plugin-br-sisbajud oci://ghcr.io/lerianstudio/plugin-br-sisbajud-helm \
  --version 1.8.0 \
  -n sisbajud \
  -f values.yaml \
  --validate
```

5. Verify that the `TED_BASE_URL` environment variable appears in the rendered ConfigMap:

```bash
helm template plugin-br-sisbajud oci://ghcr.io/lerianstudio/plugin-br-sisbajud-helm \
  --version 1.8.0 \
  -n sisbajud \
  -f values.yaml \
  | grep -A 2 "TED_BASE_URL"
```

6. Proceed with the upgrade (see [Command to upgrade](#command-to-upgrade)).

> **Warning:** If you set `sisbajud.ted.baseUrl` to an invalid value (non-HTTPS URL, missing hostname, or URL with path components), the chart will fail to render with a validation error. Review the error message and correct the configuration before retrying the upgrade.

## Preview changes before upgrading

```bash
helm diff upgrade plugin-br-sisbajud oci://ghcr.io/lerianstudio/plugin-br-sisbajud-helm -n sisbajud --version 1.8.0
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade plugin-br-sisbajud oci://ghcr.io/lerianstudio/plugin-br-sisbajud-helm -n sisbajud --version 1.8.0
```
