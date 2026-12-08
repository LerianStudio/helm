# Helm Upgrade from v11.7.0 to v11.7.1

## Topics

- **[Overview](#overview)**
- **[Template Changes](#template-changes)**
  - [1. OpenTelemetry environment variables for partition Jobs](#1-opentelemetry-environment-variables-for-partition-jobs)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This is a patch release. The chart version changes from `11.7.0` to `11.7.1`. No changes were made to:

- Application version (remains `4.6.0`)
- Default values in `values.yaml`
- Schema definitions

### Operational impact

- Pods will roll once. The chart version is part of the `helm.sh/chart` label in the pod templates, so this chart version bump triggers a rolling restart of the Midaz pods.
- The ledger migrations Job runs as a `pre-upgrade` hook on every upgrade, including this one.
- Partition Jobs (if you use the multi-tenant partitioning feature) will now receive the same OpenTelemetry configuration as the main product Deployments.

### Action required

No action required. This upgrade can be applied directly without modifying your existing values files.

## Template Changes

### 1. OpenTelemetry environment variables for partition Jobs

The `_partition.tpl` template now injects OpenTelemetry environment variables into partition Jobs when the `otel-collector-lerian` subchart is enabled. Previously, partition Jobs did not receive these variables, meaning they could not export telemetry even if `ENABLE_TELEMETRY` was set in the ConfigMap.

#### What changed

**Before (v11.7.0):**

Partition Jobs received only the environment variables defined in the product-specific ConfigMap and any extra variables from `extraEnvVars`. They did not receive the `POD_IP`, `HOST_IP`, `OTEL_EXPORTER_OTLP_ENDPOINT`, `OTEL_RESOURCE_ATTRIBUTES`, or `ALLOW_INSECURE_OTEL` variables that the main Deployments use to connect to the node-local OpenTelemetry collector.

**After (v11.7.1):**

Partition Jobs now include the same OpenTelemetry wiring as the main product Deployments. The new `midaz.partitionOtelEnv` helper injects the following environment variables when `otel-collector-lerian.enabled` is `true`:

```yaml
- name: POD_IP
  valueFrom:
    fieldRef:
      fieldPath: status.podIP
- name: HOST_IP
  valueFrom:
    fieldRef:
      fieldPath: status.hostIP
- name: OTEL_EXPORTER_OTLP_ENDPOINT
  value: "$(HOST_IP):4317"
- name: OTEL_RESOURCE_ATTRIBUTES
  value: "k8s.pod.ip=$(POD_IP)"
- name: ALLOW_INSECURE_OTEL
  value: "true"
```

The `ALLOW_INSECURE_OTEL` variable is set using the same `lerian-common.otel.allowInsecure` helper as the main Deployments, and is only injected if it is not already present in the product's `extraEnvVars`.

#### Why this matters

If you have enabled the `otel-collector-lerian` subchart and use multi-tenant partitioning, partition Jobs will now be able to export telemetry data to the OpenTelemetry collector. The `ENABLE_TELEMETRY` flag and the service name still come from the product's ConfigMap, so telemetry is only active if you have explicitly enabled it.

#### Affected configuration

This change applies to partition Jobs for all products that support partitioning (`ledger`, `crm`, `tracer`) when both of the following conditions are met:

1. The `otel-collector-lerian` subchart is enabled:

```yaml
otel-collector-lerian:
  enabled: true
```

2. The product has `ENABLE_TELEMETRY` set to `true` in its ConfigMap:

```yaml
ledger:
  configmap:
    ENABLE_TELEMETRY: "true"
```

#### New environment variables

| Variable | Source | Description |
|----------|--------|-------------|
| `POD_IP` | Downward API (`status.podIP`) | The IP address of the partition Job pod |
| `HOST_IP` | Downward API (`status.hostIP`) | The IP address of the Kubernetes node hosting the pod |
| `OTEL_EXPORTER_OTLP_ENDPOINT` | Computed (`$(HOST_IP):4317`) | The gRPC endpoint of the node-local OpenTelemetry collector |
| `OTEL_RESOURCE_ATTRIBUTES` | Computed (`k8s.pod.ip=$(POD_IP)`) | Resource attributes attached to all telemetry data |
| `ALLOW_INSECURE_OTEL` | Helper function | Whether to allow plaintext gRPC connections to the collector (defaults to `true` for the node-local collector) |

> **Note:** The `ALLOW_INSECURE_OTEL` variable is only injected if it is not already present in the product's `extraEnvVars`. If you have explicitly set it in your values, your override takes precedence.

#### Operational impact

- Partition Jobs will now export telemetry if `otel-collector-lerian.enabled` is `true` and `ENABLE_TELEMETRY` is `"true"` in the product's ConfigMap.
- If you have not enabled the OpenTelemetry collector or have not set `ENABLE_TELEMETRY`, this change has no effect.
- The new environment variables do not change the behavior of partition Jobs that do not use telemetry.

## Preview changes before upgrading

```bash
helm diff upgrade midaz oci://registry-1.docker.io/lerianstudio/midaz-helm -n midaz --version 11.7.1
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade midaz oci://registry-1.docker.io/lerianstudio/midaz-helm -n midaz --version 11.7.1
```
