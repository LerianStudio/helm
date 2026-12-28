<!-- {% raw %} -->
# Helm Upgrade from v11.10.0 to v11.11.0

## Topics

- **[Features](#features)**
  - [1. Application version upgrade to 4.8.0](#1-application-version-upgrade-to-480)
  - [2. Machine-to-machine authentication configuration](#2-machine-to-machine-authentication-configuration)
  - [3. YAML formatting improvements](#3-yaml-formatting-improvements)
- **[Configuration Reference](#configuration-reference)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Features

### 1. Application version upgrade to 4.8.0

The midaz application version has been upgraded from 4.7.0 to 4.8.0, affecting the ledger, tracer, and migration components.

| Component | v11.10.0 | v11.11.0 |
|-----------|----------|----------|
| `appVersion` | `4.7.0` | `4.8.0` |
| `ledger.image.tag` | `4.7.0` | `4.8.0` |
| `tracer.image.tag` | `4.7.0` | `4.8.0` |
| `midaz-ledger-migrations.image.tag` | `4.7.0` | `4.8.0` |
| `midaz-tracer-migrations.image.tag` | `4.7.0` | `4.8.0` |

**Why this matters:**

This is a minor version upgrade that includes new features and improvements in the midaz application. All core components (ledger, tracer, and their respective migration runners) are updated to maintain version consistency across the deployment.

**After (v11.11.0):**

```yaml
ledger:
  image:
    repository: lerianstudio/midaz-ledger
    pullPolicy: IfNotPresent
    tag: "4.8.0"

tracer:
  image:
    repository: lerianstudio/midaz-tracer
    pullPolicy: Always
    tag: "4.8.0"

midaz-ledger-migrations:
  image:
    tag: 4.8.0

midaz-tracer-migrations:
  image:
    tag: 4.8.0
```

> **Note:** This upgrade will trigger pod restarts for both the ledger and tracer deployments due to the image tag changes. The ledger and tracer services will be briefly unavailable during the rolling update. Migration jobs will use the new image tag on their next execution.

#### Action required

No action is required unless you have pinned specific image tags in your values overrides. If you have explicitly set `ledger.image.tag`, `tracer.image.tag`, or migration image tags to older versions, remove those overrides or update them to `4.8.0` to receive the latest features and fixes:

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

### 2. Machine-to-machine authentication configuration

Two new environment variables have been added to the ledger ConfigMap to control machine-to-machine (M2M) authentication behavior: `AUTH_M2M_INVERSION_ENABLED` and `AUTH_M2M_PRODUCT_FORWARD_ENABLED`.

| Setting | v11.10.0 | v11.11.0 |
|---------|----------|----------|
| `ledger.configmap.AUTH_M2M_INVERSION_ENABLED` | (not available) | `false` (default) |
| `ledger.configmap.AUTH_M2M_PRODUCT_FORWARD_ENABLED` | (not available) | `false` (default) |

**Why this matters:**

These configuration options provide control over M2M authentication flows in the ledger service:

- **`AUTH_M2M_INVERSION_ENABLED`**: Controls whether M2M authentication inversion is enabled, allowing alternative authentication patterns for machine-to-machine communication
- **`AUTH_M2M_PRODUCT_FORWARD_ENABLED`**: Controls whether product context is forwarded in M2M authentication requests, enabling product-scoped authentication flows

Both features are disabled by default to maintain backward compatibility with existing authentication behavior.

**After (v11.11.0):**

The ledger ConfigMap template now includes:

```yaml
data:
  AUTH_M2M_INVERSION_ENABLED: {{ .Values.ledger.configmap.AUTH_M2M_INVERSION_ENABLED | default "false" | quote }}
  AUTH_M2M_PRODUCT_FORWARD_ENABLED: {{ .Values.ledger.configmap.AUTH_M2M_PRODUCT_FORWARD_ENABLED | default "false" | quote }}
```

> **Important:** Because the ledger Deployment includes a `checksum/config` annotation, adding these new environment variables will trigger a ledger pod restart on upgrade, even if you accept the default values.

#### Action required

No action is required to accept the default behavior (both features disabled). If you need to enable M2M authentication features for your workload, set the values in your values override:

```yaml
ledger:
  configmap:
    AUTH_M2M_INVERSION_ENABLED: "true"
    AUTH_M2M_PRODUCT_FORWARD_ENABLED: "true"
```

> **Note:** Changes to these values after the initial upgrade will automatically trigger ledger pod restarts due to the ConfigMap checksum annotation. Consult your midaz application documentation to understand the implications of enabling these features before changing them from the default.

### 3. YAML formatting improvements

The chart includes minor YAML formatting improvements in the `postgresql.auth.existingSecret` and `mongodb.auth.existingSecret` template expressions, removing unnecessary line breaks for better readability.

**Before (v11.10.0):**

```yaml
postgresql:
  auth:
    existingSecret: '{{ if eq .Chart.Name "postgresql" }}{{ include "common.names.fullname"
      . }}{{ end }}'

mongodb:
  auth:
    existingSecret: '{{ if eq .Chart.Name "mongodb" }}{{ include "common.names.fullname"
      . }}{{ end }}'
```

**After (v11.11.0):**

```yaml
postgresql:
  auth:
    existingSecret: '{{ if eq .Chart.Name "postgresql" }}{{ include "common.names.fullname" . }}{{ end }}'

mongodb:
  auth:
    existingSecret: '{{ if eq .Chart.Name "mongodb" }}{{ include "common.names.fullname" . }}{{ end }}'
```

**Why this matters:**

This is a cosmetic change that improves the readability of the values.yaml file. The template expressions remain functionally identical — they still conditionally reference the subchart's fullname when the chart is deployed as a standalone PostgreSQL or MongoDB chart. This change has no operational impact and does not affect rendered manifests or deployed resources.

#### Action required

No action is required. This change does not affect chart behavior or require any configuration updates.

## Configuration Reference

### New ledger configuration fields

| Field | Default | Description |
|-------|---------|-------------|
| `ledger.configmap.AUTH_M2M_INVERSION_ENABLED` | `"false"` | Controls whether M2M authentication inversion is enabled. When enabled, allows alternative authentication patterns for machine-to-machine communication. |
| `ledger.configmap.AUTH_M2M_PRODUCT_FORWARD_ENABLED` | `"false"` | Controls whether product context is forwarded in M2M authentication requests. When enabled, enables product-scoped authentication flows. |

### Updated image tags

| Field | Previous Default | New Default | Description |
|-------|------------------|-------------|-------------|
| `ledger.image.tag` | `"4.7.0"` | `"4.8.0"` | Ledger service image tag |
| `tracer.image.tag` | `"4.7.0"` | `"4.8.0"` | Tracer service image tag |
| `midaz-ledger-migrations.image.tag` | `4.7.0` | `4.8.0` | Ledger migration runner image tag |
| `midaz-tracer-migrations.image.tag` | `4.7.0` | `4.8.0` | Tracer migration runner image tag |

## Preview changes before upgrading

```bash
helm diff upgrade midaz oci://registry-1.docker.io/lerianstudio/midaz-helm -n midaz --version 11.11.0
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade midaz oci://registry-1.docker.io/lerianstudio/midaz-helm -n midaz --version 11.11.0
```
<!-- {% endraw %} -->
