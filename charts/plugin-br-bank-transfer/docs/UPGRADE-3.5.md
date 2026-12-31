# Helm Upgrade from v3.4.9 to v3.5.0

## Topics

- **[Overview](#overview)**
- **[Breaking Changes](#breaking-changes)**
  - [Streaming Configuration Now Required for Application 4.0.0-beta.3+](#streaming-configuration-now-required-for-application-400-beta3)
  - [Validation Logic Changes](#validation-logic-changes)
- **[Configuration Reference](#configuration-reference)**
  - [Streaming Configuration Updates](#streaming-configuration-updates)
- **[Migration Steps](#migration-steps)**
  - [Step 1: Verify Current Streaming Configuration](#step-1-verify-current-streaming-configuration)
  - [Step 2: Configure Streaming (If Not Already Enabled)](#step-2-configure-streaming-if-not-already-enabled)
  - [Step 3: Validate Configuration Before Upgrade](#step-3-validate-configuration-before-upgrade)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

Version 3.5.0 is a minor release that introduces **mandatory streaming configuration validation** for application versions 4.0.0-beta.3 and later. The chart now enforces that streaming is properly configured before the application boots, preventing runtime failures. This release also updates the streaming configuration documentation and adds new template helpers to detect application version requirements.

**Key changes:**
- New validation logic that fails the Helm upgrade if streaming is not configured for application 4.0.0-beta.3+
- Enhanced streaming configuration handling with support for `bankTransfer.extraEnvVars` overrides
- Updated documentation in `values.yaml` clarifying streaming requirements for multi-tenant deployments
- New template helpers: `bank-transfer.streamingRequired` and `bank-transfer.isTrue`

> **Warning:** If you are running application version 4.0.0-beta.3 or later (or will be after this upgrade), you **must** have streaming properly configured. The chart will fail to render if streaming is not enabled or if required fields are missing.

## Breaking Changes

### Streaming Configuration Now Required for Application 4.0.0-beta.3+

**What changed:**  
The chart now detects when the application version is 4.0.0-beta.3 or later and enforces that streaming configuration is complete. Previously, the chart would render successfully even if streaming was not configured, leading to application boot failures at runtime.

**Why it matters:**  
Application version 4.0.0-beta.3 introduced a hard requirement for streaming configuration. Without this validation, operators could successfully deploy the chart but the application would fail to start, making troubleshooting difficult.

**Validation rules enforced:**

| Condition | Requirement | Error if not met |
|-----------|-------------|------------------|
| Application ≥ 4.0.0-beta.3 | `global.streaming.enabled=true` | "refuses to boot without streaming" |
| Application ≥ 4.0.0-beta.3, non-multi-tenant | `global.streaming.brokers` must be set | "refuses to boot without streaming" |
| Application ≥ 4.0.0-beta.3, multi-tenant | `global.multiTenant.enabled=true` (no broker required) | "refuses to boot without streaming" |
| Application ≥ 4.0.0-beta.3, `DEPLOYMENT_MODE=saas` | `global.streaming.tlsEnabled=true` | "refuses to boot with DEPLOYMENT_MODE=saas and no streaming TLS" |

**Operational impact:**  
- If you are running application version 4.0.0-beta.3 or later and streaming is not configured, the Helm upgrade will **fail** with a clear error message
- If you are running an older application version (< 4.0.0-beta.3), no action is required — the validation is skipped
- The chart checks the image tag from `bankTransfer.image.tag` (or `appVersion` if not overridden) to determine if validation is needed

> **Important:** The validation runs during `helm upgrade` or `helm install`, not at application runtime. You will see the error immediately when running Helm commands.

### Validation Logic Changes

**What changed:**  
The chart now respects `bankTransfer.extraEnvVars` when determining the final streaming configuration. Previously, only `bankTransfer.configmap` and `global.streaming` were considered.

**Before (v3.4.9):**  
The chart rendered `STREAMING_ENABLED` and other streaming variables from `bankTransfer.configmap` and `global.streaming`, but did not account for `bankTransfer.extraEnvVars` when validating configuration.

**After (v3.5.0):**  
For application versions ≥ 4.0.0-beta.3, the chart merges `bankTransfer.extraEnvVars` into the validation logic. Any `STREAMING_*` or `DEPLOYMENT_MODE` key in `extraEnvVars` takes precedence over `configmap` and `global.streaming` values.

**Why it matters:**  
Operators who set streaming configuration via `extraEnvVars` will now have those values validated correctly. The chart also avoids rendering duplicate keys when `extraEnvVars` contains a `STREAMING_*` variable.

**Example:**

```yaml
bankTransfer:
  extraEnvVars:
    STREAMING_ENABLED: "true"
    STREAMING_BROKERS: "kafka-broker:9092"
```

In v3.5.0, these values will:
1. Be included in the validation logic (for application ≥ 4.0.0-beta.3)
2. Not be duplicated in the ConfigMap (the chart renders them only in `extraEnvVars`)

## Configuration Reference

### Streaming Configuration Updates

**What changed:**  
The `global.streaming` documentation in `values.yaml` has been updated to clarify requirements for application version 4.0.0-beta.3 and later.

**Updated documentation excerpt:**

```yaml
global:
  streaming:
    # Required from application 4.0.0-beta.3. Multi-tenant needs no broker, and
    # tlsEnabled still renders there, from that version on. See README "Streaming".
    enabled: false
    brokers: ""
    tlsEnabled: false
    # ... other fields
```

**Key points:**
- **`enabled`**: Must be `true` for application 4.0.0-beta.3+
- **`brokers`**: Required for non-multi-tenant deployments (can be omitted if `global.multiTenant.enabled=true`)
- **`tlsEnabled`**: Renders even in multi-tenant mode from application 4.0.0-beta.3 onward; required when `DEPLOYMENT_MODE=saas`

**How streaming configuration is resolved:**

The chart uses the following precedence order (highest to lowest):

1. `bankTransfer.extraEnvVars.STREAMING_*` (for application ≥ 4.0.0-beta.3)
2. `bankTransfer.configmap.STREAMING_*`
3. `global.streaming.*`

> **Note:** The precedence rules apply to validation logic only for application versions ≥ 4.0.0-beta.3. For older versions, the chart renders values as it always has, without enforcing the precedence in validation.

## Migration Steps

### Step 1: Verify Current Streaming Configuration

Check your current values to determine if streaming is already configured:

```bash
helm get values plugin-br-bank-transfer -n midaz-plugins
```

Look for:
- `global.streaming.enabled`
- `global.streaming.brokers`
- `global.multiTenant.enabled`
- `bankTransfer.configmap.STREAMING_*`
- `bankTransfer.extraEnvVars.STREAMING_*`

### Step 2: Configure Streaming (If Not Already Enabled)

If you are running or upgrading to application version 4.0.0-beta.3 or later, ensure streaming is configured.

#### Option 1: Standard Deployment (Non-Multi-Tenant)

Set `global.streaming.enabled=true` and provide broker addresses:

```yaml
global:
  streaming:
    enabled: true
    brokers: "kafka-broker-1:9092,kafka-broker-2:9092"
    tlsEnabled: false  # Set to true if your Kafka cluster requires TLS
    saslMechanism: ""  # e.g., "PLAIN", "SCRAM-SHA-256", "SCRAM-SHA-512"
    saslUsername: ""
```

If TLS is enabled, you must also provide the CA certificate via `bankTransfer.secrets`:

```yaml
bankTransfer:
  secrets:
    STREAMING_TLS_CA_CERT: |
      -----BEGIN CERTIFICATE-----
      ... your CA certificate ...
      -----END CERTIFICATE-----
```

If SASL authentication is required, provide the password:

```yaml
bankTransfer:
  secrets:
    STREAMING_SASL_PASSWORD: "your-sasl-password"
```

#### Option 2: Multi-Tenant Deployment

Enable multi-tenant mode and streaming (no broker required):

```yaml
global:
  multiTenant:
    enabled: true
  streaming:
    enabled: true
    tlsEnabled: true  # Required if DEPLOYMENT_MODE=saas
```

#### Option 3: Override via extraEnvVars

If you prefer to set streaming configuration via `extraEnvVars`:

```yaml
bankTransfer:
  extraEnvVars:
    STREAMING_ENABLED: "true"
    STREAMING_BROKERS: "kafka-broker:9092"
    STREAMING_TLS_ENABLED: "false"
```

> **Important:** For application versions ≥ 4.0.0-beta.3, keys in `extraEnvVars` take precedence over `configmap` and `global.streaming` during validation. The chart will not render duplicate keys in the ConfigMap.

### Step 3: Validate Configuration Before Upgrade

Before running the upgrade, verify that your configuration will pass validation:

1. Check the application version you are running or will be running after the upgrade:

```bash
helm get values plugin-br-bank-transfer -n midaz-plugins -o yaml | grep -E 'tag:|appVersion'
```

2. If the version is 4.0.0-beta.3 or later, ensure:
   - `global.streaming.enabled=true` (or `STREAMING_ENABLED: "true"` in `extraEnvVars`)
   - For non-multi-tenant: `global.streaming.brokers` is set (or `STREAMING_BROKERS` in `extraEnvVars`)
   - For multi-tenant: `global.multiTenant.enabled=true`
   - If `DEPLOYMENT_MODE=saas`: `global.streaming.tlsEnabled=true` (or `STREAMING_TLS_ENABLED: "true"` in `extraEnvVars`)

3. Run a dry-run to catch validation errors before applying:

```bash
helm upgrade plugin-br-bank-transfer oci://registry-1.docker.io/lerianstudio/plugin-br-bank-transfer-helm -n midaz-plugins --version 3.5.0 --dry-run
```

If the dry-run fails with a message like "refuses to boot without streaming", review your streaming configuration and correct any missing fields.

## Preview changes before upgrading

```bash
helm diff upgrade plugin-br-bank-transfer oci://registry-1.docker.io/lerianstudio/plugin-br-bank-transfer-helm -n midaz-plugins --version 3.5.0
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade plugin-br-bank-transfer oci://registry-1.docker.io/lerianstudio/plugin-br-bank-transfer-helm -n midaz-plugins --version 3.5.0
```
