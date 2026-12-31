<!-- {% raw %} -->
# Helm Upgrade from v11.11.1 to v11.12.0

## Topics

- **[Features](#features)**
  - [1. Authentication address validation](#1-authentication-address-validation)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Features

### 1. Authentication address validation

The chart now validates that authentication is properly configured when enabled. A new template helper `midaz.validateAuthAddress` ensures that when `PLUGIN_AUTH_ENABLED=true`, the corresponding authentication host variable is not empty.

**Why this matters:**

Older Midaz images may silently skip token checks if authentication discovery is disabled or fails at startup when the auth address is empty. Newer images may refuse to start entirely. This validation catches misconfigurations at render time, preventing deployments that would result in CrashLoopBackOff or, worse, security gaps where requests bypass authentication.

**What changed:**

The validation is applied to three services:

| Service | Host Variable | Validated Condition |
|---------|--------------|---------------------|
| ledger | `PLUGIN_AUTH_HOST` | When `PLUGIN_AUTH_ENABLED=true` |
| crm | `PLUGIN_AUTH_ADDRESS` | When `PLUGIN_AUTH_ENABLED=true` |
| tracer | `PLUGIN_AUTH_ADDRESS` | When `PLUGIN_AUTH_ENABLED=true` |

The validation checks the final merged environment (ConfigMap values merged with `extraEnvVars`). If authentication is enabled but the host variable is empty, the render fails with a descriptive error message that identifies the misconfiguration and suggests remediation.

**Before (v11.11.1):**

The chart rendered the authentication configuration without validation. An empty auth host with authentication enabled would deploy successfully but could result in runtime failures or security issues.

**CRM ConfigMap (v11.11.1):**

```yaml
data:
  PLUGIN_AUTH_ADDRESS: {{ include "lerian-common.globalValue" (dict "context" $ "configmap" $cm "block" "auth" "field" "host" "nativeKey" "PLUGIN_AUTH_ADDRESS" "default" "http://plugin-access-manager-auth:4000") | quote }}
  PLUGIN_AUTH_ENABLED: {{ include "lerian-common.globalValue" (dict "context" $ "configmap" $cm "block" "auth" "field" "enabled" "nativeKey" "PLUGIN_AUTH_ENABLED" "default" "false") | quote }}
```

**After (v11.12.0):**

The chart captures the rendered authentication variables and validates them before emitting the ConfigMap.

**CRM ConfigMap (v11.12.0):**

```yaml
data:
  {{- $authHost := include "lerian-common.globalValue" (dict "context" $ "configmap" $cm "block" "auth" "field" "host" "nativeKey" "PLUGIN_AUTH_ADDRESS" "default" "http://plugin-access-manager-auth:4000") }}
  {{- $authEnabled := include "lerian-common.globalValue" (dict "context" $ "configmap" $cm "block" "auth" "field" "enabled" "nativeKey" "PLUGIN_AUTH_ENABLED" "default" "false") }}
  PLUGIN_AUTH_ADDRESS: {{ $authHost | quote }}
  PLUGIN_AUTH_ENABLED: {{ $authEnabled | quote }}
  {{- include "midaz.validateAuthAddress" (dict "name" "crm" "hostKey" "PLUGIN_AUTH_ADDRESS" "env" (dict "PLUGIN_AUTH_ENABLED" $authEnabled "PLUGIN_AUTH_ADDRESS" $authHost) "configmap" $cm "extra" .Values.crm.extraEnvVars) }}
```

**Ledger ConfigMap (v11.12.0):**

```yaml
data:
  {{- $authEnv := include "lerian-common.auth.env" (dict "context" $ "configmap" $cm "hostKey" "PLUGIN_AUTH_HOST") }}
  {{- $authEnv | nindent 2 }}
  {{- include "midaz.validateAuthAddress" (dict "name" "ledger" "hostKey" "PLUGIN_AUTH_HOST" "env" ($authEnv | fromYaml) "configmap" $cm "extra" .Values.ledger.extraEnvVars) }}
```

**Tracer ConfigMap (v11.12.0):**

```yaml
data:
  {{- $authEnv := include "lerian-common.auth.env" (dict "context" $ "configmap" $cm "hostKey" "PLUGIN_AUTH_ADDRESS" "hostDefault" "http://plugin-access-manager-auth:4000") }}
  {{- $authEnv | nindent 2 }}
  {{- include "midaz.validateAuthAddress" (dict "name" "tracer" "hostKey" "PLUGIN_AUTH_ADDRESS" "env" ($authEnv | fromYaml) "configmap" $cm "extra" .Values.tracer.extraEnvVars) }}
```

**Operational impact:**

If you have authentication enabled (`PLUGIN_AUTH_ENABLED=true`) but the auth host is not configured, the upgrade will fail at render time with an error message like:

```
ledger: authentication is on (PLUGIN_AUTH_ENABLED=true) but PLUGIN_AUTH_HOST is empty: Set global.auth.host to the Access Manager address.
```

or

```
crm: authentication is on (PLUGIN_AUTH_ENABLED=true) but PLUGIN_AUTH_ADDRESS is empty: Remove the empty crm.extraEnvVars.PLUGIN_AUTH_ADDRESS override so the configured Access Manager address can apply.
```

The error message identifies the specific service, the missing variable, and suggests the appropriate fix based on where the misconfiguration originates (global settings, service configmap, or extraEnvVars).

#### Action required

**If authentication is disabled:**

No action is required. The validation only runs when `PLUGIN_AUTH_ENABLED=true`.

**If authentication is enabled:**

Ensure the authentication host is properly configured. The chart provides multiple configuration paths:

**Option 1: Global authentication configuration (recommended)**

Set the authentication host globally for all services:

```yaml
global:
  auth:
    enabled: true
    host: "http://plugin-access-manager-auth:4000"
```

**Option 2: Per-service configuration**

Override the authentication host for specific services via their configmap:

```yaml
ledger:
  configmap:
    PLUGIN_AUTH_HOST: "http://my-auth-service:4000"

crm:
  configmap:
    PLUGIN_AUTH_ADDRESS: "http://my-auth-service:4000"

tracer:
  configmap:
    PLUGIN_AUTH_ADDRESS: "http://my-auth-service:4000"
```

**Option 3: Remove empty overrides**

If you have an empty override in `extraEnvVars` or `configmap` that is preventing the global or default value from applying, remove it:

```yaml
# Remove empty overrides like these:
ledger:
  extraEnvVars:
    PLUGIN_AUTH_HOST: ""  # Remove this line

crm:
  configmap:
    PLUGIN_AUTH_ADDRESS: ""  # Remove this line
```

> **Important:** The validation checks the final merged environment. An empty value in `extraEnvVars` will override a non-empty value from the configmap or global settings, causing the validation to fail. Remove any empty overrides to allow the configured address to apply.

**Verification:**

After configuring the authentication host, verify the configuration will render successfully:

```bash
helm template midaz oci://registry-1.docker.io/lerianstudio/midaz-helm --version 11.12.0 -n midaz -f your-values.yaml
```

If the render succeeds without errors, the authentication configuration is valid.

## Preview changes before upgrading

```bash
helm diff upgrade midaz oci://registry-1.docker.io/lerianstudio/midaz-helm -n midaz --version 11.12.0
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade midaz oci://registry-1.docker.io/lerianstudio/midaz-helm -n midaz --version 11.12.0
```
<!-- {% endraw %} -->
