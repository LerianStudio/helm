<!-- {% raw %} -->
# Helm Upgrade from v1.1.2 to v1.2.0

## Topics

- **[Overview](#overview)**
- **[AWS KMS master key provider](#aws-kms-master-key-provider)**
  - [1. New key management mode](#1-new-key-management-mode)
  - [2. Configuration requirements](#2-configuration-requirements)
  - [3. Configuration precedence](#3-configuration-precedence)
  - [4. Validation rules](#4-validation-rules)
- **[Configuration reference](#configuration-reference)**
  - [New environment variables](#new-environment-variables)
  - [Modified environment variables](#modified-environment-variables)
- **[Migration scenarios](#migration-scenarios)**
  - [Scenario 1: Continue using envvar mode (default)](#scenario-1-continue-using-envvar-mode-default)
  - [Scenario 2: Migrate to AWS KMS mode](#scenario-2-migrate-to-aws-kms-mode)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

Chart version 1.2.0 is a **minor release** that adds support for AWS KMS as an alternative master key provider. This enables per-tenant, per-declarant encryption key management using AWS KMS instead of a single shared master key stored in Kubernetes secrets.

**No breaking changes for existing installations.** The default behavior remains unchanged: applications continue using the `CCS_CRYPTO_MASTER_KEY` secret with the implicit `envvar` provider mode. The new `aws-kms` mode is opt-in and requires application image version 1.4.0-beta.20 or later.

| Aspect | v1.1.2 | v1.2.0 |
|--------|--------|--------|
| Chart version | 1.1.2 | 1.2.0 |
| App version | 1.3.1 | 1.3.1 (unchanged) |
| Breaking changes | N/A | None |
| New configuration fields | N/A | `brCcs.configmap.MASTER_KEY_PROVIDER`, `brCcs.configmap.KMS_AWS_KEY_NAMESPACE`, `brCcs.configmap.KMS_AWS_KEY_ROLE_ARN` |
| New environment variables | N/A | `MASTER_KEY_PROVIDER`, `KMS_AWS_KEY_NAMESPACE`, `KMS_AWS_KEY_ROLE_ARN` (conditional) |
| Master key requirement | Always required | Optional when `MASTER_KEY_PROVIDER=aws-kms` |

## AWS KMS master key provider

### 1. New key management mode

The chart now supports two master key provider modes:

| Mode | Description | Master Key Required | Additional Requirements |
|------|-------------|---------------------|------------------------|
| `envvar` (default) | Single AES-256-GCM master key stored in `CCS_CRYPTO_MASTER_KEY` secret wraps all tenant and declarant credentials | Yes | None |
| `aws-kms` | AWS KMS manages one key per tenant and declarant; no shared master key | No (refused) | `KMS_AWS_KEY_NAMESPACE`, `KMS_AWS_KEY_ROLE_ARN`, `AWS_REGION`, image 1.4.0-beta.20+ |

**Key differences:**

- **`envvar` mode:** All encrypted data (tenant credentials, declarant secrets) is protected by a single master key that must be securely stored and rotated manually. This is the existing behavior in v1.1.2 and remains the default in v1.2.0.

- **`aws-kms` mode:** Each tenant and declarant gets a dedicated KMS key in AWS. The application uses IAM role authentication to access KMS for encryption/decryption operations. No master key is stored in Kubernetes secrets. KMS key lifecycle (creation, rotation, deletion) is managed through AWS.

> **Important:** Data encrypted with `envvar` mode (image 1.3.1) cannot be decrypted by `aws-kms` mode (image 1.4.0+), and vice versa. Migrating between modes requires a data migration procedure. Follow the br-ccs application runbook before changing `MASTER_KEY_PROVIDER`.

### 2. Configuration requirements

#### envvar mode (default)

**Before (v1.1.2):**

```yaml
brCcs:
  secrets:
    CCS_CRYPTO_MASTER_KEY: "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
```

**After (v1.2.0):**

```yaml
brCcs:
  configmap:
    MASTER_KEY_PROVIDER: "envvar"  # or omit (default)
  secrets:
    CCS_CRYPTO_MASTER_KEY: "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
```

No changes required. Existing installations continue working without modification.

#### aws-kms mode (new)

**Required configuration (v1.2.0):**

```yaml
brCcs:
  image:
    tag: "1.4.0-beta.20"  # or later
  configmap:
    MASTER_KEY_PROVIDER: "aws-kms"
    KMS_AWS_KEY_NAMESPACE: "brccs"  # lowercase alphanumeric, no hyphens, max 32 chars
    KMS_AWS_KEY_ROLE_ARN: "arn:aws:iam::123456789012:role/br-ccs-kms-access"
    AWS_REGION: "us-east-1"
  secrets:
    # CCS_CRYPTO_MASTER_KEY must NOT be set
```

> **Warning:** Setting `MASTER_KEY_PROVIDER: "aws-kms"` with `CCS_CRYPTO_MASTER_KEY` present will cause chart validation failure. The KMS mode refuses the master key secret.

### 3. Configuration precedence

The `MASTER_KEY_PROVIDER` value is resolved from:

1. **`brCcs.extraEnvVars.MASTER_KEY_PROVIDER`** — direct environment variable override (highest priority; chart skips ConfigMap entry)
2. **`brCcs.configmap.MASTER_KEY_PROVIDER`** — component-level configuration
3. **Chart default** — `""` (empty string, equivalent to `envvar` mode)

**Valid values:**

- `""` (empty string or omitted) — envvar mode (default)
- `"envvar"` — explicit envvar mode
- `"aws-kms"` — AWS KMS mode

> **Important:** Any other value will cause chart validation failure with error: `MASTER_KEY_PROVIDER must be envvar, aws-kms or blank`.

### 4. Validation rules

The chart enforces the following validation rules at render time:

#### Rule 1: Valid provider value

```bash
# Validation failure example:
# Error: br-ccs: MASTER_KEY_PROVIDER must be envvar, aws-kms or blank (got "vault").
```

**Allowed values:** `""`, `"envvar"`, `"aws-kms"`

#### Rule 2: aws-kms requires image 1.4.0-beta.20+

```bash
# Validation failure example:
# Error: br-ccs: MASTER_KEY_PROVIDER=aws-kms needs br-ccs 1.4.0-beta.20 or later; 
# the image tag is 1.3.1 (set brCcs.image.tag). 1.4.0 cannot read data 1.3.1 wrote: 
# follow the br-ccs runbook before the cutover.
```

**Required configuration:**

```yaml
brCcs:
  image:
    tag: "1.4.0-beta.20"  # or "1.4.0", "1.4.1", etc.
  configmap:
    MASTER_KEY_PROVIDER: "aws-kms"
```

#### Rule 3: aws-kms requires KMS configuration

```bash
# Validation failure example:
# Error: br-ccs: KMS_AWS_KEY_NAMESPACE is required with MASTER_KEY_PROVIDER=aws-kms 
# (set brCcs.configmap.KMS_AWS_KEY_NAMESPACE).
```

**All three keys must be set:**

```yaml
brCcs:
  configmap:
    MASTER_KEY_PROVIDER: "aws-kms"
    KMS_AWS_KEY_NAMESPACE: "brccs"
    KMS_AWS_KEY_ROLE_ARN: "arn:aws:iam::123456789012:role/br-ccs-kms-access"
    AWS_REGION: "us-east-1"
```

#### Rule 4: KMS_AWS_KEY_NAMESPACE format

```bash
# Validation failure example:
# Error: br-ccs: KMS_AWS_KEY_NAMESPACE must match ^[a-z0-9]{1,32}$ 
# (lowercase letters and digits, no hyphen).
```

**Valid examples:**

- `"brccs"`
- `"prod01"`
- `"tenant123"`

**Invalid examples:**

- `"br-ccs"` (contains hyphen)
- `"BrCcs"` (contains uppercase)
- `"br_ccs"` (contains underscore)
- `"a"` (valid but too short for practical use)
- `"abcdefghijklmnopqrstuvwxyz1234567"` (33 chars, exceeds max 32)

#### Rule 5: aws-kms refuses master key

```bash
# Validation failure example:
# Error: br-ccs: brCcs.secrets.CCS_CRYPTO_MASTER_KEY must not be set with 
# MASTER_KEY_PROVIDER=aws-kms (the KMS keys replace it).
```

**Correct configuration:**

```yaml
brCcs:
  configmap:
    MASTER_KEY_PROVIDER: "aws-kms"
  secrets:
    # CCS_CRYPTO_MASTER_KEY: ""  # Remove or comment out
```

#### Rule 6: envvar mode refuses KMS keys

```bash
# Validation failure example:
# Error: br-ccs: KMS_AWS_KEY_NAMESPACE needs MASTER_KEY_PROVIDER=aws-kms 
# (the image refuses it otherwise).
```

**Correct configuration:**

```yaml
brCcs:
  configmap:
    MASTER_KEY_PROVIDER: "envvar"  # or omit
    # KMS_AWS_KEY_NAMESPACE: "brccs"  # Remove
    # KMS_AWS_KEY_ROLE_ARN: "..."    # Remove
  secrets:
    CCS_CRYPTO_MASTER_KEY: "0123456789abcdef..."
```

#### Rule 7: envvar mode requires master key

```bash
# Validation failure example:
# Error: br-ccs: brCcs.secrets.CCS_CRYPTO_MASTER_KEY is required: 
# AES-256 key, 64 hex chars (openssl rand -hex 32).
```

**Correct configuration:**

```yaml
brCcs:
  configmap:
    MASTER_KEY_PROVIDER: "envvar"  # or omit
  secrets:
    CCS_CRYPTO_MASTER_KEY: "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
```

## Configuration reference

### New environment variables

| Variable | Mode | Default | Description |
|----------|------|---------|-------------|
| `MASTER_KEY_PROVIDER` | All | `""` (envvar) | Key management mode: `""` or `"envvar"` for shared master key, `"aws-kms"` for per-tenant KMS keys |
| `KMS_AWS_KEY_NAMESPACE` | aws-kms only | N/A (required) | KMS key namespace prefix, lowercase alphanumeric only, max 32 chars (e.g. `"brccs"`, `"prod01"`) |
| `KMS_AWS_KEY_ROLE_ARN` | aws-kms only | N/A (required) | IAM role ARN for KMS access (e.g. `"arn:aws:iam::123456789012:role/br-ccs-kms-access"`) |

### Modified environment variables

| Variable | v1.1.2 Requirement | v1.2.0 Requirement | Notes |
|----------|-------------------|-------------------|-------|
| `CCS_CRYPTO_MASTER_KEY` | Always required | Required unless `MASTER_KEY_PROVIDER=aws-kms` | Chart validation enforces: required in envvar mode, refused in aws-kms mode |
| `AWS_REGION` | Required for multi-tenant only | Required for multi-tenant and aws-kms mode | Now documented in ConfigMap template comments as required by aws-kms |

**ConfigMap template comment change:**

**Before (v1.1.2):**

```yaml
{{- /* Region of the Secrets Manager holding each client's machine credentials
   (multi-tenant only; the render requires it there). */}}
```

**After (v1.2.0):**

```yaml
{{- /* Region of the Secrets Manager holding each client's machine credentials
   (required by multi-tenant and by aws-kms). */}}
```

**values.yaml comment change:**

**Before (v1.1.2):**

```yaml
# Crypto key (REQUIRED)
# CCS_CRYPTO_MASTER_KEY — AES-256-GCM master key, 64 hex chars (openssl rand -hex 32).
CCS_CRYPTO_MASTER_KEY: ""
```

**After (v1.2.0):**

```yaml
# Crypto key (REQUIRED unless MASTER_KEY_PROVIDER=aws-kms, which refuses it)
# CCS_CRYPTO_MASTER_KEY — AES-256-GCM master key, 64 hex chars (openssl rand -hex 32).
CCS_CRYPTO_MASTER_KEY: ""
```

**values.yaml configmap documentation change:**

**Before (v1.1.2):**

```yaml
# SWAGGER_{HOST,SCHEMES}, AWS_REGION, ENVIRONMENT_NAME.
```

**After (v1.2.0):**

```yaml
# SWAGGER_{HOST,SCHEMES}, AWS_REGION, ENVIRONMENT_NAME,
# MASTER_KEY_PROVIDER/KMS_AWS_KEY_{NAMESPACE,ROLE_ARN} (aws-kms: no master key,
# needs AWS_REGION and image 1.4.0-beta.20+).
```

## Migration scenarios

### Scenario 1: Continue using envvar mode (default)

**Current configuration (v1.1.2):**

```yaml
brCcs:
  secrets:
    CCS_CRYPTO_MASTER_KEY: "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
```

**Action required:** None. The chart defaults to envvar mode when `MASTER_KEY_PROVIDER` is omitted.

**Optional explicit configuration (v1.2.0):**

```yaml
brCcs:
  configmap:
    MASTER_KEY_PROVIDER: "envvar"  # explicit, but not required
  secrets:
    CCS_CRYPTO_MASTER_KEY: "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
```

**Result after upgrade:** No functional changes. Application continues using the shared master key. No new environment variables rendered.

---

### Scenario 2: Migrate to AWS KMS mode

> **Warning:** Migrating from envvar to aws-kms mode requires a data migration procedure. The application image 1.4.0+ cannot decrypt data encrypted by image 1.3.1 with the envvar master key. Follow the br-ccs application runbook for the cutover procedure before upgrading.

**Prerequisites:**

1. **AWS IAM role:** Create an IAM role with KMS permissions for the br-ccs service account. Example policy:

   ```json
   {
     "Version": "2012-10-17",
     "Statement": [
       {
         "Effect": "Allow",
         "Action": [
           "kms:CreateKey",
           "kms:DescribeKey",
           "kms:Encrypt",
           "kms:Decrypt",
           "kms:GenerateDataKey",
           "kms:TagResource"
         ],
         "Resource": "*",
         "Condition": {
           "StringEquals": {
             "aws:RequestedRegion": "us-east-1"
           }
         }
       }
     ]
   }
   ```

2. **Service account annotation:** Configure the br-ccs service account with the IAM role ARN:

   ```yaml
   brCcs:
     serviceAccount:
       annotations:
         eks.amazonaws.com/role-arn: "arn:aws:iam::123456789012:role/br-ccs-kms-access"
   ```

3. **Data migration:** Follow the br-ccs application runbook to export data encrypted with the envvar master key and re-import it for aws-kms mode. This typically involves:
   - Exporting tenant and declarant credentials from the database
   - Decrypting with the old master key (image 1.3.1)
   - Re-encrypting with KMS keys (image 1.4.0+)
   - Updating database records with new encrypted values

**Migration steps:**

**Step 1:** Prepare the new configuration file with aws-kms mode:

```yaml
brCcs:
  image:
    tag: "1.4.0-beta.20"  # or "1.4.0", "1.4.1", etc.
  configmap:
    MASTER_KEY_PROVIDER: "aws-kms"
    KMS_AWS_KEY_NAMESPACE: "brccs"
    KMS_AWS_KEY_ROLE_ARN: "arn:aws:iam::123456789012:role/br-ccs-kms-access"
    AWS_REGION: "us-east-1"
  secrets:
    # Remove CCS_CRYPTO_MASTER_KEY
    LICENSE_KEY: "..."  # Keep other secrets
  serviceAccount:
    annotations:
      eks.amazonaws.com/role-arn: "arn:aws:iam::123456789012:role/br-ccs-kms-access"
```

**Step 2:** Validate the configuration before upgrade:

```bash
helm template br-ccs oci://registry-1.docker.io/lerianstudio/br-ccs-helm \
  --version 1.2.0 -n br-ccs \
  -f values-kms.yaml \
  --validate
```

**Step 3:** Perform data migration following the br-ccs application runbook. This step is application-specific and must be completed before the Helm upgrade.

**Step 4:** Upgrade the chart with the new configuration:

```bash
helm upgrade br-ccs oci://registry-1.docker.io/lerianstudio/br-ccs-helm \
  --version 1.2.0 -n br-ccs \
  -f values-kms.yaml
```

**Step 5:** Verify the application starts successfully with KMS mode:

```bash
kubectl -n br-ccs logs deployment/br-ccs | grep -i "master key provider"
kubectl -n br-ccs get pods -l app.kubernetes.io/name=br-ccs
```

**Step 6:** Validate encryption operations:

```bash
# Test tenant credential encryption/decryption through application API
# (application-specific validation procedure)
```

**Step 7:** After confirming successful migration, remove the old master key secret from your secrets management system (Vault, AWS Secrets Manager, etc.). The Kubernetes secret will be automatically removed by Helm since it's no longer in the values.

**Result after upgrade:** Application uses AWS KMS for per-tenant, per-declarant key management. No `CCS_CRYPTO_MASTER_KEY` secret exists. ConfigMap includes `MASTER_KEY_PROVIDER`, `KMS_AWS_KEY_NAMESPACE`, `KMS_AWS_KEY_ROLE_ARN`, and `AWS_REGION`.

## Preview changes before upgrading

```bash
helm diff upgrade br-ccs oci://registry-1.docker.io/lerianstudio/br-ccs-helm --version 1.2.0 -n br-ccs
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade br-ccs oci://registry-1.docker.io/lerianstudio/br-ccs-helm --version 1.2.0 -n br-ccs
```
<!-- {% endraw %} -->
