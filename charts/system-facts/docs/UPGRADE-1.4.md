# Helm Upgrade from v1.3.3 to v1.4.0

This guide covers the upgrade of the `system-facts` Helm chart from version **1.3.3** to **1.4.0**. This is a minor release that updates the application version from **1.2.0-beta.4** to **1.2.0** (stable) across all components and introduces AWS IAM Roles Anywhere support for the worker.

---

## Topics

- **[Overview](#overview)**
- **[Breaking Changes](#breaking-changes)**
- **[Application Version Update](#application-version-update)**
  - [System Facts Service](#system-facts-service)
  - [Migrations Runner](#migrations-runner)
  - [Internal Facts Worker](#internal-facts-worker)
- **[Features](#features)**
  - [1. AWS IAM Roles Anywhere for Worker](#1-aws-iam-roles-anywhere-for-worker)
- **[Configuration Reference](#configuration-reference)**
  - [Worker AWS IAM Roles Anywhere Settings](#worker-aws-iam-roles-anywhere-settings)
- **[Migration Steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

---

## Overview

Version **1.4.0** promotes the application from beta to stable release and adds AWS IAM Roles Anywhere support for the worker component. Key changes:

- **Application version**: Updated from `1.2.0-beta.4` to `1.2.0` (stable)
- **Image tags**: All component image tags updated from `1.2.0-beta.4` to `1.2.0`
- **New feature**: Worker-specific AWS IAM Roles Anywhere configuration (`worker.aws.rolesAnywhere`)

This release changes:

- `Chart.yaml`: `version` (1.3.3 → 1.4.0) and `appVersion` (1.2.0-beta.4 → 1.2.0)
- `values.yaml`: Three image tag defaults and a new `worker.aws` configuration block
- Template files: `_worker.tpl` and `worker-deployment.yaml` to support IAM Roles Anywhere

The upgrade rolls the System Facts pods and the worker pods if `worker.enabled` is `true`. The migrations Job (`migrations.enabled`, default `false`) runs with the new image tag if enabled.

---

## Breaking Changes

**None.** This is a minor release with no breaking changes. The new `worker.aws.rolesAnywhere` configuration is opt-in (disabled by default). Existing values remain valid.

---

## Application Version Update

### System Facts Service

The System Facts service image tag has been updated to version **1.2.0** (stable release).

**Image tag change:**

| Setting | v1.3.3 | v1.4.0 |
|---------|--------|--------|
| `system-facts.image.tag` | `"1.2.0-beta.4"` | `"1.2.0"` |

**Before (v1.3.3):**

```yaml
system-facts:
  image:
    repository: ghcr.io/lerianstudio/system-facts
    tag: "1.2.0-beta.4"
    pullPolicy: IfNotPresent
```

**After (v1.4.0):**

```yaml
system-facts:
  image:
    repository: ghcr.io/lerianstudio/system-facts
    tag: "1.2.0"
    pullPolicy: IfNotPresent
```

**Operational impact:**

When you upgrade to v1.4.0, Kubernetes performs a rolling update of the System Facts Deployment to run the `1.2.0` image. The chart defaults are `RollingUpdate` with `maxSurge: 1` and `maxUnavailable: 1`, one replica (`system-facts.replicaCount: 1`, `autoscaling.minReplicas: 1`) and a PodDisruptionBudget with `maxUnavailable: 1`. With a single replica, the old pod can be removed before the new one is Ready, so expect a short interruption. Run two or more replicas to keep the service available during the rollout.

> **Note:** If you have overridden `system-facts.image.tag` in your values file, remove the override to use the chart default, or update it to `"1.2.0"` explicitly. A pinned tag keeps the old image, but the pods still roll because of the `helm.sh/chart` label.

### Migrations Runner

The migrations runner image tag has been updated from `1.2.0-beta.4` to `1.2.0`.

**Image tag change:**

| Setting | v1.3.3 | v1.4.0 |
|---------|--------|--------|
| `migrations.image.tag` | `"1.2.0-beta.4"` | `"1.2.0"` |

**Before (v1.3.3):**

```yaml
migrations:
  image:
    repository: ghcr.io/lerianstudio/system-facts-migrations
    tag: "1.2.0-beta.4"
    pullPolicy: IfNotPresent
```

**After (v1.4.0):**

```yaml
migrations:
  image:
    repository: ghcr.io/lerianstudio/system-facts-migrations
    tag: "1.2.0"
    pullPolicy: IfNotPresent
```

**Operational impact:**

`migrations.enabled` defaults to `false`; if you have not enabled it, nothing changes here. If it is `true`, the Job runs with the `1.2.0` runner image. The Job is an ArgoCD Sync hook (`argocd.argoproj.io/hook: Sync`, delete policy `BeforeHookCreation,HookSucceeded`). It is deliberately not PreSync, because it reads `POSTGRES_PASSWORD` from a Secret this chart renders, and the chart has no `helm.sh/hook` annotation, so Helm does not order it before the Deployment. A failed Sync hook fails the ArgoCD sync.

> **Important:** The migrations Job applies the root schema sequence (`/migrations`, table `schema_migrations`) only. The tenant-partition sequence stays with the service. Review the application release notes for schema changes between `1.2.0-beta.4` and `1.2.0`.

### Internal Facts Worker

The internal facts worker image tag has been updated from `1.2.0-beta.4` to `1.2.0`.

**Image tag change:**

| Setting | v1.3.3 | v1.4.0 |
|---------|--------|--------|
| `worker.image.tag` | `"1.2.0-beta.4"` | `"1.2.0"` |

**Before (v1.3.3):**

```yaml
worker:
  image:
    repository: ghcr.io/lerianstudio/system-facts-worker
    tag: "1.2.0-beta.4"
    pullPolicy: IfNotPresent
```

**After (v1.4.0):**

```yaml
worker:
  image:
    repository: ghcr.io/lerianstudio/system-facts-worker
    tag: "1.2.0"
    pullPolicy: IfNotPresent
```

**Operational impact:**

`worker.enabled` defaults to `false`; if you have not enabled it, nothing changes here. If it is `true`, Kubernetes performs a rolling update of the worker Deployment to the `1.2.0` image. The chart defaults are `maxSurge: 1` and `maxUnavailable: 0`, so a new pod starts before the old one is removed.

> **Note:** The worker consumes events from RedPanda. Each replaced pod closes its consumer on shutdown; the chart enforces `worker.terminationGracePeriodSeconds` of at least `60` (consumer close 30 s, admin drain 10 s, telemetry flush) so that close can finish.

---

## Features

### 1. AWS IAM Roles Anywhere for Worker

Version 1.4.0 introduces AWS IAM Roles Anywhere support specifically for the worker component. This feature enables the worker to authenticate to AWS services (such as Secrets Manager for multi-tenant M2M credentials) using X.509 certificates instead of long-lived access keys, following the principle of least privilege.

**Why this matters:**

In multi-tenant mode, the worker reads per-tenant machine-to-machine credentials from AWS Secrets Manager. Previously, this required either EKS IRSA (in-cluster only) or long-lived IAM access keys. IAM Roles Anywhere allows workloads outside EKS (e.g., on-premises Kubernetes, other cloud providers) to assume an IAM role using a certificate issued by a trusted Certificate Authority, eliminating the need for static credentials.

**Key characteristics:**

- **Worker-specific**: The `worker.aws.rolesAnywhere` configuration is separate from the API's top-level `aws.rolesAnywhere` block. The worker has its own IAM role, certificate, and trust anchor. Enabling it adds the `aws-signing-helper` sidecar to the worker pod only, never to the API.
- **Least privilege**: Only the worker receives the Secrets Manager grant; the API carries no sidecar and no AWS credentials.
- **Certificate-based**: The worker pod mounts an X.509 client certificate (from a Kubernetes Secret) that the sidecar exchanges for temporary AWS credentials via the IAM Roles Anywhere service.
- **IMDS emulation**: The sidecar exposes a local IMDS endpoint (default port `9911`) that the AWS SDK in the worker container queries for credentials.

**When to use:**

Enable `worker.aws.rolesAnywhere` when:

- The worker runs outside EKS (on-premises, GKE, AKS, bare-metal Kubernetes) and needs AWS Secrets Manager access
- You want to avoid long-lived IAM access keys
- You have an IAM Roles Anywhere trust anchor configured with your Certificate Authority

Do not enable it if:

- The worker runs in EKS and you use IRSA (IAM Roles for Service Accounts) instead
- The worker does not use multi-tenant mode (`worker.multiTenant.enabled: false`)

**Template changes:**

The worker Deployment template (`worker-deployment.yaml`) now conditionally includes:

1. **Sidecar container**: The `aws-signing-helper` container runs alongside the worker, exchanges the certificate for credentials, and serves them on a local IMDS endpoint.
2. **IMDS environment variables**: `AWS_EC2_METADATA_SERVICE_ENDPOINT` and `AWS_EC2_METADATA_SERVICE_ENDPOINT_MODE` point the AWS SDK to the sidecar.
3. **Certificate volume**: A Secret volume mounts the X.509 client certificate (`tls.crt` and `tls.key`) at `/var/run/secrets/aws/iam-tls`.
4. **Pod fsGroup**: The pod's `securityContext.fsGroup` is set to `65532` so the non-root worker container can read the certificate files.
5. **AWS_REGION environment variable**: The worker ConfigMap now includes `AWS_REGION` when `worker.aws.rolesAnywhere.enabled` is `true`, because the Go SDK's `LoadDefaultConfig` does not read the region from the sidecar IMDS.

**Before (v1.3.3):**

The worker Deployment had no AWS-specific configuration. The pod ran a single container with no sidecar, no IMDS environment variables, and no certificate volume.

```yaml
spec:
  template:
    spec:
      automountServiceAccountToken: false
      terminationGracePeriodSeconds: 60
      securityContext:
        runAsNonRoot: true
        runAsUser: 65532
      containers:
        - name: internal-facts-worker
          image: ghcr.io/lerianstudio/system-facts-worker:1.2.0-beta.4
          env:
            - name: WORKER_CONCURRENCY
              valueFrom:
                configMapKeyRef:
                  name: system-facts-worker
                  key: WORKER_CONCURRENCY
```

**After (v1.4.0):**

When `worker.aws.rolesAnywhere.enabled` is `true`, the Deployment includes the sidecar, IMDS environment variables, the certificate volume, and `fsGroup`:

```yaml
spec:
  template:
    spec:
      automountServiceAccountToken: false
      terminationGracePeriodSeconds: 60
      securityContext:
        runAsNonRoot: true
        runAsUser: 65532
        fsGroup: 65532
      containers:
        - name: internal-facts-worker
          image: ghcr.io/lerianstudio/system-facts-worker:1.2.0
          env:
            - name: WORKER_CONCURRENCY
              valueFrom:
                configMapKeyRef:
                  name: system-facts-worker
                  key: WORKER_CONCURRENCY
            - name: AWS_EC2_METADATA_SERVICE_ENDPOINT
              value: "http://127.0.0.1:9911"
            - name: AWS_EC2_METADATA_SERVICE_ENDPOINT_MODE
              value: "IPv4"
        - name: aws-signing-helper
          image: public.ecr.aws/rolesanywhere/credential-helper:latest-amd64
          args:
            - serve
            - --port
            - "9911"
            - --certificate
            - /var/run/secrets/aws/iam-tls/tls.crt
            - --private-key
            - /var/run/secrets/aws/iam-tls/tls.key
            - --trust-anchor-arn
            - arn:aws:rolesanywhere:us-east-2:123456789012:trust-anchor/abc123
            - --profile-arn
            - arn:aws:rolesanywhere:us-east-2:123456789012:profile/def456
            - --role-arn
            - arn:aws:iam::123456789012:role/system-facts-worker
          volumeMounts:
            - name: aws-iam-tls
              mountPath: /var/run/secrets/aws/iam-tls
              readOnly: true
      volumes:
        - name: aws-iam-tls
          secret:
            secretName: system-facts-worker-iam-tls
            defaultMode: 0400
```

**Operational impact:**

- **No impact if disabled**: The feature is opt-in. If `worker.aws.rolesAnywhere.enabled` is `false` (default), the worker Deployment remains unchanged.
- **Sidecar resource usage**: The sidecar defaults to `requests: {cpu: 10m, memory: 64Mi}` and `limits: {cpu: 100m, memory: 128Mi}`. This is minimal overhead.
- **Certificate rotation**: The worker reads the certificate from a Kubernetes Secret. To rotate the certificate, update the Secret; the chart does not manage certificate lifecycle.
- **Validation**: The chart validates that `trustAnchorArn`, `profileArn`, and `roleArn` are set when `enabled` is `true`. A missing ARN fails the Helm install/upgrade with a clear error message.

**New environment variable:**

When `worker.aws.rolesAnywhere.enabled` is `true`, the worker ConfigMap includes:

| Variable | Default | Description |
|----------|---------|-------------|
| `AWS_REGION` | `us-east-2` (from `worker.aws.rolesAnywhere.region`) | AWS region for the credential exchange and Secrets Manager client. The Go SDK does not read the region from the sidecar IMDS, so it must be set explicitly. |

> **Important:** The `AWS_REGION` environment variable is emitted only when `worker.aws.rolesAnywhere.enabled` is `true`. If you set `AWS_REGION` via `worker.configmap` or `worker.extraEnvVars`, those values take precedence (highest priority).

---

## Configuration Reference

### Worker AWS IAM Roles Anywhere Settings

The new `worker.aws.rolesAnywhere` configuration block enables certificate-based AWS authentication for the worker. All settings are under the `worker.aws.rolesAnywhere` key.

| Setting | Type | Default | Required | Description |
|---------|------|---------|----------|-------------|
| `enabled` | bool | `false` | No | Enable IAM Roles Anywhere for the worker. Adds the `aws-signing-helper` sidecar, IMDS environment variables, certificate volume, and `fsGroup` to the worker pod. |
| `trustAnchorArn` | string | `""` | Yes (when enabled) | IAM Roles Anywhere trust anchor ARN. The trust anchor links your Certificate Authority to AWS. Example: `arn:aws:rolesanywhere:us-east-2:123456789012:trust-anchor/abc123` |
| `profileArn` | string | `""` | Yes (when enabled) | IAM Roles Anywhere profile ARN. The profile defines which roles can be assumed. Example: `arn:aws:rolesanywhere:us-east-2:123456789012:profile/def456` |
| `roleArn` | string | `""` | Yes (when enabled) | The worker's IAM role ARN to assume. This role must trust the profile and grant Secrets Manager access. Example: `arn:aws:iam::123456789012:role/system-facts-worker` |
| `region` | string | `"us-east-2"` | No | AWS region for the credential exchange. Also sets the worker's `AWS_REGION` environment variable. |
| `sessionDuration` | int | `3600` | No | Session duration (seconds) for issued credentials. Must be between 900 and 43200. |
| `certificateSecretName` | string | `"system-facts-worker-iam-tls"` | No | Name of the Kubernetes Secret holding the worker's X.509 client certificate. The Secret must have `tls.crt` and `tls.key` keys. The certificate's Common Name (CN) must match the subject the worker's IAM role trusts (typically `internal-facts-worker`). |
| `sidecar.image.repository` | string | `"public.ecr.aws/rolesanywhere/credential-helper"` | No | Credential-helper sidecar image repository. |
| `sidecar.image.tag` | string | `"latest-amd64"` | No | Credential-helper sidecar image tag. |
| `sidecar.image.pullPolicy` | string | `"IfNotPresent"` | No | Sidecar image pull policy. |
| `sidecar.port` | int | `9911` | No | Local IMDS port the sidecar listens on. The worker container queries this port for credentials. |
| `sidecar.resources.requests.cpu` | string | `"10m"` | No | Sidecar CPU request. |
| `sidecar.resources.requests.memory` | string | `"64Mi"` | No | Sidecar memory request. |
| `sidecar.resources.limits.cpu` | string | `"100m"` | No | Sidecar CPU limit. |
| `sidecar.resources.limits.memory` | string | `"128Mi"` | No | Sidecar memory limit. |

**Example configuration:**

```yaml
worker:
  enabled: true
  multiTenant:
    enabled: true
  aws:
    rolesAnywhere:
      enabled: true
      trustAnchorArn: "arn:aws:rolesanywhere:us-east-2:123456789012:trust-anchor/abc123"
      profileArn: "arn:aws:rolesanywhere:us-east-2:123456789012:profile/def456"
      roleArn: "arn:aws:iam::123456789012:role/system-facts-worker"
      region: "us-east-2"
      sessionDuration: 3600
      certificateSecretName: "system-facts-worker-iam-tls"
      sidecar:
        image:
          repository: "public.ecr.aws/rolesanywhere/credential-helper"
          tag: "latest-amd64"
          pullPolicy: IfNotPresent
        port: 9911
        resources:
          requests:
            cpu: 10m
            memory: 64Mi
          limits:
            cpu: 100m
            memory: 128Mi
```

> **Note:** The three ARNs (`trustAnchorArn`, `profileArn`, `roleArn`) are required when `enabled` is `true`. The chart validates their presence and fails the upgrade with a clear error message if any is missing.

**Certificate Secret format:**

The certificate Secret must be a `kubernetes.io/tls` type Secret with `tls.crt` and `tls.key` keys. Create it before enabling IAM Roles Anywhere:

```bash
kubectl create secret tls system-facts-worker-iam-tls \
  --cert=/path/to/worker-cert.pem \
  --key=/path/to/worker-key.pem \
  --namespace system-facts
```

The certificate's Common Name (CN) must match the subject the worker's IAM role trusts. For example, if the role's trust policy requires `CN=internal-facts-worker`, the certificate must have that CN.

---

## Migration Steps

No values changes are required unless you want to enable the new IAM Roles Anywhere feature. Apply the upgrade without `--reuse-values`, as shown in Step 3.

### Step 1: Verify current deployment

Confirm your current chart version:

```bash
helm list -n system-facts
```

The `CHART` column should show `system-facts-helm-1.3.3` and `APP VERSION` should show `1.2.0-beta.4`.

### Step 2: Review application release notes

Before upgrading, review the System Facts application release notes for version `1.2.0`, in particular any changes between the beta and stable releases.

> **Important:** This Helm chart upgrade updates the image tags from beta to stable. Any application-level changes are documented in the application release notes, not in this Helm upgrade guide.

### Step 3: (Optional) Enable IAM Roles Anywhere for worker

If you want to enable the new IAM Roles Anywhere feature for the worker, follow these steps before upgrading:

#### Step 3a: Create the certificate Secret

Create a Kubernetes Secret with the worker's X.509 client certificate:

```bash
kubectl create secret tls system-facts-worker-iam-tls \
  --cert=/path/to/worker-cert.pem \
  --key=/path/to/worker-key.pem \
  --namespace system-facts
```

> **Note:** The certificate's Common Name (CN) must match the subject the worker's IAM role trusts (typically `internal-facts-worker`).

#### Step 3b: Update your values file

Add the `worker.aws.rolesAnywhere` configuration to your values file:

```yaml
worker:
  enabled: true
  multiTenant:
    enabled: true
  aws:
    rolesAnywhere:
      enabled: true
      trustAnchorArn: "arn:aws:rolesanywhere:us-east-2:123456789012:trust-anchor/abc123"
      profileArn: "arn:aws:rolesanywhere:us-east-2:123456789012:profile/def456"
      roleArn: "arn:aws:iam::123456789012:role/system-facts-worker"
      region: "us-east-2"
      certificateSecretName: "system-facts-worker-iam-tls"
```

Replace the ARNs with your actual IAM Roles Anywhere trust anchor, profile, and role ARNs.

> **Important:** The three ARNs are required. The chart validates their presence and fails the upgrade if any is missing.

### Step 4: Apply the upgrade

Upgrade to version `1.4.0`, keeping your existing values:

```bash
helm upgrade system-facts oci://ghcr.io/lerianstudio/system-facts-helm \
  --version 1.4.0 \
  --namespace system-facts \
  --reset-then-reuse-values
```

If you updated your values file in Step 3, pass it explicitly:

```bash
helm upgrade system-facts oci://ghcr.io/lerianstudio/system-facts-helm \
  --version 1.4.0 \
  --namespace system-facts \
  --values values.yaml
```

> **Warning:** Do not use `--reuse-values` for this upgrade. Helm then replaces the new chart's built-in defaults with the previous release's, so the image tags stay at `1.2.0-beta.4` instead of moving to `1.2.0`. `--reset-then-reuse-values` (Helm 3.14 or later) takes the new defaults and applies the values you set on the previous release on top.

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

The `CHART` column should show `system-facts-helm-1.4.0` and `APP VERSION` should show `1.2.0`.

Verify that all pods are running the new image version:

```bash
kubectl get pods -n system-facts -o jsonpath='{range .items[*]}{.metadata.name}{"\t"}{.spec.containers[*].image}{"\n"}{end}'
```

Expected output should show `ghcr.io/lerianstudio/system-facts:1.2.0` for the service and `ghcr.io/lerianstudio/system-facts-worker:1.2.0` for the worker (if enabled).

If you enabled IAM Roles Anywhere, verify the worker pod has the sidecar:

```bash
kubectl get pod -n system-facts -l app.kubernetes.io/component=worker -o jsonpath='{.items[0].spec.containers[*].name}'
```

Expected output should show `internal-facts-worker aws-signing-helper`.

### Step 7: Test the service

Verify the service is responding correctly:

```bash
kubectl port-forward -n system-facts svc/system-facts 8080:8080
curl http://localhost:8080/health
```

If the worker is enabled and you enabled IAM Roles Anywhere, check the worker logs to confirm it can authenticate to AWS:

```bash
kubectl logs -n system-facts -l app.kubernetes.io/component=worker -c internal-facts-worker --tail=50
```

Look for log entries indicating successful credential retrieval or Secrets Manager access. If you see authentication errors, verify the certificate Secret, ARNs, and IAM role trust policy.

---

## Preview changes before upgrading

```bash
helm diff upgrade system-facts oci://ghcr.io/lerianstudio/system-facts-helm --namespace system-facts --version 1.4.0
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

---

## Command to upgrade

```bash
helm upgrade system-facts oci://ghcr.io/lerianstudio/system-facts-helm --namespace system-facts --version 1.4.0
```
