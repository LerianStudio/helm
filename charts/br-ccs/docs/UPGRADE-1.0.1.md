# Helm Upgrade from v1.0.0 to v1.0.1

## Topics

- **[Overview](#overview)**
- **[New observability configuration](#new-observability-configuration)**
  - [1. ALLOW_INSECURE_OTEL environment variable](#1-allow_insecure_otel-environment-variable)
  - [2. Configuration precedence](#2-configuration-precedence)
  - [3. Default behavior](#3-default-behavior)
- **[Migration scenarios](#migration-scenarios)**
  - [Scenario 1: Telemetry disabled (default)](#scenario-1-telemetry-disabled-default)
  - [Scenario 2: Telemetry enabled with node-local collector](#scenario-2-telemetry-enabled-with-node-local-collector)
  - [Scenario 3: Custom ALLOW_INSECURE_OTEL reason](#scenario-3-custom-allow_insecure_otel-reason)
  - [Scenario 4: Explicit refusal of insecure OTLP](#scenario-4-explicit-refusal-of-insecure-otlp)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

Chart version 1.0.1 is a **patch release** that adds configuration support for the `ALLOW_INSECURE_OTEL` environment variable. This variable controls whether the application accepts plaintext OTLP exports to a node-local collector when telemetry is enabled in production environments.

**No breaking changes.** Existing installations with telemetry disabled are unaffected. Installations with telemetry enabled gain automatic support for the plaintext node-local collector pattern without requiring configuration changes.

| Aspect | v1.0.0 | v1.0.1 |
|--------|--------|--------|
| Chart version | 1.0.0 | 1.0.1 |
| App version | 1.1.2 | 1.1.2 (unchanged) |
| Breaking changes | N/A | None |
| New configuration fields | N/A | `global.observability.allowInsecureOtel`, `brCcs.configmap.ALLOW_INSECURE_OTEL` |
| New environment variables | N/A | `ALLOW_INSECURE_OTEL` (conditional) |

## New observability configuration

### 1. ALLOW_INSECURE_OTEL environment variable

With `brCcs.configmap.ENABLE_TELEMETRY: "true"`, the chart configures the pod to export OTLP telemetry to `$(HOST_IP):4317` — a plaintext connection to the collector on the pod's own node. With only `global.observability.enabled: true`, the chart does not point the pod at that collector: set `global.observability.otlpEndpoint`, because an omitted endpoint stays empty. The `lib-observability` library (v1.1.0+) refuses plaintext OTLP exports in production unless the `ALLOW_INSECURE_OTEL` environment variable contains a reason string explaining why the insecure transport is acceptable.

In that node-local case chart 1.0.1 sets this variable automatically, preventing application startup failures in production environments.

| Environment Variable | Purpose | Set By |
|---------------------|---------|--------|
| `ALLOW_INSECURE_OTEL` | Reason string allowing plaintext OTLP to node-local collector | Chart (ConfigMap + Deployment) |

### 2. Configuration precedence

The chart resolves the `ALLOW_INSECURE_OTEL` value using the following precedence chain:

1. **`brCcs.extraEnvVars.ALLOW_INSECURE_OTEL`** — legacy direct environment variable override (highest priority; chart skips its own entry)
2. **`brCcs.configmap.ALLOW_INSECURE_OTEL`** — component-level configuration
3. **`global.observability.allowInsecureOtel`** — umbrella-level configuration for multi-component deployments
4. **Chart default** — `"node-local collector on the pod's own node"` (lowest priority)

**Null vs empty string semantics:**

- **`null`** (or omitted key) — unset; falls through to the next precedence level
- **`""`** (empty string) — explicit refusal; stops the precedence chain and prevents plaintext OTLP (application refuses to start with telemetry enabled in production)
- **`"false"`**, **`"0"`**, **`"no"`**, **`"off"`** (any letter case) — also a refusal: the `lib-observability` in image 1.1.2 treats them like `""`. It ignores spaces around the value, so a value of only spaces also refuses. Any other value is a reason string

> **Important:** Setting `allowInsecureOtel: ""` explicitly refuses the plaintext exporter. The application will fail to start in production if telemetry is enabled and the collector endpoint has no scheme (the node-local pattern). Use this only when migrating to a secure collector endpoint.

### 3. Default behavior

**Before (v1.0.0):**

The chart did not set `ALLOW_INSECURE_OTEL`. Applications using `lib-observability` v1.1.0+ with telemetry enabled in production would fail to start with an error about refusing insecure OTLP exports.

**After (v1.0.1):**

The chart automatically sets `ALLOW_INSECURE_OTEL` on the container when `brCcs.configmap.ENABLE_TELEMETRY` is `"true"` (the node-local case), using the resolved value from the precedence chain. The ConfigMap includes the key only when a modeled setting is present (component or global level).

**ConfigMap rendering (v1.0.1):**

```yaml
# Rendered only when brCcs.configmap.ALLOW_INSECURE_OTEL or 
# global.observability.allowInsecureOtel is explicitly set (non-null)
data:
  ALLOW_INSECURE_OTEL: "node-local collector on the pod's own node"
```

**Deployment environment (v1.0.1):**

```yaml
# Rendered when brCcs.configmap.ENABLE_TELEMETRY is "true", unless
# brCcs.extraEnvVars already provides ALLOW_INSECURE_OTEL
env:
  - name: OTEL_EXPORTER_OTLP_ENDPOINT
    value: "$(HOST_IP):4317"
  - name: ALLOW_INSECURE_OTEL
    value: "node-local collector on the pod's own node"
```

## Migration scenarios

### Scenario 1: Telemetry disabled (default)

**Current configuration (v1.0.0):**

```yaml
global:
  observability:
    enabled: false  # or omitted (default)
```

**Action required:** None. The `ALLOW_INSECURE_OTEL` variable is not rendered when telemetry is disabled.

**Result after upgrade:** No configuration changes; no new environment variables.

---

### Scenario 2: Telemetry enabled with node-local collector

**Current configuration (v1.0.0):**

```yaml
brCcs:
  configmap:
    ENABLE_TELEMETRY: "true"  # the chart points the pod at $(HOST_IP):4317
global:
  observability:
    deploymentEnvironment: "production"
```

`global.observability.enabled: true` alone does not select the node-local collector, and the automatic reason below does not apply to it. With it, set `global.observability.otlpEndpoint`, because an omitted endpoint stays empty. Use an `https://` endpoint. For a plaintext endpoint (`http://` or no scheme), also set `global.observability.allowInsecureOtel` to your reason, or the application refuses to start in production.

**Known issue in v1.0.0:** Application fails to start in production with error about refusing insecure OTLP.

**Action required:** Upgrade to v1.0.1. No values changes needed.

**Result after upgrade:** Chart automatically sets `ALLOW_INSECURE_OTEL: "node-local collector on the pod's own node"` in the Deployment environment. Application starts successfully.

---

### Scenario 3: Custom ALLOW_INSECURE_OTEL reason

**Use case:** Organization policy requires a specific justification string for plaintext OTLP exports.

**Recommended configuration (v1.0.1):**

```yaml
brCcs:
  configmap:
    ENABLE_TELEMETRY: "true"  # the chart points the pod at $(HOST_IP):4317
global:
  observability:
    deploymentEnvironment: "production"
    allowInsecureOtel: "approved by security team ticket SEC-12345 for node-local daemonset collector"
```

**Alternative component-level override:**

```yaml
brCcs:
  configmap:
    ENABLE_TELEMETRY: "true"
    ALLOW_INSECURE_OTEL: "approved by security team ticket SEC-12345 for node-local daemonset collector"
```

**Result:** The custom reason string is set in both ConfigMap and Deployment environment, satisfying `lib-observability` requirements while providing audit trail.

---

### Scenario 4: Explicit refusal of insecure OTLP

**Use case:** Migrating to a secure collector endpoint (e.g., `https://collector.example.com:4317`) and want to ensure no plaintext fallback occurs. The application exports OTLP over gRPC, so the endpoint is the gRPC port of the collector.

Coming from Scenario 2 or 3, first remove these keys from your values: `brCcs.configmap.ENABLE_TELEMETRY` (remove it; `"false"` turns telemetry off), `brCcs.configmap.ALLOW_INSECURE_OTEL` and `brCcs.configmap.OTEL_EXPORTER_OTLP_ENDPOINT`. Remove the same names from `brCcs.extraEnvVars`. Also remove `brCcs.configmap.OTEL_RESOURCE_DEPLOYMENT_ENVIRONMENT`, which wins over `global.observability.deploymentEnvironment`. `brCcs.configmap.ENV_NAME` must be `production` or `staging`; read the next two paragraphs before you change or remove it. Do not set either name in `brCcs.extraEnvVars`. While `brCcs.configmap.ENABLE_TELEMETRY` is `"true"`, the chart sets the endpoint of the container to `$(HOST_IP):4317`, and that wins over `global.observability.otlpEndpoint`.

With an `https://` endpoint, `ENV_NAME` decides between TLS and plaintext. The telemetry deployment environment does not: it only decides whether a plaintext start is refused. Image 1.1.2 uses TLS only when `ENV_NAME` is `production` (the chart default) or `staging`. With `uat` or a development name it connects in plaintext, although the endpoint says `https://`. An empty `ALLOW_INSECURE_OTEL` stops that only when the telemetry deployment environment is `production` or `prod`: the application then refuses to start. With any other deployment environment it starts and sends telemetry in plaintext.

`ENV_NAME` decides more than telemetry, so check the rest of your values before you change it. With `production`, which the chart also uses when the key is absent, the application refuses to start without `TRUSTED_PROXIES`, `CORS_ALLOWED_ORIGINS` and the PostgreSQL password, or with `POSTGRES_SSLMODE: disable`, and it turns Swagger off. It also ignores `CCS_MOVEMENT_MAX_BUSINESS_DAYS_PAST` and `CCS_MOVEMENT_SUBMIT_WINDOW_ALWAYS_OPEN`: it uses `0` and `false`, with only a warning in the log when your values ask for something else. A batch for a movement date earlier than the current one, or one generated while the submission window is closed, is then refused with HTTP 400 (`CCS-0012`), even if those settings allowed it before. `staging` does not add those checks and keeps both settings. Neither value accepts what only a development name allows, such as `PLUGIN_AUTH_ENABLED: "false"` or an `http://` CRM address.

**Step 1:** Configure secure collector endpoint and explicitly refuse insecure transport:

```yaml
global:
  observability:
    enabled: true
    otlpEndpoint: "https://collector.example.com:4317"
    deploymentEnvironment: "production"
    allowInsecureOtel: ""  # explicit refusal
```

**Step 2:** Upgrade to v1.0.1:

```bash
helm upgrade br-ccs oci://registry-1.docker.io/lerianstudio/br-ccs-helm \
  --version 1.0.1 -n br-ccs \
  -f values.yaml
```

**Step 3:** Verify the application starts successfully with the secure endpoint.

Check the settings that the application gets. The first command must print nothing. The second must show your `https://` endpoint, an empty `ALLOW_INSECURE_OTEL`, `ENV_NAME` as `production` or `staging`, and `OTEL_RESOURCE_DEPLOYMENT_ENVIRONMENT` as `production`:

```bash
kubectl -n br-ccs get deployment br-ccs -o yaml | grep -A1 -E 'OTEL_EXPORTER_OTLP_ENDPOINT|ALLOW_INSECURE_OTEL|ENV_NAME|OTEL_RESOURCE_DEPLOYMENT_ENVIRONMENT'
kubectl -n br-ccs get configmap br-ccs -o yaml | grep -E 'OTEL_EXPORTER_OTLP_ENDPOINT|ALLOW_INSECURE_OTEL|ENV_NAME|OTEL_RESOURCE_DEPLOYMENT_ENVIRONMENT'
```

Then check the logs and the pods:

```bash
kubectl -n br-ccs logs deployment/br-ccs | grep -i otel
kubectl -n br-ccs get pods -l app.kubernetes.io/name=br-ccs
```

> **Warning:** Setting `allowInsecureOtel: ""` with a plaintext `otlpEndpoint` (or the default node-local pattern) will cause application startup failure in production. Only use explicit refusal after migrating to a secure collector endpoint.

**Result:** With the keys above removed, the ConfigMap contains your `https://` endpoint, `ALLOW_INSECURE_OTEL: ""`, `ENV_NAME` as `production` or `staging` and a `production` telemetry deployment environment, and the Deployment sets none of them on the container. With these settings the application connects to the collector with TLS, and it refuses to start if the endpoint is plaintext. With another `ENV_NAME` or another deployment environment this is not guaranteed.

## Preview changes before upgrading

```bash
helm diff upgrade br-ccs oci://registry-1.docker.io/lerianstudio/br-ccs-helm --version 1.0.1 -n br-ccs
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade br-ccs oci://registry-1.docker.io/lerianstudio/br-ccs-helm --version 1.0.1 -n br-ccs
```
