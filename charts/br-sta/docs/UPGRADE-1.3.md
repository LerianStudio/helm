# Helm Upgrade from v1.2.2 to v1.3.0

## Topics

- **[Release scope](#release-scope)**
- **[Features](#features)**
  - [1. AWS KMS credential envelope encryption](#1-aws-kms-credential-envelope-encryption)
  - [2. Image tag digest suffix support](#2-image-tag-digest-suffix-support)
  - [3. Migrations image tag default](#3-migrations-image-tag-default)
- **[Configuration Reference](#configuration-reference)**
  - [New environment variables](#new-environment-variables)
  - [Updated values documentation](#updated-values-documentation)
- **[Migration Steps](#migration-steps)**
  - [Option 1: Continue with envvar provider (no action required)](#option-1-continue-with-envvar-provider-no-action-required)
  - [Option 2: Migrate to AWS KMS](#option-2-migrate-to-aws-kms)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Release scope

Chart 1.3.0 introduces AWS KMS as an alternative credential envelope encryption provider, adds support for image tag digest suffixes in version validation, and changes the default migrations image tag from empty string to `appVersion`. The release does not change workload resource templates or existing `envvar` provider behavior. Operators using the default `envvar` provider with `MASTER_KEYS` can upgrade without configuration changes. Operators who wish to adopt AWS KMS must upgrade to application image `1.7.0-beta.8` or later and configure three new settings.

The chart now validates that `MASTER_KEY_PROVIDER`, `KMS_AWS_KEY_ROLE_ARN`, and `KMS_AWS_KEY_NAMESPACE` are set exclusively in `common.configmap` and rejects these keys in `worker.configmap`, `common.secrets`, `common.secretRefs`, or component `extraEnvVars`. This prevents configuration drift between the manager and worker, which must use the same encryption provider to open stored credentials.

The migrations Job now defaults to `appVersion` when `migrations.image.tag` is unset, aligning its behavior with the manager and worker. Previously, an empty `migrations.image.tag` would fail validation if the manager or worker used a custom tag above `appVersion`. The validation logic now strips `@digest` suffixes before comparing SemVer tags, allowing operators to pin images by digest without breaking version checks.

## Features

### 1. AWS KMS credential envelope encryption

Chart 1.3.0 adds support for AWS KMS as a credential envelope encryption provider. The existing `envvar` provider (which reads hex key material from `MASTER_KEYS`) remains the default and continues to work unchanged. The new `aws-kms` provider retrieves encryption keys from AWS KMS instead of requiring `MASTER_KEYS` in Secrets.

**Why this matters:**

- Eliminates the need to store hex encryption keys in Kubernetes Secrets
- Integrates with AWS IAM roles and KMS key policies for access control
- Requires application image `1.7.0-beta.8` or later (earlier images refuse to boot with `MASTER_KEY_PROVIDER=aws-kms`)

**Provider comparison:**

| Setting | envvar (default) | aws-kms |
|---------|------------------|---------|
| `MASTER_KEY_PROVIDER` | `envvar` or blank | `aws-kms` |
| `MASTER_KEYS` required | Yes (hex key material) | No (retrieved from KMS) |
| `MASTER_KEY_VERSION` required | Yes | No |
| `KMS_AWS_KEY_ROLE_ARN` required | No | Yes |
| `KMS_AWS_KEY_NAMESPACE` required | No | Yes |
| Minimum image version | Any | `1.7.0-beta.8` |

**How the chart enforces consistency:**

The chart validates that `MASTER_KEY_PROVIDER`, `KMS_AWS_KEY_ROLE_ARN`, and `KMS_AWS_KEY_NAMESPACE` are set only in `common.configmap`. Setting these keys in `worker.configmap`, `common.secrets`, `common.secretRefs`, or component `extraEnvVars` will fail validation with an error message directing the operator to `common.configmap`. This ensures the manager and worker use the same encryption provider.

**Before (v1.2.2):**

```yaml
common:
  credentials:
    masterKeyVersion: "1"
  secrets:
    MASTER_KEYS: "1:0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
```

**After (v1.3.0) with envvar (unchanged):**

```yaml
common:
  credentials:
    masterKeyVersion: "1"
  secrets:
    MASTER_KEYS: "1:0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
```

**After (v1.3.0) with aws-kms:**

```yaml
manager:
  image:
    tag: "1.7.0-beta.8"
worker:
  enabled: true
  image:
    tag: "1.7.0-beta.8"
common:
  configmap:
    MASTER_KEY_PROVIDER: "aws-kms"
    KMS_AWS_KEY_ROLE_ARN: "arn:aws:iam::123456789012:role/br-sta-kms-role"
    KMS_AWS_KEY_NAMESPACE: "br-sta-production"
    AWS_REGION: "us-east-1"
  # MASTER_KEYS and masterKeyVersion are not required with aws-kms
```

> **Important:** When using `aws-kms`, the chart does not validate `MASTER_KEYS` or `MASTER_KEY_VERSION`. Ensure the IAM role and KMS key namespace are correctly configured in AWS before upgrading.

> **Warning:** Images below `1.7.0-beta.8` will refuse to boot with `MASTER_KEY_PROVIDER=aws-kms`. The chart will fail validation if you set `aws-kms` with an older image tag.

### 2. Image tag digest suffix support

The chart now strips `@sha256:...` digest suffixes before comparing image tags in SemVer validation. This allows operators to pin images by digest for reproducibility without breaking version checks.

**Why this matters:**

- Operators can use `manager.image.tag: "1.7.0@sha256:abc123..."` for immutable image references
- The chart correctly compares `1.7.0` against minimum version requirements, ignoring the digest
- Prevents validation failures when using digest-pinned tags with features that require minimum versions

**Example:**

```yaml
manager:
  image:
    tag: "1.7.0-beta.8@sha256:1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef"
worker:
  enabled: true
  image:
    tag: "1.7.0-beta.8@sha256:1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef"
common:
  configmap:
    MASTER_KEY_PROVIDER: "aws-kms"
    KMS_AWS_KEY_ROLE_ARN: "arn:aws:iam::123456789012:role/br-sta-kms-role"
    KMS_AWS_KEY_NAMESPACE: "br-sta-production"
```

The chart extracts `1.7.0-beta.8` from each tag and validates it meets the `1.7.0-beta.8` minimum for `aws-kms`.

### 3. Migrations image tag default

The `migrations.image.tag` field now defaults to `appVersion` when unset, matching the behavior of `manager.image.tag` and `worker.image.tag`. Previously, an empty `migrations.image.tag` would be treated as a non-SemVer tag and could fail validation if the manager or worker used a custom tag above `appVersion`.

**Why this matters:**

- Simplifies configuration: operators no longer need to explicitly set `migrations.image.tag` to match custom manager/worker tags
- Prevents validation failures when upgrading manager/worker images without updating migrations
- The chart still enforces that the migrations tag is never below the highest manager/worker tag

**Before (v1.2.2):**

| Setting | Default | Behavior |
|---------|---------|----------|
| `migrations.image.tag` | `""` (empty string) | Treated as non-SemVer; validation could fail if manager/worker used custom tags |

**After (v1.3.0):**

| Setting | Default | Behavior |
|---------|---------|----------|
| `migrations.image.tag` | `appVersion` | Defaults to chart's `appVersion`; automatically tracks manager/worker when they use defaults |

**Example scenario:**

```yaml
manager:
  image:
    tag: "1.7.0"
worker:
  enabled: true
  image:
    tag: "1.7.0"
# migrations.image.tag is unset
```

In v1.2.2, this would fail validation because the empty migrations tag is non-SemVer and cannot be compared to `1.7.0`. In v1.3.0, `migrations.image.tag` defaults to `appVersion`, and the chart validates that `appVersion >= 1.7.0`.

> **Note:** The chart still validates that the migrations tag is never below the highest manager/worker tag. If you set custom tags, ensure the migrations tag is at least as high as the application tags.

## Configuration Reference

### New environment variables

The following environment variables are introduced in v1.3.0 for AWS KMS credential encryption:

| Variable | Default | Description | Set via |
|----------|---------|-------------|---------|
| `MASTER_KEY_PROVIDER` | `envvar` | Credential encryption provider: `envvar` (reads `MASTER_KEYS`) or `aws-kms` (retrieves keys from AWS KMS) | `common.configmap.MASTER_KEY_PROVIDER` |
| `KMS_AWS_KEY_ROLE_ARN` | (none) | AWS IAM role ARN for KMS access; required when `MASTER_KEY_PROVIDER=aws-kms` | `common.configmap.KMS_AWS_KEY_ROLE_ARN` |
| `KMS_AWS_KEY_NAMESPACE` | (none) | KMS key namespace identifier; required when `MASTER_KEY_PROVIDER=aws-kms` | `common.configmap.KMS_AWS_KEY_NAMESPACE` |
| `AWS_REGION` | (none) | AWS region for KMS; set manually in `common.configmap` when using `aws-kms` | `common.configmap.AWS_REGION` |

> **Important:** These variables must be set in `common.configmap` only. The chart will fail validation if they appear in `worker.configmap`, `common.secrets`, `common.secretRefs`, or component `extraEnvVars`.

### Updated values documentation

The `common.credentials` documentation in `values.yaml` has been updated to reflect the two encryption modes:

**Before (v1.2.2):**

```yaml
common:
  # -- Credential envelope encryption: masterKeyVersion (MASTER_KEY_VERSION, the
  # active version inside MASTER_KEYS). MASTER_KEYS is ALWAYS required (the
  # manager aborts boot without it); the image reads hex key material only.
  credentials: {}
```

**After (v1.3.0):**

```yaml
common:
  # -- Credential envelope encryption: masterKeyVersion (MASTER_KEY_VERSION, the
  # active version inside MASTER_KEYS). Two modes, chosen by
  # common.configmap.MASTER_KEY_PROVIDER: envvar (default) requires MASTER_KEYS
  # (hex key material); aws-kms requires common.configmap.KMS_AWS_KEY_ROLE_ARN and
  # KMS_AWS_KEY_NAMESPACE (and sets AWS_REGION), and needs no MASTER_KEYS.
  credentials: {}
```

## Migration Steps

### Option 1: Continue with envvar provider (no action required)

If you are using the default `envvar` provider with `MASTER_KEYS` in `common.secrets`, no configuration changes are required. The upgrade will preserve your existing encryption setup.

**Verify your current configuration includes:**

```yaml
common:
  credentials:
    masterKeyVersion: "1"  # or your active version
  secrets:
    MASTER_KEYS: "1:0123456789abcdef..."
```

Proceed directly to [Preview changes before upgrading](#preview-changes-before-upgrading).

### Option 2: Migrate to AWS KMS

To adopt AWS KMS credential encryption, follow these steps:

1. **Verify prerequisites:**
   - AWS IAM role with KMS access is configured
   - KMS key namespace is created in AWS
   - Application images are `1.7.0-beta.8` or later

2. **Prepare your complete values file** with the new KMS configuration:

```yaml
manager:
  image:
    tag: "1.7.0-beta.8"  # or later
worker:
  enabled: true
  image:
    tag: "1.7.0-beta.8"  # or later
migrations:
  image:
    tag: "1.7.0-beta.8"  # or later
common:
  configmap:
    MASTER_KEY_PROVIDER: "aws-kms"
    KMS_AWS_KEY_ROLE_ARN: "arn:aws:iam::123456789012:role/br-sta-kms-role"
    KMS_AWS_KEY_NAMESPACE: "br-sta-production"
    AWS_REGION: "us-east-1"
  # Remove or comment out MASTER_KEYS and masterKeyVersion:
  # credentials:
  #   masterKeyVersion: "1"
  # secrets:
  #   MASTER_KEYS: "..."
```

3. **Remove conflicting configuration:**
   - Delete `common.credentials.masterKeyVersion`
   - Delete `common.secrets.MASTER_KEYS`
   - Ensure `MASTER_KEY_PROVIDER`, `KMS_AWS_KEY_ROLE_ARN`, and `KMS_AWS_KEY_NAMESPACE` are not set in `worker.configmap`, `common.secretRefs`, or component `extraEnvVars`

4. **Test AWS KMS access** before upgrading:
   - Verify the IAM role can assume the KMS key role
   - Verify the KMS key namespace exists and is accessible
   - Test encryption/decryption operations outside the cluster if possible

5. **Preview and upgrade** using the complete values file (see sections below)

> **Warning:** Switching from `envvar` to `aws-kms` changes how the application retrieves encryption keys. Existing encrypted credentials in the database will be decrypted using the new KMS-backed keys. Ensure the KMS configuration is correct before upgrading, and test the rollout in a non-production environment first.

> **Note:** The chart does not migrate existing `MASTER_KEYS` data to AWS KMS. You must provision the KMS key namespace with equivalent key material separately, or re-encrypt credentials after the upgrade.

## Preview changes before upgrading

```bash
helm diff upgrade br-sta oci://ghcr.io/lerianstudio/br-sta-helm -n br-sta --version 1.3.0
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade br-sta oci://ghcr.io/lerianstudio/br-sta-helm -n br-sta --version 1.3.0
```
