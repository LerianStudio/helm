<!-- {% raw %} -->
# Helm Upgrade from v11.6.0 to v11.7.0

## Topics

- **[Overview](#overview)**
- **[Features](#features)**
  - [1. New partition lock pod calculation](#1-new-partition-lock-pod-calculation)
  - [2. New PARTITION_LOCK_CHECK_PODS environment variable](#2-new-partition_lock_check_pods-environment-variable)
- **[Configuration Reference](#configuration-reference)**
- **[Migration Steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This is a minor maintenance release that introduces improved database connection management for partition reconciliation jobs. The chart now automatically calculates the maximum number of pods that can share a database instance based on HPA configuration or replica count, and passes this information to the partition runner for connection pool optimization.

No breaking changes or manual configuration is required for this upgrade.

## Features

### 1. New partition lock pod calculation

The chart now includes a new template helper function that calculates the maximum number of pods that can share the database instance during partition reconciliation operations.

#### New helper function

A new template helper `midaz.partitionLockPods` has been added to `_partition.tpl`:

**After (v11.7.0):**

```yaml
{{/* Pods that can share the database instance: the HPA maximum, else the replica count. The runner's lock table check counts 28 connections per pod. */}}
{{- define "midaz.partitionLockPods" -}}
{{- $p := index .context.Values .product -}}
{{- if dig "autoscaling" "enabled" false $p -}}
{{- dig "autoscaling" "maxReplicas" 1 $p | int | max 1 -}}
{{- else -}}
{{- $p.replicaCount | default 1 | int | max 1 -}}
{{- end -}}
{{- end -}}
```

#### How it works

The helper function determines the pod count using the following logic:

1. **If HPA is enabled**: Uses `autoscaling.maxReplicas` value
2. **If HPA is disabled**: Uses `replicaCount` value
3. **Minimum value**: Always returns at least 1

This calculation is critical for database connection management because the partition runner's lock table check counts 28 connections per pod. By knowing the maximum number of pods, the runner can properly size its connection pool and avoid exhausting database connections.

#### Calculation examples

| Configuration | Result |
|---------------|--------|
| `replicaCount: 3`, HPA disabled | 3 pods |
| `replicaCount: 2`, `autoscaling.enabled: true`, `autoscaling.maxReplicas: 5` | 5 pods |
| `replicaCount: 0`, HPA disabled | 1 pod (minimum) |
| No configuration | 1 pod (default) |

> **Note:** The function automatically handles edge cases by ensuring the result is never less than 1, preventing division-by-zero errors in connection pool calculations.

### 2. New PARTITION_LOCK_CHECK_PODS environment variable

The partition reconciliation job now receives a new environment variable that informs it of the maximum number of pods that will share the database instance.

#### Template changes

**Before (v11.6.0):**

```yaml
containers:
  - name: partition-reconcile
    env:
      - name: PARTITION_INDEX_BUILD_MAX_BYTES
        value: {{ $maxBuildBytes }}
      - name: PARTITION_INDEX_BUILD_WINDOW_SECONDS
        value: {{ $buildWindowSeconds }}
```

**After (v11.7.0):**

```yaml
containers:
  - name: partition-reconcile
    env:
      - name: PARTITION_INDEX_BUILD_MAX_BYTES
        value: {{ $maxBuildBytes }}
      - name: PARTITION_INDEX_BUILD_WINDOW_SECONDS
        value: {{ $buildWindowSeconds }}
      - name: PARTITION_LOCK_CHECK_PODS
        value: {{ include "midaz.partitionLockPods" . | quote }}
```

#### Environment variable details

| Variable | Source | Description |
|----------|--------|-------------|
| `PARTITION_LOCK_CHECK_PODS` | Calculated from HPA or replica count | Maximum number of pods that can share the database instance for connection pool sizing |

#### Operational impact

This change improves database connection management during partition reconciliation:

- **Connection pool optimization**: The partition runner can now calculate the appropriate connection pool size based on the actual number of pods
- **Prevents connection exhaustion**: With 28 connections per pod for lock table checks, knowing the pod count prevents exceeding database connection limits
- **HPA-aware**: Automatically accounts for horizontal scaling, using the maximum replica count to ensure sufficient connections are available during scale-up events

> **Important:** This environment variable is automatically set by the chart. No manual configuration is required. The value is dynamically calculated based on your existing `replicaCount` or `autoscaling.maxReplicas` settings.

## Configuration Reference

No new values.yaml configuration is required for this upgrade. The `PARTITION_LOCK_CHECK_PODS` environment variable is automatically calculated and injected based on your existing configuration.

### Relevant existing configuration

The following existing configuration affects the pod count calculation:

```yaml
ledger:
  replicaCount: 2
  autoscaling:
    enabled: false
    maxReplicas: 5
```

```yaml
crm:
  replicaCount: 1
  autoscaling:
    enabled: true
    maxReplicas: 3
```

> **Note:** If you have HPA enabled, ensure `autoscaling.maxReplicas` is set to an appropriate value for your workload. This value directly affects database connection pool sizing during partition operations.

## Migration Steps

This upgrade requires no manual migration steps. The new environment variable is automatically injected into partition reconciliation jobs based on your existing replica count and HPA configuration.

**Recommended upgrade process:**

1. Review the changes using the helm-diff plugin (see [Preview changes before upgrading](#preview-changes-before-upgrading))

2. Verify your current replica and HPA configuration:

```bash
helm get values midaz -n midaz | grep -A 5 "replicaCount\|autoscaling"
```

3. Run the upgrade command during a maintenance window

4. Verify partition reconciliation jobs are running with the new environment variable:

```bash
kubectl get jobs -n midaz -l app.kubernetes.io/component=partition-reconcile
kubectl describe job -n midaz <partition-reconcile-job-name> | grep PARTITION_LOCK_CHECK_PODS
```

5. Check partition reconciliation logs to confirm proper connection pool sizing:

```bash
kubectl logs -n midaz -l job-name=<partition-reconcile-job-name> --tail=50
```

> **Note:** Existing partition reconciliation jobs will not be affected. The new environment variable will be present in jobs created after the upgrade.

## Preview changes before upgrading

```bash
helm diff upgrade midaz oci://registry-1.docker.io/lerianstudio/midaz-helm -n midaz --version 11.7.0
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade midaz oci://registry-1.docker.io/lerianstudio/midaz-helm -n midaz --version 11.7.0
```
<!-- {% endraw %} -->
