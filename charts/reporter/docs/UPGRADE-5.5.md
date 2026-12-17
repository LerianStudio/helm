# Helm Upgrade from v5.4.9 to v5.5.0

## Topics

- **[Overview](#overview)**
- **[Features](#features)**
  - [1. BCB SCR 3040 validator sidecar support](#1-bcb-scr-3040-validator-sidecar-support)
- **[Configuration Reference](#configuration-reference)**
- **[Migration Steps](#migration-steps)**
  - [Step 1: Decide whether to enable the validator](#step-1-decide-whether-to-enable-the-validator)
  - [Step 2: Configure validator image and resources](#step-2-configure-validator-image-and-resources)
  - [Step 3: Verify image pull credentials](#step-3-verify-image-pull-credentials)
  - [Step 4: Execute the upgrade](#step-4-execute-the-upgrade)
  - [Step 5: Verify deployment health](#step-5-verify-deployment-health)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This is a minor feature release that adds optional support for running the BCB SCR 3040 validator as a native sidecar container alongside the worker. The validator is disabled by default and requires Kubernetes 1.29+ when enabled. The application version remains unchanged at `4.15.0`.

| Field | v5.4.9 | v5.5.0 |
|-------|--------|--------|
| Chart version | `5.4.9` | `5.5.0` |
| App version | `4.15.0` | `4.15.0` |

## Features

### 1. BCB SCR 3040 validator sidecar support

The chart now supports running the BCB (Banco Central do Brasil) SCR 3040 validator as a native sidecar container in both the worker Deployment and KEDA ScaledJob. When enabled, the validator runs as an init container with `restartPolicy: Always` (a Kubernetes 1.29+ feature), allowing it to remain running alongside the worker while still permitting the ScaledJob pod to complete when the worker exits.

**Key characteristics:**

- **Disabled by default:** The validator is opt-in via `worker.validator.enabled=true`
- **Native sidecar pattern:** Uses init container with `restartPolicy: Always` (requires Kubernetes 1.29+)
- **Localhost communication:** The worker reaches the validator on `127.0.0.1:8090`
- **External dependency:** The validator downloads validation rules from `www.bcb.gov.br` on each validation, requiring egress network access
- **Private image:** The validator image is hosted on `ghcr.io/lerianstudio/reporter-validator` and requires authentication via `worker.imagePullSecrets` or node-level credentials
- **Resource profile:** The validator runs a single JVM instance with approximately 440 MB memory usage at the 50,000-operation cap; the JVM heap ceiling is 1 GiB

**New values.yaml configuration block:**

```yaml
worker:
  validator:
    enabled: false
    image:
      repository: ghcr.io/lerianstudio/reporter-validator
      tag: ""
      pullPolicy: IfNotPresent
    resources:
      limits:
        memory: 1280Mi
      requests:
        cpu: 100m
        memory: 512Mi
```

**Rendered init container (when enabled):**

```yaml
initContainers:
  - name: validator
    image: "ghcr.io/lerianstudio/reporter-validator:<tag>"
    imagePullPolicy: IfNotPresent
    restartPolicy: Always
    securityContext:
      runAsUser: 10001
      runAsGroup: 10001
      runAsNonRoot: true
      capabilities:
        drop:
          - ALL
      readOnlyRootFilesystem: true
      allowPrivilegeEscalation: false
      seccompProfile:
        type: RuntimeDefault
    volumeMounts:
      - name: validator-tmp
        mountPath: /tmp
    resources:
      limits:
        memory: 1280Mi
      requests:
        cpu: 100m
        memory: 512Mi
```

**Rendered volume (when enabled):**

```yaml
volumes:
  - name: validator-tmp
    emptyDir: {}
```

> **Important:** The `worker.validator.image.tag` field is required when `worker.validator.enabled=true`. The chart will fail at render time if the tag is empty.

> **Warning:** Native sidecars with `restartPolicy: Always` require Kubernetes 1.29 or later. Attempting to deploy this configuration on earlier Kubernetes versions will result in API validation errors.

> **Note:** The validator requires egress network access to `www.bcb.gov.br` to download validation rules. Ensure your cluster's network policies and firewall rules permit this traffic.

**Impact on deployments:**

| Component | v5.4.9 | v5.5.0 (validator disabled) | v5.5.0 (validator enabled) |
|-----------|--------|----------------------------|---------------------------|
| Worker Deployment init containers | 1 (wait-for-services) | 1 (wait-for-services) | 2 (wait-for-services, validator) |
| Worker Deployment volumes | 1 (tmp) | 1 (tmp) | 2 (tmp, validator-tmp) |
| KEDA ScaledJob init containers | 0 | 0 | 1 (validator) |
| KEDA ScaledJob volumes | 1 (tmp) | 1 (tmp) | 2 (tmp, validator-tmp) |

**Before (v5.4.9):**

The worker Deployment and KEDA ScaledJob did not include any validator-related containers or volumes.

**After (v5.5.0, validator enabled):**

```yaml
worker:
  validator:
    enabled: true
    image:
      repository: ghcr.io/lerianstudio/reporter-validator
      tag: "1.0.0"
      pullPolicy: IfNotPresent
    resources:
      limits:
        memory: 1280Mi
      requests:
        cpu: 100m
        memory: 512Mi
```

## Configuration Reference

### Validator configuration fields

| Field | Default | Description |
|-------|---------|-------------|
| `worker.validator.enabled` | `false` | Enable the BCB SCR 3040 validator sidecar (requires Kubernetes 1.29+) |
| `worker.validator.image.repository` | `ghcr.io/lerianstudio/reporter-validator` | Repository for the validator image |
| `worker.validator.image.tag` | `""` | Validator image tag (required when enabled) |
| `worker.validator.image.pullPolicy` | `IfNotPresent` | Image pull policy for the validator |
| `worker.validator.resources.limits.memory` | `1280Mi` | Memory limit for the validator JVM |
| `worker.validator.resources.requests.cpu` | `100m` | CPU request for the validator |
| `worker.validator.resources.requests.memory` | `512Mi` | Memory request for the validator |

### Validator security context

The validator runs with a hardened security context:

| Field | Value |
|-------|-------|
| `runAsUser` | `10001` |
| `runAsGroup` | `10001` |
| `runAsNonRoot` | `true` |
| `readOnlyRootFilesystem` | `true` |
| `allowPrivilegeEscalation` | `false` |
| `capabilities.drop` | `["ALL"]` |
| `seccompProfile.type` | `RuntimeDefault` |

### Validator network requirements

| Destination | Protocol | Port | Purpose |
|-------------|----------|------|---------|
| `www.bcb.gov.br` | HTTPS | 443 | Download BCB validation rules |
| `127.0.0.1` (localhost) | HTTP | 8090 | Worker-to-validator communication |

## Migration Steps

### Step 1: Decide whether to enable the validator

The validator is an optional feature. Enable it only if your deployment requires BCB SCR 3040 validation.

**Prerequisites for enabling the validator:**

- Kubernetes cluster version 1.29 or later
- Network egress to `www.bcb.gov.br` (HTTPS/443)
- Image pull credentials for `ghcr.io/lerianstudio` (via `worker.imagePullSecrets` or node credentials)

**To keep the validator disabled (default):**

No action required. The upgrade will proceed without deploying the validator.

**To enable the validator:**

Proceed to Step 2.

### Step 2: Configure validator image and resources

If enabling the validator, create a `values-override.yaml` file with the validator configuration:

```yaml
worker:
  validator:
    enabled: true
    image:
      repository: ghcr.io/lerianstudio/reporter-validator
      tag: "1.0.0"  # Replace with your desired validator version
      pullPolicy: IfNotPresent
    resources:
      limits:
        memory: 1280Mi
      requests:
        cpu: 100m
        memory: 512Mi
```

> **Important:** The `worker.validator.image.tag` field is required when `worker.validator.enabled=true`. The chart will fail to render if this field is empty.

**Resource tuning:**

The default resource requests and limits are sized for a validator handling up to 50,000 operations with a 1 GiB JVM heap ceiling. Adjust these values based on your workload:

```yaml
worker:
  validator:
    resources:
      limits:
        memory: 2048Mi  # Increase for larger operation volumes
      requests:
        cpu: 200m       # Increase for faster validation throughput
        memory: 1024Mi  # Increase for larger operation volumes
```

### Step 3: Verify image pull credentials

The validator image is hosted on a private GitHub Container Registry (`ghcr.io/lerianstudio`). Ensure your cluster can pull the image using one of these methods:

#### Option 1: Use existing worker imagePullSecrets

If `worker.imagePullSecrets` is already configured for the worker image, the validator will inherit these credentials:

```yaml
worker:
  imagePullSecrets:
    - name: ghcr-credentials
```

#### Option 2: Configure node-level credentials

Alternatively, configure your cluster nodes with credentials to pull from `ghcr.io/lerianstudio`. Consult your Kubernetes distribution's documentation for node-level image pull configuration.

> **Warning:** If image pull credentials are not configured, the validator init container will remain in `Init:ImagePullBackOff` state, preventing the worker pod from starting.

### Step 4: Execute the upgrade

Run the upgrade command with your values override file (if enabling the validator):

```bash
helm upgrade reporter oci://registry-1.docker.io/lerianstudio/reporter-helm \
  --version 5.5.0 \
  -n reporter \
  -f values-override.yaml
```

If keeping the validator disabled, upgrade without overrides:

```bash
helm upgrade reporter oci://registry-1.docker.io/lerianstudio/reporter-helm \
  --version 5.5.0 \
  -n reporter
```

> **Note:** The upgrade will trigger a rolling restart of the worker Deployment. If KEDA autoscaling is enabled, new ScaledJob pods will include the validator configuration.

### Step 5: Verify deployment health

Check that all worker pods are running and healthy:

```bash
kubectl get pods -n reporter -l app.kubernetes.io/name=reporter-worker
```

If the validator is enabled, verify that the validator init container is running:

```bash
kubectl describe pod -n reporter -l app.kubernetes.io/name=reporter-worker | grep -A10 "Init Containers:"
```

Check worker logs to confirm validator connectivity (if enabled):

```bash
kubectl logs -n reporter -l app.kubernetes.io/name=reporter-worker --tail=50
```

Verify validator logs (if enabled):

```bash
kubectl logs -n reporter -l app.kubernetes.io/name=reporter-worker -c validator --tail=50
```

If the validator init container is stuck in `Init:ImagePullBackOff`, verify image pull credentials:

```bash
kubectl describe pod -n reporter -l app.kubernetes.io/name=reporter-worker | grep -A5 "Events:"
```

## Preview changes before upgrading

```bash
helm diff upgrade reporter oci://registry-1.docker.io/lerianstudio/reporter-helm -n reporter --version 5.5.0
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade reporter oci://registry-1.docker.io/lerianstudio/reporter-helm -n reporter --version 5.5.0
```
