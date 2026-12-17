# Helm Upgrade from v1.4.0 to v1.5.0

This guide covers the upgrade of the `system-facts` Helm chart from version **1.4.0** to **1.5.0**. This is a minor release that updates the application version from **1.2.0** to **1.3.0** across all components and introduces new multi-tenant capabilities for the worker.

---

## Topics

- **[Overview](#overview)**
- **[Breaking Changes](#breaking-changes)**
- **[Application Version Update](#application-version-update)**
  - [System Facts Service](#system-facts-service)
  - [Migrations Runner](#migrations-runner)
  - [Internal Facts Worker](#internal-facts-worker)
- **[Features](#features)**
  - [1. Worker Tenant Manager Integration](#1-worker-tenant-manager-integration)
  - [2. Worker Node-Local OpenTelemetry Collector Support](#2-worker-node-local-opentelemetry-collector-support)
- **[Configuration Reference](#configuration-reference)**
  - [New Worker Multi-Tenant Fields](#new-worker-multi-tenant-fields)
  - [New Worker OpenTelemetry Fields](#new-worker-opentelemetry-fields)
  - [New Worker Secret Keys](#new-worker-secret-keys)
- **[Migration Steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

---

## Overview

Version **1.5.0** updates the application version (`appVersion`) from **1.2.0** to **1.3.0** and sets explicit image tags for all components:

- **System Facts service**: Image tag updated from `1.2.0` to `1.3.0`
- **Migrations runner**: Image tag updated from `1.2.0` to `1.3.0`
- **Internal facts worker**: Image tag updated from `1.2.0` to `1.3.0`

This release introduces new worker capabilities:

- **Tenant Manager integration**: The worker can now query Tenant Manager to skip events from tenants that have no credential and are not linked to System Facts
- **Node-local OpenTelemetry collector**: The worker can ship telemetry to a node-local collector at `$(HOST_IP):4317` when no explicit endpoint is configured

The upgrade rolls the System Facts pods, and the worker pods if `worker.enabled` is `true`. Their pod templates carry a `helm.sh/chart` label, so any chart version bump rolls them, even if you pin the image tags. The migrations Job (`migrations.enabled`, default `false`) is covered under [Migrations Runner](#migrations-runner).

---

## Breaking Changes

**None in the chart.** The templates and values schema are unchanged for existing configurations, so existing values remain valid. The new worker features are opt-in and require explicit configuration.

If you upgrade with `--reuse-values`, the image tags will not move. See [Migration Steps](#migration-steps).

---

## Application Version Update

### System Facts Service

The System Facts service image tag has been updated to version **1.3.0**.

**Image tag change:**

| Setting | v1.4.0 | v1.5.0 |
|---------|--------|--------|
| `system-facts.image.tag` | `"1.2.0"` | `"1.3.0"` |

**Before (v1.4.0):**

```yaml
system-facts:
  image:
    repository: ghcr.io/lerianstudio/system-facts
    tag: "1.2.0"
    pullPolicy: IfNotPresent
```

**After (v1.5.0):**

```yaml
system-facts:
  image:
    repository: ghcr.io/lerianstudio/system-facts
    tag: "1.3.0"
    pullPolicy: IfNotPresent
```

**Operational impact:**

When you upgrade to v1.5.0, Kubernetes performs a rolling update of the System Facts Deployment to run the `1.3.0` image. The chart defaults are `RollingUpdate` with `maxSurge: 1` and `maxUnavailable: 1`, one replica (`system-facts.replicaCount: 1`, `autoscaling.minReplicas: 1`) and a PodDisruptionBudget with `maxUnavailable: 1`. With a single replica, the old pod can be removed before the new one is Ready, so expect a short interruption. Run two or more replicas to keep the service available during the rollout.

> **Note:** If you have overridden `system-facts.image.tag` in your values file, remove the override to use the chart default, or update it to `"1.3.0"` explicitly. A pinned tag keeps the old image, but the pods still roll because of the `helm.sh/chart` label.

### Migrations Runner

The migrations runner image tag has been updated from `1.2.0` to `1.3.0`.

**Image tag change:**

| Setting | v1.4.0 | v1.5.0 |
|---------|--------|--------|
| `migrations.image.tag` | `"1.2.0"` | `"1.3.0"` |

**Before (v1.4.0):**

```yaml
migrations:
  image:
    repository: ghcr.io/lerianstudio/system-facts-migrations
    tag: "1.2.0"
    pullPolicy: IfNotPresent
```

**After (v1.5.0):**

```yaml
migrations:
  image:
    repository: ghcr.io/lerianstudio/system-facts-migrations
    tag: "1.3.0"
    pullPolicy: IfNotPresent
```

**Operational impact:**

`migrations.enabled` defaults to `false`; if you have not enabled it, nothing changes here. If it is `true`, the Job runs with the `1.3.0` runner image. The Job is an ArgoCD Sync hook (`argocd.argoproj.io/hook: Sync`, delete policy `BeforeHookCreation,HookSucceeded`). It is deliberately not PreSync, because it reads `POSTGRES_PASSWORD` from a Secret this chart renders, and the chart has no `helm.sh/hook` annotation, so Helm does not order it before the Deployment. A failed Sync hook fails the ArgoCD sync.

> **Important:** The migrations Job applies the root schema sequence (`/migrations`, table `schema_migrations`) only. The tenant-partition sequence stays with the service. Review the application release notes for schema changes between `1.2.0` and `1.3.0`.

### Internal Facts Worker

The internal facts worker image tag has been updated from `1.2.0` to `1.3.0`.

**Image tag change:**

| Setting | v1.4.0 | v1.5.0 |
|---------|--------|--------|
| `worker.image.tag` | `"1.2.0"` | `"1.3.0"` |

**Before (v1.4.0):**

```yaml
worker:
  image:
    repository: ghcr.io/lerianstudio/system-facts-worker
    tag: "1.2.0"
    pullPolicy: IfNotPresent
```

**After (v1.5.0):**

```yaml
worker:
  image:
    repository: ghcr.io/lerianstudio/system-facts-worker
    tag: "1.3.0"
    pullPolicy: IfNotPresent
```

**Operational impact:**

`worker.enabled` defaults to `false`; if you have not enabled it, nothing changes here. If it is `true`, Kubernetes performs a rolling update of the worker Deployment to the `1.3.0` image. The chart defaults are `maxSurge: 1` and `maxUnavailable: 0`, so a new pod starts before the old one is removed.

> **Note:** The worker consumes events from RedPanda. Each replaced pod closes its consumer on shutdown; the chart enforces `worker.terminationGracePeriodSeconds` of at least `60` (consumer close 30 s, admin drain 10 s, telemetry flush) so that close can finish.

---

## Features

### 1. Worker Tenant Manager Integration

The worker can now query Tenant Manager to skip events from tenants that have no credential and are not linked to System Facts. This feature is opt-in and requires both a Tenant Manager URL and an API key.

**What changed:**

The chart now accepts `worker.multiTenant.tenantManagerUrl` and `worker.secrets.MULTI_TENANT_SERVICE_API_KEY`. When both are set, the worker queries Tenant Manager before processing events. Events from unlinked tenants are skipped instead of being sent to the dead-letter queue (DLQ).

**Why it matters:**

In multi-tenant deployments, not all tenants may have System Facts enabled. Without this feature, events from unlinked tenants go to the DLQ, creating noise and requiring manual cleanup. With Tenant Manager integration, the worker filters these events automatically.

**How to enable:**

Set both `worker.multiTenant.tenantManagerUrl` and `worker.secrets.MULTI_TENANT_SERVICE_API_KEY` in your values:

```yaml
worker:
  multiTenant:
    enabled: true
    env: "production"
    tenantManagerUrl: "https://tenant-manager.example.com"
  secrets:
    MULTI_TENANT_SERVICE_API_KEY: "your-api-key-here"
```

> **Important:** Both fields must be set together. The chart refuses to render if only one is set, and the worker binary (1.3.0+) refuses to boot with only one of the two. Set both to enable tenant filtering, or neither to keep the previous behavior (unlinked tenant events go to the DLQ).

**Validation:**

The chart validates the Tenant Manager URL format and enforces the both-or-neither rule:

- If `tenantManagerUrl` is set without `MULTI_TENANT_SERVICE_API_KEY`, the chart fails with: `worker.multiTenant.tenantManagerUrl needs worker.secrets.MULTI_TENANT_SERVICE_API_KEY: the worker refuses to boot with only one of the two.`
- If `MULTI_TENANT_SERVICE_API_KEY` is set without `tenantManagerUrl`, the chart fails with: `worker.secrets.MULTI_TENANT_SERVICE_API_KEY needs worker.multiTenant.tenantManagerUrl: the worker refuses to boot with only one of the two.`
- If `tenantManagerUrl` is not a valid absolute HTTP(S) URL, the chart fails with: `worker MULTI_TENANT_URL (worker.multiTenant.tenantManagerUrl) must be an absolute http(s) URL without a user or password.`

**Plain HTTP support:**

Like `worker.systemFacts.url` and `worker.systemFacts.authUrl`, the Tenant Manager URL can use plain `http://` if `worker.systemFacts.allowInsecureHttp` is `true`. This is intended only for namespaces where pod-to-pod traffic is already encrypted (e.g., Istio ambient mode). The worker logs a warning at every boot when plain HTTP is allowed.

**Updated comment:**

The `worker.systemFacts.allowInsecureHttp` comment now reflects that it applies to all three URLs:

```yaml
worker:
  systemFacts:
    allowInsecureHttp: false  # admits plain http:// for url, authUrl and multiTenant.tenantManagerUrl
```

### 2. Worker Node-Local OpenTelemetry Collector Support

The worker can now ship telemetry to a node-local OpenTelemetry collector at `$(HOST_IP):4317` when `worker.otel.enabled` is `true` and no explicit endpoint is configured.

**What changed:**

When `worker.otel.enabled` is `true` and `worker.otel.endpoint` is empty, the chart now injects environment variables to send telemetry to `http://$(HOST_IP):4317` in plaintext, with `ALLOW_INSECURE_OTEL` set. The `HOST_IP` variable is populated from the pod's status via the downward API.

**Why it matters:**

Many Kubernetes clusters run a DaemonSet OpenTelemetry collector on each node, listening on a well-known port (commonly 4317). This feature allows the worker to discover and use the node-local collector automatically, without requiring operators to configure the endpoint explicitly.

**How it works:**

The chart uses the `lerian-common.otel.podEnv` helper to inject the following environment variables into the worker container:

- `OTEL_EXPORTER_OTLP_ENDPOINT`: Set to `http://$(HOST_IP):4317`
- `ALLOW_INSECURE_OTEL`: Set to `"true"` (allows plaintext gRPC)
- `HOST_IP`: Populated from `status.hostIP` via the downward API

**Before (v1.4.0):**

The worker required an explicit `worker.otel.endpoint` to ship telemetry. If `worker.otel.enabled` was `true` but `endpoint` was empty, the worker would fail to export traces.

**After (v1.5.0):**

If `worker.otel.enabled` is `true` and `endpoint` is empty, the worker automatically ships to the node-local collector at `$(HOST_IP):4317`.

**Configuration example:**

To use the node-local collector, set only `worker.otel.enabled` to `true`:

```yaml
worker:
  otel:
    enabled: true
    serviceName: "system-facts-worker"
    libraryName: "system-facts"
    deploymentEnvironment: "production"
    endpoint: ""  # empty = use node-local collector at $(HOST_IP):4317
```

To use a custom collector, set `worker.otel.endpoint` explicitly:

```yaml
worker:
  otel:
    enabled: true
    serviceName: "system-facts-worker"
    endpoint: "https://otel-collector.example.com:4317"
```

> **Note:** The node-local collector feature is only activated when `endpoint` is empty. If you set `endpoint` (even to an empty string in the ConfigMap or Secret), the chart does not inject the `HOST_IP` variables.

**Interaction with existing secrets:**

If you use `worker.useExistingSecret` with a secret that contains `OTEL_EXPORTER_OTLP_ENDPOINT` or `ALLOW_INSECURE_OTEL`, the chart does not inject the node-local collector variables. The existing secret takes precedence.

---

## Configuration Reference

### New Worker Multi-Tenant Fields

| Field | Default | Description |
|-------|---------|-------------|
| `worker.multiTenant.tenantManagerUrl` | `""` | Tenant Manager address. With `secrets.MULTI_TENANT_SERVICE_API_KEY` it turns on skipping events from tenants that have no credential and are not linked to System Facts. Empty = off: those events go to the DLQ. Both or neither. Not inherited from `global.multiTenant.url`. Needs worker 1.3.0+. |

**Example configuration:**

```yaml
worker:
  multiTenant:
    enabled: true
    env: "production"
    m2mApplicationName: "system-facts-worker"
    m2mTargetService: "system-facts"
    tenantManagerUrl: "https://tenant-manager.example.com"
  secrets:
    MULTI_TENANT_SERVICE_API_KEY: "your-api-key-here"
```

### New Worker OpenTelemetry Fields

| Field | Default | Description |
|-------|---------|-------------|
| `worker.otel.endpoint` | `""` | `OTEL_EXPORTER_OTLP_ENDPOINT`. Set it to use another collector instead of the node-local collector at `$(HOST_IP):4317`. |

**Updated comment:**

The `worker.otel.enabled` comment now explains the node-local collector behavior:

```yaml
worker:
  otel:
    # ENABLE_TELEMETRY. With no endpoint, the pod ships to the node-local collector at
    # $(HOST_IP):4317 in plaintext, with ALLOW_INSECURE_OTEL set (see the README).
    enabled: false
```

**Example configuration:**

```yaml
worker:
  otel:
    enabled: true
    serviceName: "system-facts-worker"
    libraryName: "system-facts"
    deploymentEnvironment: "production"
    endpoint: ""  # empty = use node-local collector
```

### New Worker Secret Keys

| Key | Description |
|-----|-------------|
| `MULTI_TENANT_SERVICE_API_KEY` | The Tenant Manager key of the service system-facts, the same the API uses, issued for this worker's environment (`multiTenant.env`). Set it if and only if `multiTenant.tenantManagerUrl` is set; the same holds for a key in `existingSecretName`. |

**Example configuration:**

```yaml
worker:
  secrets:
    SYSTEM_FACTS_CLIENT_ID: "worker-client-id"
    SYSTEM_FACTS_CLIENT_SECRET: "worker-client-secret"
    STREAMING_SASL_PASSWORD: "kafka-password"
    MULTI_TENANT_SERVICE_API_KEY: "tenant-manager-api-key"
```

> **Important:** If you use `worker.useExistingSecret`, ensure your existing secret contains `MULTI_TENANT_SERVICE_API_KEY` if you set `worker.multiTenant.tenantManagerUrl`. The chart validates only the keys set outside the existing secret.

---

## Migration Steps

No values changes are required for existing deployments. The new features are opt-in. Apply the upgrade without `--reuse-values`, as shown in Step 3.

### Step 1: Verify current deployment

Confirm your current chart version:

```bash
helm list -n system-facts
```

The `CHART` column should show `system-facts-helm-1.4.0` and `APP VERSION` should show `1.2.0`.

### Step 2: Review application release notes

Before upgrading, review the System Facts application release notes for version `1.3.0`, in particular any database schema migrations and configuration changes.

> **Important:** This Helm chart upgrade only updates the image tags and adds new configuration options. Any application-level changes are documented in the application release notes, not in this Helm upgrade guide.

### Step 3: (Optional) Enable new worker features

If you want to enable the new worker features, update your values file before upgrading:

#### Option 1: Enable Tenant Manager integration

Add the Tenant Manager URL and API key to your values:

```yaml
worker:
  multiTenant:
    enabled: true
    env: "production"
    tenantManagerUrl: "https://tenant-manager.example.com"
  secrets:
    MULTI_TENANT_SERVICE_API_KEY: "your-api-key-here"
```

> **Important:** Both `tenantManagerUrl` and `MULTI_TENANT_SERVICE_API_KEY` must be set together. The chart refuses to render if only one is set.

#### Option 2: Enable node-local OpenTelemetry collector

If your cluster runs a DaemonSet OpenTelemetry collector on each node, enable telemetry without setting an explicit endpoint:

```yaml
worker:
  otel:
    enabled: true
    serviceName: "system-facts-worker"
    libraryName: "system-facts"
    deploymentEnvironment: "production"
```

The worker will automatically ship to `http://$(HOST_IP):4317`.

### Step 4: Apply the upgrade

Upgrade to version `1.5.0`, keeping your existing values:

```bash
helm upgrade system-facts oci://ghcr.io/lerianstudio/system-facts-helm \
  --version 1.5.0 \
  --namespace system-facts \
  --reset-then-reuse-values
```

> **Warning:** Do not use `--reuse-values` for this upgrade. Helm then replaces the new chart's built-in defaults with the previous release's, so the image tags stay at `"1.2.0"`. `--reset-then-reuse-values` (Helm 3.14 or later) takes the new defaults and applies the values you set on the previous release on top.

If you are using Helm 3.13 or earlier, use `-f` to pass your values file explicitly:

```bash
helm upgrade system-facts oci://ghcr.io/lerianstudio/system-facts-helm \
  --version 1.5.0 \
  --namespace system-facts \
  -f values.yaml
```

### Step 5: Monitor the upgrade

Watch the rollout status for the System Facts service:

```bash
kubectl rollout status deployment/system-facts -n system-facts
```

If the worker is enabled, monitor its rollout:

```bash
kubectl rollout status deployment/system-facts-worker -n system-facts
```

If migrations are enabled, check the Job status:

```bash
kubectl get jobs -n system-facts
kubectl logs -n system-facts job/system-facts-migrations
```

> **Note:** The Job is removed when it succeeds (`HookSucceeded`, and `ttlSecondsAfterFinished` defaults to `600`), so a missing Job after a successful sync is expected.

### Step 6: Verify the upgrade

Confirm the chart version was updated:

```bash
helm list -n system-facts
```

The `CHART` column should show `system-facts-helm-1.5.0` and `APP VERSION` should show `1.3.0`.

Verify that all pods are running the new image version:

```bash
kubectl get pods -n system-facts -o jsonpath='{range .items[*]}{.metadata.name}{"\t"}{.spec.containers[*].image}{"\n"}{end}'
```

Expected output should show `ghcr.io/lerianstudio/system-facts:1.3.0` for the service and `ghcr.io/lerianstudio/system-facts-worker:1.3.0` for the worker (if enabled).

### Step 7: Verify new worker features (if enabled)

If you enabled Tenant Manager integration, check the worker logs to confirm it is querying Tenant Manager:

```bash
kubectl logs -n system-facts deployment/system-facts-worker | grep -i "tenant"
```

If you enabled the node-local OpenTelemetry collector, check the worker logs to confirm it is shipping telemetry:

```bash
kubectl logs -n system-facts deployment/system-facts-worker | grep -i "otel"
```

### Step 8: Test the service

Verify the service is responding correctly:

```bash
kubectl port-forward -n system-facts svc/system-facts 8080:8080
curl http://localhost:8080/health
```

---

## Preview changes before upgrading

```bash
helm diff upgrade system-facts oci://ghcr.io/lerianstudio/system-facts-helm --namespace system-facts --version 1.5.0
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

---

## Command to upgrade

```bash
helm upgrade system-facts oci://ghcr.io/lerianstudio/system-facts-helm --namespace system-facts --version 1.5.0
```
