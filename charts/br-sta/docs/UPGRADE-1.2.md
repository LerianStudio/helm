# Helm Upgrade from v1.1.2 to v1.2.0

## Topics

- **[Release scope](#release-scope)**
- **[Configuration changes](#configuration-changes)**
  - [New Reporter object storage bucket](#new-reporter-object-storage-bucket)
  - [Worker validation](#worker-validation)
- **[Configuration reference](#configuration-reference)**
- **[Migration steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Release scope

Chart 1.2.0 introduces a new required object storage bucket for the Reporter component when the worker is enabled. The chart now validates that `REPORTER_OBJECT_STORAGE_BUCKET` is configured before allowing worker deployment. This is a minor version bump that adds new configuration requirements without removing existing functionality.

The Reporter bucket must reside in the same object storage backend as the transfer bucket because the worker performs server-side copies from the Reporter bucket to the transfer bucket. Cross-store copies are not supported.

## Configuration changes

### New Reporter object storage bucket

The chart now requires a dedicated object storage bucket for Reporter artifacts when the worker component is enabled. This bucket is used to store approved artifacts that the worker copies into the transfer bucket.

**Before (v1.1.2):**

```yaml
global:
  objectStorage:
    sta:
      endpoint: "https://s3.sa-east-1.amazonaws.com"
      region: "sa-east-1"
      bucket: "br-sta-transfer"
    staAuditExports:
      bucket: "br-sta-audit-exports"
```

**After (v1.2.0):**

```yaml
global:
  objectStorage:
    sta:
      endpoint: "https://s3.sa-east-1.amazonaws.com"
      region: "sa-east-1"
      bucket: "br-sta-transfer"
    staAuditExports:
      bucket: "br-sta-audit-exports"
    reporter:
      bucket: "reporter-artifacts"
```

The Reporter bucket configuration inherits the same endpoint, region, and path style settings from the `sta` object storage configuration. Only the bucket name needs to be specified separately.

| Setting | v1.1.2 | v1.2.0 |
|---------|--------|--------|
| `global.objectStorage.reporter.bucket` | Not present | Required when worker is enabled |
| `REPORTER_OBJECT_STORAGE_BUCKET` environment variable | Not present | Added to ConfigMap |

> **Important:** The Reporter bucket must exist in the same S3-compatible backend as the transfer bucket. Server-side copy operations cannot cross storage backends.

### Worker validation

The chart now includes template validation that prevents deployment when the worker is enabled but the Reporter bucket is not configured. This validation runs during `helm upgrade` or `helm install` and will fail with a clear error message.

The validation checks the following configuration sources in order of precedence:

1. `worker.extraEnvVars` (highest precedence)
2. `worker.configmap.REPORTER_OBJECT_STORAGE_BUCKET`
3. `common.secrets.REPORTER_OBJECT_STORAGE_BUCKET` (when not using existing secret)
4. `global.objectStorage.reporter.bucket` or `common.objectStorage.reporter.bucket`

If none of these sources provide a non-empty bucket name and the worker is enabled, the chart will fail with:

```
ERROR: br-sta: REPORTER_OBJECT_STORAGE_BUCKET is required when the worker is enabled.
  set: global.objectStorage.reporter.bucket, common.objectStorage.reporter.bucket, worker.configmap or worker.extraEnvVars
```

> **Note:** If the worker is disabled (`worker.enabled: false`), the Reporter bucket configuration is optional and the validation is skipped.

## Configuration reference

### New environment variables

The following environment variable is now added to the ConfigMap and available to all components:

| Variable | Default | Description |
|----------|---------|-------------|
| `REPORTER_OBJECT_STORAGE_BUCKET` | `""` (empty, must be set when worker enabled) | The S3 bucket name where Reporter stores approved artifacts. The worker copies these artifacts to the transfer bucket. |

### New configuration fields

| Field | Required | Default | Description |
|-------|----------|---------|-------------|
| `global.objectStorage.reporter.bucket` | Yes, when worker is enabled | `""` | The bucket name for Reporter artifacts. Must be in the same storage backend as the transfer bucket. |
| `common.objectStorage.reporter.bucket` | No | `""` | Alternative location for Reporter bucket configuration (global takes precedence). |

## Migration steps

Follow these steps to upgrade from v1.1.2 to v1.2.0:

### 1. Create the Reporter bucket

Before upgrading, create the Reporter bucket in your S3-compatible object storage backend. The bucket must be in the same storage service as your transfer bucket.

**Example for AWS S3:**

```bash
aws s3 mb s3://reporter-artifacts --region sa-east-1
```

**Example for MinIO:**

```bash
mc mb myminio/reporter-artifacts
```

Ensure the bucket has appropriate access policies and that the credentials used by the br-sta worker have read/write permissions.

### 2. Update your values file

Add the Reporter bucket configuration to your values file. Use the same storage backend configuration as your transfer bucket.

```yaml
global:
  objectStorage:
    sta:
      endpoint: "https://s3.sa-east-1.amazonaws.com"
      region: "sa-east-1"
      bucket: "br-sta-transfer"
    staAuditExports:
      bucket: "br-sta-audit-exports"
    reporter:
      bucket: "reporter-artifacts"
```

> **Warning:** If you are using IRSA (IAM Roles for Service Accounts) or workload identity, ensure the service account has permissions for both the transfer bucket and the Reporter bucket.

### 3. Verify worker configuration

If the worker is enabled in your deployment, confirm that your complete values file includes the Reporter bucket configuration. If the worker is disabled, this configuration is optional but recommended for future use.

Check your current worker status:

```bash
helm get values br-sta -n br-sta | grep -A 2 "worker:"
```

### 4. Validate access credentials

Ensure that the AWS access credentials (or service account annotations) used by the worker have the necessary permissions for the Reporter bucket:

- `s3:GetObject` - to read approved artifacts
- `s3:PutObject` - to copy artifacts to the transfer bucket
- `s3:ListBucket` - to list bucket contents

If using IAM policies, update them to include the Reporter bucket ARN:

```json
{
  "Effect": "Allow",
  "Action": [
    "s3:GetObject",
    "s3:PutObject",
    "s3:ListBucket"
  ],
  "Resource": [
    "arn:aws:s3:::reporter-artifacts",
    "arn:aws:s3:::reporter-artifacts/*"
  ]
}
```

## Preview changes before upgrading

```bash
helm diff upgrade br-sta oci://ghcr.io/lerianstudio/br-sta-helm -n br-sta --version 1.2.0
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade br-sta oci://ghcr.io/lerianstudio/br-sta-helm -n br-sta --version 1.2.0
```
