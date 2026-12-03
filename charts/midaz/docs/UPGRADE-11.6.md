# Helm Upgrade from v11.5.0 to v11.6.0

## Topics

- **[Resource Changes](#resource-changes)**
  - [1. Tracer CPU resource increase](#1-tracer-cpu-resource-increase)
  - [2. New GOGC environment variable for tracer](#2-new-gogc-environment-variable-for-tracer)
- **[Configuration Reference](#configuration-reference)**
- **[Migration Steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Resource Changes

### 1. Tracer CPU resource increase

Chart v11.6.0 increases the default CPU resource requests and limits for the Tracer component to improve performance under load.

| Setting | v11.5.0 | v11.6.0 |
|---------|---------|---------|
| `tracer.resources.limits.cpu` | `500m` | `2` (2 CPUs) |
| `tracer.resources.requests.cpu` | `100m` | `1` (1 CPU) |

#### What changed

**Before (v11.5.0):**

```yaml
tracer:
  resources:
    limits:
      cpu: 500m
      memory: 512Mi
    requests:
      cpu: 100m
      memory: 128Mi
```

**After (v11.6.0):**

```yaml
tracer:
  resources:
    limits:
      cpu: "2"
      memory: 512Mi
    requests:
      cpu: "1"
      memory: 128Mi
```

#### Why this matters

The ledger waits up to 250 ms (default) for each reservation and, with `failPosture=open`, moves the money without it when the tracer is late. At approximately 100 transfers per second, a 500m tracer missed that budget for approximately 54% of reservations. Increasing the CPU allocation to 2 CPUs brought the miss rate down to approximately 3%.

> **Important:** If your cluster has tight CPU quotas or you run the tracer at lower transaction volumes, you may want to override these values. However, under-provisioning the tracer can cause it to miss the 250 ms reservation window, leading to transactions proceeding without full tracing coverage.

#### Operational impact

This change will:

- Increase the CPU resource requests and limits for tracer pods
- Trigger a rolling update of the tracer Deployment
- Require sufficient CPU capacity in your cluster to schedule the updated pods

If your cluster cannot accommodate the increased CPU allocation, the tracer pods may remain in `Pending` state. You can override the values to match your cluster capacity:

```yaml
tracer:
  resources:
    limits:
      cpu: "1"
    requests:
      cpu: 500m
```

### 2. New GOGC environment variable for tracer

Chart v11.6.0 introduces a new `GOGC` environment variable for the Tracer component to tune Go's garbage collector behavior under load.

| Setting | v11.5.0 | v11.6.0 |
|---------|---------|---------|
| `tracer.configmap.GOGC` | (not present) | `400` (default) |

#### What changed

The tracer ConfigMap now includes a `GOGC` environment variable that controls the Go garbage collector's target percentage. The default value of `400` reduces GC frequency from approximately 19 times per second to approximately 4 times per second under load.

**After (v11.6.0):**

```yaml
tracer:
  configmap:
    GOGC: "400"
```

#### Why this matters

The tracer's live heap is small (tens of MB) and `GOMEMLIMIT` already caps memory growth. With the default `GOGC=100`, the garbage collector runs very frequently under load, consuming CPU cycles that could be spent processing reservations. Setting `GOGC=400` allows the heap to grow to 4x the live set before triggering a collection, reducing GC overhead while staying within the memory limit.

> **Note:** The `GOGC` value is only rendered into the ConfigMap if you have **not** set it explicitly in `tracer.extraEnvVars`. If you override it via `extraEnvVars`, your value takes precedence and the chart will not render the default.

#### Overriding GOGC

To use a different `GOGC` value, set it in `tracer.extraEnvVars`:

```yaml
tracer:
  extraEnvVars:
    GOGC: "200"
```

To disable the default and let Go use its built-in default (`GOGC=100`), set it to an empty string:

```yaml
tracer:
  extraEnvVars:
    GOGC: ""
```

#### Operational impact

This change will:

- Add the `GOGC` environment variable to the tracer ConfigMap
- Trigger a rolling update of the tracer Deployment
- Reduce garbage collection frequency under load, improving CPU efficiency

No operator action is required unless you want to override the default value.

## Configuration Reference

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| `tracer.resources.limits.cpu` | string | `"2"` | CPU limit for tracer pods |
| `tracer.resources.requests.cpu` | string | `"1"` | CPU request for tracer pods |
| `tracer.configmap.GOGC` | string | `"400"` | Go garbage collector target percentage (only rendered if not set in `extraEnvVars`) |

## Migration Steps

1. **Review your cluster's CPU capacity.** The tracer now requests 1 CPU and limits at 2 CPUs by default. Ensure your cluster has sufficient capacity to schedule the updated pods.

2. **Override resource values if needed.** If your cluster has tight CPU quotas or you run at lower transaction volumes, override the defaults:

   ```yaml
   tracer:
     resources:
       limits:
         cpu: "1"
       requests:
         cpu: 500m
   ```

3. **Review GOGC tuning.** The default `GOGC=400` is optimized for the tracer's workload pattern. If you have custom garbage collection requirements, override it via `tracer.extraEnvVars`:

   ```yaml
   tracer:
     extraEnvVars:
       GOGC: "200"
   ```

4. **Run the upgrade.** No other configuration changes are required. The upgrade will perform a rolling update of the tracer Deployment.

## Preview changes before upgrading

```bash
helm diff upgrade midaz oci://registry-1.docker.io/lerianstudio/midaz-helm -n midaz --version 11.6.0
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade midaz oci://registry-1.docker.io/lerianstudio/midaz-helm -n midaz --version 11.6.0
```
