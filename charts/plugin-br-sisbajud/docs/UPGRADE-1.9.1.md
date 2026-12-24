<!-- {% raw %} -->
# Helm Upgrade from v1.9.0 to v1.9.1

This guide covers the upgrade of the `plugin-br-sisbajud` Helm chart from version **1.9.0** to **1.9.1**. This is a patch release that updates documentation and validation logic to clarify support for stable v1.6.0+ images in multi-tenant deployments with permanent block features.

## Table of Contents

- **[Overview](#overview)**
- **[Fixes](#fixes)**
  - [1. Multi-Tenant Permanent Block Image Version Requirements](#1-multi-tenant-permanent-block-image-version-requirements)
  - [2. Multi-Tenant Midaz Connection Image Version Requirements](#2-multi-tenant-midaz-connection-image-version-requirements)
- **[Migration Steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

Version 1.9.1 is a patch release that corrects the minimum image version requirements for multi-tenant deployments using the permanent block feature and Midaz connection. The chart now recognizes that stable v1.6.0+ images support these features, in addition to the previously documented v2.0.0-beta.32+ pre-release images.

**What changed:**

| File | Change |
|------|--------|
| `Chart.yaml` | Chart version bumped from `1.9.0` to `1.9.1` |
| `values.yaml` | Documentation updated to reflect stable v1.6.0+ support for permanent block in multi-tenant mode |
| `values.schema.json` | Schema description updated to reflect stable v1.6.0+ support for permanent block in multi-tenant mode |
| `templates/_validate.tpl` | Validation logic updated to accept stable v1.6.0+ or pre-release v2.0.0-beta.32+ images for multi-tenant permanent block and Midaz connection |

**Migration impact:**

- **No action required** for most deployments
- Deployments using multi-tenant mode with permanent block enabled and stable v1.6.0+ images will no longer fail validation (previously only v2.0.0-beta.32+ was accepted)
- Deployments using multi-tenant mode with Midaz connection and stable v1.6.0+ images will no longer fail validation (previously only v2.0.0-beta.27+ was accepted)
- All existing `values.yaml` configurations remain valid

> **Note:** This release does not modify the application image version (`Chart.appVersion` remains unchanged). It only updates the chart's validation logic to correctly recognize stable v1.6.0+ images.

## Fixes

### 1. Multi-Tenant Permanent Block Image Version Requirements

The chart now correctly validates that stable v1.6.0+ images support the permanent result emitter in multi-tenant mode, in addition to the previously documented v2.0.0-beta.32+ pre-release images.

**What changed:**

In v1.9.0, the chart rejected stable images below v2.0.0 when using multi-tenant mode with the permanent block feature enabled, even though stable v1.6.0+ images support this feature.

**Configuration affected:**

This fix applies to deployments with all of the following conditions:

- `global.multiTenant.enabled: true` (or `sisbajud.configmap.MULTI_TENANT_ENABLED: "true"`)
- `global.streaming.enabled: true` (permanent block follows the stream)
- `sisbajud.mensageria.permanentBlockEnabled: true`
- `sisbajud.image.tag` is a stable v1.6.0+ image (e.g., `1.6.0`, `1.7.0`, `1.9.0`)

**Before (v1.9.0):**

The chart validation required pre-release v2.0.0-beta.32+ images:

```yaml
{{- if not (semverCompare ">=2.0.0-beta.32, != 2.0.0-rc.1" (trimPrefix "v" $pbTag)) -}}
{{- include $f (dict "msg" (printf "image tag %q refuses the boot with the permanent result emitter on (it follows the stream; the Mensageria permanent block needs it) and MULTI_TENANT_ENABLED=true." $pbTag) "set" "sisbajud.image.tag >= 2.0.0-beta.32 (not 2.0.0-rc.1), or sisbajud.mensageria.permanentBlockEnabled=false and global.streaming.enabled=false (only with no ACTIVE permanent and nothing owed to the court: app runbook, Turning it off)") -}}
{{- end -}}
```

**After (v1.9.1):**

The chart validation now accepts stable v1.6.0+ or pre-release v2.0.0-beta.32+ images:

```yaml
{{- if not (semverCompare ">=1.6.0 || >=2.0.0-beta.32, != 2.0.0-rc.1" (trimPrefix "v" $pbTag)) -}}
{{- include $f (dict "msg" (printf "image tag %q refuses the boot with the permanent result emitter on (it follows the stream; the Mensageria permanent block needs it) and MULTI_TENANT_ENABLED=true." $pbTag) "set" "sisbajud.image.tag >= 1.6.0 (stable) or 2.0.0-beta.32 (pre-release, not 2.0.0-rc.1), or sisbajud.mensageria.permanentBlockEnabled=false and global.streaming.enabled=false (only with no ACTIVE permanent and nothing owed to the court: app runbook, Turning it off)") -}}
{{- end -}}
```

**Operational impact:**

- Deployments using stable v1.6.0+ images with multi-tenant permanent block enabled will now pass validation
- Deployments using pre-release v2.0.0-beta.32+ images continue to work as before
- The v2.0.0-rc.1 pre-release image remains explicitly rejected (it predates the feature but sorts above beta.32)

**Documentation changes:**

The `values.yaml` comment for `sisbajud.mensageria.permanentBlockEnabled` now documents stable v1.6.0+ support:

**Before (v1.9.0):**

```yaml
# -- MENSAGERIA_PERMANENT_BLOCK_ENABLED (default false). true: permanent block
#    through the Mensageria. Needs global.streaming.enabled=true (written) and
#    brokers, global.auth.enabled, and the result emitter not "false".
#    Multi-tenant: one switch for every client, image >= 2.0.0-beta.32 (not
#    2.0.0-rc.1) and deploymentStrategy.type=Recreate (see the README).
permanentBlockEnabled: false
```

**After (v1.9.1):**

```yaml
# -- MENSAGERIA_PERMANENT_BLOCK_ENABLED (default false). true: permanent block
#    through the Mensageria. Needs global.streaming.enabled=true (written) and
#    brokers, global.auth.enabled, and the result emitter not "false".
#    Multi-tenant: one switch for every client, image >= 1.6.0 (stable) or >= 2.0.0-beta.32
#    (pre-release, not 2.0.0-rc.1) and deploymentStrategy.type=Recreate (see the README).
permanentBlockEnabled: false
```

The `values.schema.json` description for `sisbajud.mensageria.permanentBlockEnabled` is updated similarly:

**Before (v1.9.0):**

```
"description": "MENSAGERIA_PERMANENT_BLOCK_ENABLED (default false; needs global.streaming.enabled=true written and brokers, inbound auth on and the result emitter not false; multi-tenant also needs image >= 2.0.0-beta.32, not 2.0.0-rc.1). Never turns the stream on."
```

**After (v1.9.1):**

```
"description": "MENSAGERIA_PERMANENT_BLOCK_ENABLED (default false; needs global.streaming.enabled=true written and brokers, inbound auth on and the result emitter not false; multi-tenant also needs image >= 1.6.0 (stable) or >= 2.0.0-beta.32 (pre-release, not 2.0.0-rc.1)). Never turns the stream on."
```

### 2. Multi-Tenant Midaz Connection Image Version Requirements

The chart now correctly validates that stable v1.6.0+ images support the Midaz connection in multi-tenant mode, in addition to the previously documented v2.0.0-beta.27+ pre-release images.

**What changed:**

In v1.9.0, the chart rejected stable images below v2.0.0 when using multi-tenant mode with a Midaz connection, even though stable v1.6.0+ images support this feature.

**Configuration affected:**

This fix applies to deployments with all of the following conditions:

- `global.multiTenant.enabled: true` (or `sisbajud.configmap.MULTI_TENANT_ENABLED: "true"`)
- `sisbajud.midaz.baseUrl` is set (Midaz connection is required in multi-tenant mode)
- `sisbajud.image.tag` is a stable v1.6.0+ image (e.g., `1.6.0`, `1.7.0`, `1.9.0`)

**Before (v1.9.0):**

The chart validation required pre-release v2.0.0-beta.27+ images:

```yaml
{{- /* Images before 2.0.0-beta.27 refuse MIDAZ_BASE_URL with MULTI_TENANT_ENABLED=true. */ -}}
{{- $mtTag := $.Values.sisbajud.image.tag | default $.Chart.AppVersion | toString -}}
{{- $mtMin := "2.0.0-beta.27" -}}
{{- if not (regexMatch "^v?(0|[1-9][0-9]*)\\.(0|[1-9][0-9]*)\\.(0|[1-9][0-9]*)(-(alpha|beta|rc)\\.(0|[1-9][0-9]*))?$" $mtTag) -}}
{{- include $f (dict "msg" (printf "image tag %q is not in the canonical form vX.Y.Z[-(alpha|beta|rc).N], so the chart cannot verify it is >= %s (older images refuse MIDAZ_BASE_URL with MULTI_TENANT_ENABLED=true)." $mtTag $mtMin) "set" (printf "a canonical sisbajud.image.tag >= %s" $mtMin)) -}}
{{- else if semverCompare (printf "<%s" $mtMin) (trimPrefix "v" $mtTag) -}}
{{- include $f (dict "msg" (printf "image tag %q refuses MIDAZ_BASE_URL with MULTI_TENANT_ENABLED=true, and multi-tenant requires it." $mtTag) "set" (printf "sisbajud.image.tag >= %s" $mtMin)) -}}
{{- end -}}
```

**After (v1.9.1):**

The chart validation now accepts stable v1.6.0+ or pre-release v2.0.0-beta.27+ images:

```yaml
{{- /* Images before 1.6.0 (stable) and 2.0.0-beta.27 (pre-release) refuse MIDAZ_BASE_URL with
   MULTI_TENANT_ENABLED=true. ">=1.6.0" alone matches no pre-release. */ -}}
{{- $mtTag := $.Values.sisbajud.image.tag | default $.Chart.AppVersion | toString -}}
{{- $mtMin := "1.6.0 (stable) or 2.0.0-beta.27 (pre-release)" -}}
{{- if not (regexMatch "^v?(0|[1-9][0-9]*)\\.(0|[1-9][0-9]*)\\.(0|[1-9][0-9]*)(-(alpha|beta|rc)\\.(0|[1-9][0-9]*))?$" $mtTag) -}}
{{- include $f (dict "msg" (printf "image tag %q is not in the canonical form vX.Y.Z[-(alpha|beta|rc).N], so the chart cannot verify it is >= %s (older images refuse MIDAZ_BASE_URL with MULTI_TENANT_ENABLED=true)." $mtTag $mtMin) "set" (printf "a canonical sisbajud.image.tag >= %s" $mtMin)) -}}
{{- else if not (semverCompare ">=1.6.0 || >=2.0.0-beta.27" (trimPrefix "v" $mtTag)) -}}
{{- include $f (dict "msg" (printf "image tag %q refuses MIDAZ_BASE_URL with MULTI_TENANT_ENABLED=true, and multi-tenant requires it." $mtTag) "set" (printf "sisbajud.image.tag >= %s" $mtMin)) -}}
{{- end -}}
```

**Operational impact:**

- Deployments using stable v1.6.0+ images with multi-tenant mode and Midaz connection will now pass validation
- Deployments using pre-release v2.0.0-beta.27+ images continue to work as before
- The validation logic now uses a semver range (`>=1.6.0 || >=2.0.0-beta.27`) instead of a simple comparison to correctly handle both stable and pre-release versions

## Migration Steps

### For all deployments

No action is required. This is a patch release that corrects validation logic without changing any configuration requirements or behavior.

**If you are using multi-tenant mode with stable v1.6.0+ images:**

You can now upgrade without modifying your configuration. The chart will correctly validate your image version.

**If you previously worked around the validation error:**

If you were using a stable v1.6.0+ image and worked around the validation error by:

- Temporarily disabling permanent block (`sisbajud.mensageria.permanentBlockEnabled: false`)
- Temporarily disabling streaming (`global.streaming.enabled: false`)
- Using a pre-release v2.0.0-beta.32+ image instead of a stable image

You can now revert those workarounds and use your preferred stable v1.6.0+ image with the permanent block feature enabled.

**Example configuration (no changes needed):**

```yaml
global:
  multiTenant:
    enabled: true
  streaming:
    enabled: true

sisbajud:
  image:
    tag: "1.6.0"  # Now correctly validated
  midaz:
    baseUrl: "https://midaz.internal"
  mensageria:
    permanentBlockEnabled: true
```

## Preview changes before upgrading

```bash
helm diff upgrade plugin-br-sisbajud oci://ghcr.io/lerianstudio/plugin-br-sisbajud-helm -n sisbajud --version 1.9.1
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade plugin-br-sisbajud oci://ghcr.io/lerianstudio/plugin-br-sisbajud-helm -n sisbajud --version 1.9.1
```
<!-- {% endraw %} -->
