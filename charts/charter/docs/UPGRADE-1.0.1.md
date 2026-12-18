<!-- {% raw %} -->
# Helm Upgrade from v1.0.0 to v1.0.1

## Table of Contents

- **[New Configuration](#new-configuration)**
  - [MIDAZ_TRACER_URL Environment Variable](#midaz_tracer_url-environment-variable)
- **[Template Changes](#template-changes)**
  - [Datastore Value Resolution](#datastore-value-resolution)
- **[Migration Steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## New Configuration

### MIDAZ_TRACER_URL Environment Variable

The v1.0.1 release introduces a new **required** environment variable for Tracer integration.

| Setting | v1.0.0 | v1.0.1 |
|---------|--------|--------|
| `charter.configmap.MIDAZ_TRACER_URL` | Not present | `""` (required) |

**What changed:**

A new configuration key `MIDAZ_TRACER_URL` has been added to the Charter service configuration. This variable specifies the base URL for the Tracer service, which is read on every comparison operation and written when a tracer-binding item is confirmed.

**Why it matters:**

Like `MIDAZ_LEDGER_URL`, the Charter service **refuses to boot** without this configuration value. The service requires connectivity to the Tracer service for proper operation.

**Configuration:**

```yaml
charter:
  configmap:
    MIDAZ_TRACER_URL: "https://tracer.example.com"
```

| Flag | Default | Description |
|------|---------|-------------|
| `charter.configmap.MIDAZ_TRACER_URL` | `""` | Tracer base URL (required for service startup) |

> **Important:** The service will fail to start if `MIDAZ_TRACER_URL` is not provided. This is a mandatory configuration value in all deployment modes.

**Example production configuration:**

```yaml
charter:
  configmap:
    MIDAZ_LEDGER_URL: "https://midaz.example.com"
    MIDAZ_TRACER_URL: "https://tracer.example.com"
```

**Example development configuration:**

```yaml
charter:
  configmap:
    MIDAZ_LEDGER_URL: "http://midaz:8080"
    MIDAZ_TRACER_URL: "http://midaz-tracer:4020"
```

## Template Changes

### Datastore Value Resolution

The v1.0.1 release includes internal template improvements for datastore connection value resolution.

**What changed:**

The ConfigMap and migrations Job templates now include an additional fallback layer when resolving PostgreSQL and Redis host values. The templates apply a `| default` filter after the `lerian-common.datastore.value` helper function call.

**Before (v1.0.0):**

```yaml
{{- $_ := set $out "POSTGRES_HOST" (include "lerian-common.datastore.value" (dict "context" $ "configmap" $cm "type" "postgres" "field" "host" "nativeKey" "POSTGRES_HOST" "default" (default "localhost" $d.pgHost))) }}
{{- $_ = set $out "REDIS_HOST" (include "lerian-common.datastore.value" (dict "context" $ "configmap" $cm "type" "redis" "field" "host" "nativeKey" "REDIS_HOST" "default" $d.redisHost)) }}
```

**After (v1.0.1):**

```yaml
{{- $_ := set $out "POSTGRES_HOST" (include "lerian-common.datastore.value" (dict "context" $ "configmap" $cm "type" "postgres" "field" "host" "nativeKey" "POSTGRES_HOST" "default" (default "localhost" $d.pgHost)) | default $d.pgHost) }}
{{- $_ = set $out "REDIS_HOST" (include "lerian-common.datastore.value" (dict "context" $ "configmap" $cm "type" "redis" "field" "host" "nativeKey" "REDIS_HOST" "default" $d.redisHost) | default $d.redisHost) }}
```

**Why it matters:**

This change improves the robustness of datastore host resolution by ensuring that if the `lerian-common.datastore.value` helper returns an empty string, the template falls back to the chart's internal default values (`$d.pgHost` and `$d.redisHost`).

**Operational impact:**

This is a **non-breaking internal improvement**. Operators do not need to change their configuration. The change ensures more predictable behavior when datastore host values are not explicitly set via `global.datastores` or `charter.configmap`.

> **Note:** This change only affects the internal template logic. If you have explicitly configured `global.datastores.postgres.host` or `global.datastores.redis.host`, your configuration will continue to work exactly as before.

## Migration Steps

**Step 1:** Add the required `MIDAZ_TRACER_URL` configuration

Update your `values.yaml` or Helm release values to include the Tracer URL:

```yaml
charter:
  configmap:
    MIDAZ_TRACER_URL: "https://tracer.example.com"
```

For development environments using bundled or local services:

```yaml
charter:
  configmap:
    MIDAZ_TRACER_URL: "http://midaz-tracer:4020"
```

> **Warning:** The upgrade will fail if `MIDAZ_TRACER_URL` is not set. The Charter service will refuse to start without this value.

**Step 2:** Verify your existing configuration

Ensure your existing required values are still present:

```yaml
charter:
  configmap:
    MIDAZ_LEDGER_URL: "https://midaz.example.com"
    MIDAZ_TRACER_URL: "https://tracer.example.com"
  secrets:
    POSTGRES_PASSWORD: "your-secure-password"
```

For production deployments, also verify:

```yaml
charter:
  trustedProxies: "10.0.0.0/8"
  configmap:
    ENVIRONMENT_NAME: "production"
```

**Step 3:** Preview the upgrade

Use the helm-diff plugin to preview changes before applying:

```bash
helm diff upgrade charter oci://ghcr.io/lerianstudio/charter-helm \
  --namespace charter \
  --version 1.0.1 \
  --values values.yaml
```

**Step 4:** Perform the upgrade

```bash
helm upgrade charter oci://ghcr.io/lerianstudio/charter-helm \
  --namespace charter \
  --version 1.0.1 \
  --values values.yaml
```

**Step 5:** Verify the deployment

Check that the Charter pods start successfully:

```bash
kubectl get pods -n charter -l app.kubernetes.io/name=charter
kubectl logs -n charter -l app.kubernetes.io/name=charter --tail=50
```

Verify the new environment variable is set:

```bash
kubectl exec -n charter deployment/charter -- env | grep MIDAZ_TRACER_URL
```

## Preview changes before upgrading

```bash
helm diff upgrade charter oci://ghcr.io/lerianstudio/charter-helm --namespace charter --version 1.0.1
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade charter oci://ghcr.io/lerianstudio/charter-helm --namespace charter --version 1.0.1
```
<!-- {% endraw %} -->
