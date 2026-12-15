<!-- {% raw %} -->
# Helm Upgrade from v11.3.4 to v11.4.0

# Topics

- **[Features](#features)**
  - [1. OpenTelemetry Support for Caradhras (Opt-In)](#1-opentelemetry-support-for-caradhras-opt-in)
- **[Configuration Reference](#configuration-reference)**
  - [OpenTelemetry Configuration](#opentelemetry-configuration)
  - [Environment Variables](#environment-variables)
- **[Migration Guide](#migration-guide)**
  - [Step 1: Review Your Current Configuration](#step-1-review-your-current-configuration)
  - [Step 2: Enable OpenTelemetry for Caradhras (Optional)](#step-2-enable-opentelemetry-for-caradhras-optional)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

# Features

### 1. OpenTelemetry Support for Caradhras (Opt-In)

Version 11.4.0 introduces OpenTelemetry instrumentation for the caradhras component with an explicit opt-in mechanism that is independent of the global observability settings.

**What changed:**

New configuration fields have been added to `caradhras.configmap` to control OpenTelemetry telemetry and resource attributes:

| Setting | v11.3.4 | v11.4.0 |
|---------|---------|---------|
| `caradhras.configmap.ENABLE_TELEMETRY` | Not available | `"false"` (default, commented) |
| `caradhras.configmap.OTEL_RESOURCE_SERVICE_NAME` | Not available | `"caradhras"` (auto-rendered when telemetry enabled) |
| `caradhras.configmap.OTEL_LIBRARY_NAME` | Not available | `"github.com/LerianStudio/caradhras"` (auto-rendered when telemetry enabled) |
| `caradhras.configmap.OTEL_RESOURCE_DEPLOYMENT_ENVIRONMENT` | Not available | Derived from `ENV_NAME` or `global.env.name` (auto-rendered when telemetry enabled) |
| `caradhras.configmap.OTEL_EXPORTER_OTLP_ENDPOINT` | Not available | `""` (auto-rendered when telemetry enabled, injected by deployment template when `otel-collector-lerian.enabled`) |

**Why this matters:**

The caradhras component includes user-identifying information (login names, SSO username/display name) in the 4xx `problem.detail` field. When OpenTelemetry is enabled, lib-observability copies this detail onto server spans, which could expose sensitive user data in telemetry backends.

**Key design decisions:**

1. **Independent of `global.observability.enabled`:** Unlike auth/identity components, caradhras telemetry is **not** controlled by the global observability flag. This is intentional to prevent accidental exposure of user identifiers.

2. **Explicit opt-in required:** Operators must explicitly set `caradhras.configmap.ENABLE_TELEMETRY: "true"` to enable telemetry. The default is `"false"`.

3. **Privacy consideration:** With telemetry enabled, user identifiers from 4xx responses will be included in OpenTelemetry spans. Ensure your telemetry backend has appropriate access controls and data retention policies.

**Default behavior:**

OpenTelemetry telemetry for caradhras is **disabled by default**. The `ENABLE_TELEMETRY` key is commented out in values.yaml and defaults to `"false"` when not set. Existing installations will see no changes in their rendered manifests unless they explicitly opt in.

**Configuration structure:**

```yaml
caradhras:
  configmap:
    # ENABLE_TELEMETRY — OPT-IN for caradhras, through THIS key only (default "false";
    # global.observability.enabled is ignored for caradhras): with telemetry on, the 4xx
    # problem.detail, which names users, is copied onto spans. Set "true" here to opt in.
    # ENV_NAME here only feeds OTEL_RESOURCE_DEPLOYMENT_ENVIRONMENT
    # (it is not rendered as ENV_NAME). Keys also set in caradhras.extraEnvVars are not rendered here.
    # ENABLE_TELEMETRY: "true"
```

**Template changes:**

**Before (v11.3.4):**

```yaml
# templates/caradhras/configmap.yaml
data:
  # STREAMING_CLOUDEVENTS_SOURCE via caradhras.extraEnvVars below — a second
  # ConfigMap key with the same name is undefined behavior.
  STREAMING_CLOUDEVENTS_SOURCE: "caradhras"
  {{- with (include "plugin-access-manager.allowInsecureOtelConfigmap" (dict "context" $ "component" "caradhras") | trim) }}{{ . | nindent 2 }}{{ end }}
```

**After (v11.4.0):**

```yaml
# templates/caradhras/configmap.yaml
data:
  # STREAMING_CLOUDEVENTS_SOURCE via caradhras.extraEnvVars below — a second
  # ConfigMap key with the same name is undefined behavior.
  STREAMING_CLOUDEVENTS_SOURCE: "caradhras"
  # OPEN TELEMETRY -- OPT-IN through caradhras.configmap.ENABLE_TELEMETRY ONLY (default "false").
  # global.observability.enabled is deliberately NOT read here: it is the env-wide gate for
  # auth/identity, and with telemetry on lib-observability copies the 4xx problem.detail onto
  # the server span while caradhras puts user identifiers in that detail (login names, SSO
  # username/display name). The collector endpoint is injected by templates/caradhras/deployment.yaml
  # when otel-collector-lerian.enabled
  # (the container env wins over this ConfigMap). A key already set in
  # caradhras.extraEnvVars is not rendered here (a duplicate ConfigMap key is undefined).
  {{- $xev := .Values.caradhras.extraEnvVars | default dict }}
  {{- $otelKeys := list }}
  {{- range $k := list "OTEL_RESOURCE_SERVICE_NAME" "OTEL_LIBRARY_NAME" "OTEL_RESOURCE_DEPLOYMENT_ENVIRONMENT" "OTEL_EXPORTER_OTLP_ENDPOINT" }}
  {{- if and (not (hasKey $xev $k)) (or (ne $k "OTEL_RESOURCE_DEPLOYMENT_ENVIRONMENT") $envName (hasKey $ccm $k)) }}{{ $otelKeys = append $otelKeys $k }}{{ end }}
  {{- end }}
  {{- if $otelKeys }}
  {{- include "lerian-common.otel.envFlat" (dict
        "configmap" $ccm
        "keys" $otelKeys
        "defaults" (dict
          "OTEL_RESOURCE_SERVICE_NAME" "caradhras"
          "OTEL_LIBRARY_NAME" "github.com/LerianStudio/caradhras"
          "OTEL_RESOURCE_DEPLOYMENT_ENVIRONMENT" $envName
          "OTEL_EXPORTER_OTLP_ENDPOINT" "")) | nindent 2 }}
  {{- end }}
  {{- if not (hasKey $xev "ENABLE_TELEMETRY") }}
  ENABLE_TELEMETRY: {{ (hasKey $ccm "ENABLE_TELEMETRY" | ternary (index $ccm "ENABLE_TELEMETRY") "false") | toString | quote }}
  {{- end }}
  {{- with (include "plugin-access-manager.allowInsecureOtelConfigmap" (dict "context" $ "component" "caradhras") | trim) }}{{ . | nindent 2 }}{{ end }}
```

**Operational impact:**

- Existing installations will see no changes in rendered manifests (telemetry is disabled by default)
- No pod restarts or configuration changes are required unless you explicitly enable the feature
- The caradhras component will continue to function exactly as before without any configuration changes
- When enabled, OpenTelemetry environment variables are automatically configured based on the deployment environment

**Environment resolution:**

The `OTEL_RESOURCE_DEPLOYMENT_ENVIRONMENT` attribute is resolved from the first available source:

1. `caradhras.extraEnvVars.ENV_NAME`
2. `caradhras.extraEnvVars.ENVIRONMENT_NAME`
3. `caradhras.configmap.ENV_NAME`
4. `global.env.name`

If none of these are set, the `OTEL_RESOURCE_DEPLOYMENT_ENVIRONMENT` key is **not rendered** in the ConfigMap, and the caradhras binary uses its own internal environment detection.

> **Important:** The `ENV_NAME` key in `caradhras.configmap` is used **only** to populate `OTEL_RESOURCE_DEPLOYMENT_ENVIRONMENT`. It is not rendered as a separate `ENV_NAME` environment variable in the ConfigMap.

**Conflict resolution:**

If any OpenTelemetry environment variable is already set in `caradhras.extraEnvVars`, it will **not** be rendered in the ConfigMap (the extraEnvVars value takes precedence). This prevents duplicate ConfigMap keys, which have undefined behavior.

# Configuration Reference

### OpenTelemetry Configuration

The OpenTelemetry integration for caradhras is controlled through `caradhras.configmap` and requires explicit opt-in.

**Basic configuration:**

```yaml
caradhras:
  configmap:
    # Enable OpenTelemetry telemetry for caradhras
    ENABLE_TELEMETRY: "true"
```

**With custom environment name:**

```yaml
caradhras:
  configmap:
    ENABLE_TELEMETRY: "true"
    ENV_NAME: "production"
```

**Using global environment name:**

```yaml
global:
  env:
    name: "production"

caradhras:
  configmap:
    ENABLE_TELEMETRY: "true"
```

**Advanced: Override OpenTelemetry attributes:**

```yaml
caradhras:
  configmap:
    ENABLE_TELEMETRY: "true"
    OTEL_RESOURCE_SERVICE_NAME: "custom-caradhras-name"
    OTEL_LIBRARY_NAME: "github.com/MyOrg/caradhras-fork"
```

**Using extraEnvVars (takes precedence):**

```yaml
caradhras:
  extraEnvVars:
    ENABLE_TELEMETRY: "true"
    ENV_NAME: "staging"
    OTEL_RESOURCE_SERVICE_NAME: "caradhras-staging"
```

> **Note:** When using `caradhras.extraEnvVars`, those keys will **not** be duplicated in the ConfigMap. The extraEnvVars values take precedence.

### Environment Variables

#### New ConfigMap Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `ENABLE_TELEMETRY` | `"false"` | Set to `"true"` to enable OpenTelemetry instrumentation for caradhras (opt-in only, independent of `global.observability.enabled`) |
| `OTEL_RESOURCE_SERVICE_NAME` | `"caradhras"` | Service name for OpenTelemetry resource attributes (auto-rendered when `ENABLE_TELEMETRY` is enabled) |
| `OTEL_LIBRARY_NAME` | `"github.com/LerianStudio/caradhras"` | Library name for OpenTelemetry instrumentation (auto-rendered when `ENABLE_TELEMETRY` is enabled) |
| `OTEL_RESOURCE_DEPLOYMENT_ENVIRONMENT` | Derived from `ENV_NAME` or `global.env.name` | Deployment environment for OpenTelemetry resource attributes (auto-rendered when `ENABLE_TELEMETRY` is enabled and environment is configured) |
| `OTEL_EXPORTER_OTLP_ENDPOINT` | `""` | OTLP exporter endpoint (auto-rendered when `ENABLE_TELEMETRY` is enabled; injected by deployment template when `otel-collector-lerian.enabled`) |

> **Note:** All OpenTelemetry variables are only rendered in the ConfigMap when `ENABLE_TELEMETRY` is set to a truthy value (`"true"`, `"TRUE"`, `"True"`, `"1"`, `"t"`, `"T"`). If `ENABLE_TELEMETRY` is `"false"` or not set, no OpenTelemetry configuration is rendered.

# Migration Guide

### Step 1: Review Your Current Configuration

Before upgrading, verify that you are not accidentally setting any of the new OpenTelemetry configuration keys for caradhras.

**Check your current values.yaml:**

```bash
grep -E "ENABLE_TELEMETRY|OTEL_" values.yaml | grep -A 5 "caradhras:"
```

If this returns no results under the `caradhras:` section, you can proceed with the upgrade without any configuration changes.

> **Note:** If you have `global.observability.enabled: true`, this does **not** affect caradhras telemetry. Caradhras requires explicit opt-in via `caradhras.configmap.ENABLE_TELEMETRY`.

### Step 2: Enable OpenTelemetry for Caradhras (Optional)

OpenTelemetry telemetry for caradhras is **disabled by default**. Only follow this step if you want to enable the feature.

> **Warning:** Enabling telemetry will cause caradhras to include user-identifying information (login names, SSO usernames, display names) in OpenTelemetry spans via the 4xx `problem.detail` field. Ensure your telemetry backend has appropriate access controls, data retention policies, and compliance measures before enabling this feature.

#### Option 1: Enable with Default Configuration

**Configure the integration:**

```yaml
caradhras:
  configmap:
    ENABLE_TELEMETRY: "true"
```

This will automatically configure:
- `OTEL_RESOURCE_SERVICE_NAME: "caradhras"`
- `OTEL_LIBRARY_NAME: "github.com/LerianStudio/caradhras"`
- `OTEL_EXPORTER_OTLP_ENDPOINT: ""` (injected by deployment template when `otel-collector-lerian.enabled`)

The deployment environment will be derived from `global.env.name` if set, or omitted if not configured.

#### Option 2: Enable with Custom Environment

**Configure with explicit environment name:**

```yaml
caradhras:
  configmap:
    ENABLE_TELEMETRY: "true"
    ENV_NAME: "production"
```

Or use the global environment setting:

```yaml
global:
  env:
    name: "production"

caradhras:
  configmap:
    ENABLE_TELEMETRY: "true"
```

#### Option 3: Enable with Custom OpenTelemetry Attributes

**Override default service name or library name:**

```yaml
caradhras:
  configmap:
    ENABLE_TELEMETRY: "true"
    ENV_NAME: "production"
    OTEL_RESOURCE_SERVICE_NAME: "access-manager-caradhras"
    OTEL_LIBRARY_NAME: "github.com/MyOrg/caradhras-fork"
```

#### Option 4: Use extraEnvVars for Full Control

**Configure via extraEnvVars (takes precedence over configmap):**

```yaml
caradhras:
  extraEnvVars:
    ENABLE_TELEMETRY: "true"
    ENV_NAME: "staging"
    OTEL_RESOURCE_SERVICE_NAME: "caradhras-staging"
    OTEL_LIBRARY_NAME: "github.com/LerianStudio/caradhras"
```

> **Note:** When using `extraEnvVars`, the chart will not render duplicate keys in the ConfigMap. The extraEnvVars values take precedence.

#### Validation Checklist

Before deploying with telemetry enabled, verify:

- [ ] `ENABLE_TELEMETRY` is set to `"true"` (as a string)
- [ ] You have reviewed your telemetry backend's access controls and data retention policies
- [ ] You understand that user identifiers will be included in OpenTelemetry spans
- [ ] If using a custom environment name, it is set via `ENV_NAME` in `caradhras.configmap` or `caradhras.extraEnvVars`, or via `global.env.name`
- [ ] If overriding OpenTelemetry attributes, they are set in `caradhras.configmap` or `caradhras.extraEnvVars` (not both)

#### Disabling the Feature

To disable OpenTelemetry telemetry after enabling it:

```yaml
caradhras:
  configmap:
    ENABLE_TELEMETRY: "false"
```

Or remove the key entirely:

```yaml
caradhras:
  configmap:
    # ENABLE_TELEMETRY not set = feature disabled (default)
```

> **Note:** Disabling telemetry will stop caradhras from emitting OpenTelemetry spans. No other configuration changes are required.

# Preview changes before upgrading

```bash
helm diff upgrade plugin-access-manager oci://registry-1.docker.io/lerianstudio/plugin-access-manager -n midaz-plugins --version 11.4.0
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

# Command to upgrade

```bash
helm upgrade plugin-access-manager oci://registry-1.docker.io/lerianstudio/plugin-access-manager -n midaz-plugins --version 11.4.0
```
<!-- {% endraw %} -->
