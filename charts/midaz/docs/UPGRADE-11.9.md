# Helm Upgrade from v11.8.0 to v11.9.0

## Topics

- **[Features](#features)**
  - [1. Partition convert commands for database schema conversion](#1-partition-convert-commands-for-database-schema-conversion)
  - [2. Partition convert-intention command for transaction intention migration](#2-partition-convert-intention-command-for-transaction-intention-migration)
  - [3. Partition archive command for historical data archival](#3-partition-archive-command-for-historical-data-archival)
  - [4. Partition archive-floor commands for converted database archival](#4-partition-archive-floor-commands-for-converted-database-archival)
- **[Configuration Reference](#configuration-reference)**
  - [Partition convert configuration](#partition-convert-configuration)
  - [Partition convert-intention configuration](#partition-convert-intention-configuration)
  - [Partition archive configuration](#partition-archive-configuration)
  - [Partition archive-floor configuration](#partition-archive-floor-configuration)
- **[Migration Steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Features

**Who is affected.** On default values this upgrade adds no resource. All four new partition workloads (convert, convert-intention, archive, and archive-floor) are disabled by default. The ledger pods and existing partition workloads do not change. When enabled, each workload renders as suspended CronJobs (convert, convert-intention, archive-floor) or an active CronJob (archive), which operators start manually or let run on schedule.

### 1. Partition convert commands for database schema conversion

Chart v11.9.0 introduces **partition convert** commands that orchestrate the conversion of a ledger database from the legacy schema to a partitioned layout. This is a multi-step manual process that operators run on-demand.

| Setting | v11.8.0 | v11.9.0 |
|---------|---------|---------|
| `ledger.partition.convert.enabled` | (not present) | `false` |
| `ledger.partition.convert.tenant` | (not present) | `""` |
| `ledger.partition.convert.cut` | (not present) | `""` |
| `ledger.partition.convert.freeBytes` | (not present) | `nil` |
| `ledger.partition.convert.allowUnidentifiedSessions` | (not present) | `false` |
| `ledger.partition.convert.allowEnsureNotSeen` | (not present) | `false` |
| `ledger.partition.convert.allowOldPending` | (not present) | `false` |
| `ledger.partition.convert.swapLockWait` | (not present) | `""` |
| `ledger.partition.convert.swapExecution` | (not present) | `""` |
| `ledger.partition.convert.activeDeadlineSeconds` | (not present) | `nil` |
| `ledger.partition.convert.ttlSecondsAfterFinished` | (not present) | `2592000` |

#### What changed

The ledger now ships with a `/partition convert` command that converts a database from the legacy schema to a partitioned layout. The conversion is a five-step manual process: check, prepare, swap, status, and abort. Chart v11.9.0 renders five suspended CronJobs when `ledger.partition.convert.enabled: true`, one per step. Operators start each step with:

```bash
kubectl create job --from=cronjob/midaz-ledger-partition-convert-<step> -n midaz <job-name>
```

**Auto-enablement logic:**

The convert CronJobs are **never auto-enabled**. Set `enabled: true` explicitly to render them. The chart validates that the ledger image tag supports the convert command (tags >= `4.7.0-beta.77`, excluding `4.7.0-rc.1` which was cut before the verb shipped). On an unsupported tag, the chart fails the render with an error.

**Conversion steps:**

| Step | CronJob Name | Description |
|------|--------------|-------------|
| `check` | `midaz-ledger-partition-convert-check` | Validates the database is ready for conversion; checks schema version, free disk, and session state |
| `prepare` | `midaz-ledger-partition-convert-prepare` | Builds the partitioned tables and indexes; this is the longest step and can take hours on large databases |
| `swap` | `midaz-ledger-partition-convert-swap` | Atomically swaps the legacy tables with the partitioned tables; requires a brief application downtime |
| `status` | `midaz-ledger-partition-convert-status` | Reports the current conversion state and validates the swap completed successfully |
| `abort` | `midaz-ledger-partition-convert-abort` | Rolls back an incomplete conversion; only valid before the swap step |

#### Default configuration

```yaml
ledger:
  partition:
    convert:
      enabled: false
      tenant: ""
      cut: ""
      freeBytes:
      allowUnidentifiedSessions: false
      allowEnsureNotSeen: false
      allowOldPending: false
      swapLockWait: ""
      swapExecution: ""
      activeDeadlineSeconds:
      ttlSecondsAfterFinished: 2592000
```

| Flag | Default | Description |
|------|---------|-------------|
| `enabled` | `false` | Render the five suspended convert CronJobs; turn on only while a conversion is open |
| `tenant` | `""` | Tenant whose database to convert (every step); required in multi-tenant mode, refused in single-tenant mode |
| `cut` | `""` | Cut of the range, a UTC midnight in RFC 3339 (quote it), for prepare only; empty takes the runner's default |
| `freeBytes` | `nil` | Free disk of the database volume, in bytes, for prepare's `--free-bytes`; empty leaves the flag out |
| `allowUnidentifiedSessions` | `false` | Pass `--allow-unidentified-sessions` to prepare and swap |
| `allowEnsureNotSeen` | `false` | Pass `--allow-ensure-not-seen` to prepare |
| `allowOldPending` | `false` | Pass `--allow-old-pending` to swap |
| `swapLockWait` | `""` | Lock wait of one swap attempt, a Go duration (e.g. "2s"), for swap only; empty takes the runner's default |
| `swapExecution` | `""` | Execution limit of one swap attempt, a Go duration (e.g. "15s"), for swap only; empty takes the runner's default |
| `activeDeadlineSeconds` | `nil` | Hard timeout for one step, in seconds; empty sets none (a deadline that cuts a key build loses it) |
| `ttlSecondsAfterFinished` | `2592000` | How long a finished convert Job and its log are kept (30 days) |

#### Why this matters

The partitioned schema improves query performance and enables efficient archival of historical data. The conversion is a one-time operation per database (or per tenant in multi-tenant mode). Once converted, the database cannot be rolled back to the legacy schema without a restore from backup.

> **Warning:** The conversion is a destructive operation. The swap step atomically replaces the legacy tables with the partitioned tables. Always test the conversion on a staging environment first and take a full database backup before starting the prepare step.

#### Enabling the convert CronJobs

Enable the convert CronJobs only while a conversion is open. Set `enabled: true` and configure the tenant (multi-tenant mode only):

```yaml
ledger:
  partition:
    convert:
      enabled: true
      tenant: "my-tenant"  # Required in multi-tenant mode
      cut: "2024-01-01T00:00:00Z"  # Optional: cut of the range for prepare
      freeBytes: 107374182400  # Optional: 100 GB free disk for prepare
```

After the conversion completes (or aborts), set `enabled: false` to remove the CronJobs:

```yaml
ledger:
  partition:
    convert:
      enabled: false
```

#### Conversion workflow

1. **Check:** Run the check step to validate the database is ready. It reports the schema version, free disk, and any blocking conditions (unidentified sessions, old pending transactions).

   ```bash
   kubectl create job --from=cronjob/midaz-ledger-partition-convert-check -n midaz convert-check-1
   ```

2. **Prepare:** Run the prepare step to build the partitioned tables and indexes. This step can take hours on large databases. Monitor the Job logs for progress.

   ```bash
   kubectl create job --from=cronjob/midaz-ledger-partition-convert-prepare -n midaz convert-prepare-1
   ```

3. **Status:** Run the status step to verify the prepare completed successfully and the database is ready for the swap.

   ```bash
   kubectl create job --from=cronjob/midaz-ledger-partition-convert-status -n midaz convert-status-1
   ```

4. **Swap:** Run the swap step to atomically replace the legacy tables with the partitioned tables. This step requires a brief application downtime (stop the ledger pods before running swap).

   ```bash
   kubectl create job --from=cronjob/midaz-ledger-partition-convert-swap -n midaz convert-swap-1
   ```

5. **Status:** Run the status step again to confirm the swap completed successfully.

   ```bash
   kubectl create job --from=cronjob/midaz-ledger-partition-convert-status -n midaz convert-status-2
   ```

> **Important:** The prepare step builds indexes concurrently and can consume significant CPU and I/O. Size `activeDeadlineSeconds` above the expected build time. A deadline that cuts a key build loses it and the prepare must be restarted.

#### Aborting a conversion

If the conversion must be aborted before the swap step, run the abort step:

```bash
kubectl create job --from=cronjob/midaz-ledger-partition-convert-abort -n midaz convert-abort-1
```

The abort step drops the partitioned tables and indexes, leaving the legacy tables intact. After abort, set `enabled: false` to remove the CronJobs.

> **Note:** The abort step is only valid before the swap. After the swap, the legacy tables are gone and the conversion cannot be rolled back without a database restore.

#### Environment variable for plain build limit

The plain build limit, `PARTITION_CONVERT_PLAIN_BUILD_MAX_BYTES`, is deliberately not a key in `ledger.partition.convert`. Set it in `ledger.extraEnvVars`, which lands in the ledger ConfigMap every partition Job reads, so check, status, and prepare read one limit:

```yaml
ledger:
  extraEnvVars:
    - name: PARTITION_CONVERT_PLAIN_BUILD_MAX_BYTES
      value: "10737418240"  # 10 GB
```

### 2. Partition convert-intention command for transaction intention migration

Chart v11.9.0 introduces **partition convert-intention** commands that migrate a populated `transaction_intention` table to the partitioned layout. This is a separate conversion from the main schema conversion and is only needed if the `transaction_intention` table holds data.

| Setting | v11.8.0 | v11.9.0 |
|---------|---------|---------|
| `ledger.partition.convertIntention.enabled` | (not present) | `false` |
| `ledger.partition.convertIntention.tenant` | (not present) | `""` |
| `ledger.partition.convertIntention.freeBytes` | (not present) | `nil` |
| `ledger.partition.convertIntention.activeDeadlineSeconds` | (not present) | `nil` |
| `ledger.partition.convertIntention.ttlSecondsAfterFinished` | (not present) | `2592000` |

#### What changed

The ledger now ships with a `/partition convert-intention` command that converts the `transaction_intention` table from the legacy layout to the partitioned layout. The conversion is a four-step manual process: check, run, status, and abort. Chart v11.9.0 renders four suspended CronJobs when `ledger.partition.convertIntention.enabled: true`, one per step. Operators start each step with:

```bash
kubectl create job --from=cronjob/midaz-ledger-partition-convert-intention-<step> -n midaz <job-name>
```

**Auto-enablement logic:**

The convert-intention CronJobs are **never auto-enabled**. Set `enabled: true` explicitly to render them. The chart validates that the ledger image tag supports the convert-intention command (tags >= `4.7.0-beta.97`, excluding `4.7.0-rc.1` to `4.7.0-rc.3` which were cut before the verb shipped). On an unsupported tag, the chart fails the render with an error.

**Conversion steps:**

| Step | CronJob Name | Description |
|------|--------------|-------------|
| `check` | `midaz-ledger-partition-convert-intention-check` | Validates the `transaction_intention` table is ready for conversion; checks schema version and free disk |
| `run` | `midaz-ledger-partition-convert-intention-run` | Migrates the rows from the legacy table to the partitioned table |
| `status` | `midaz-ledger-partition-convert-intention-status` | Reports the current conversion state and validates the migration completed successfully |
| `abort` | `midaz-ledger-partition-convert-intention-abort` | Rolls back an incomplete conversion |

#### Default configuration

```yaml
ledger:
  partition:
    convertIntention:
      enabled: false
      tenant: ""
      freeBytes:
      activeDeadlineSeconds:
      ttlSecondsAfterFinished: 2592000
```

| Flag | Default | Description |
|------|---------|-------------|
| `enabled` | `false` | Render the four suspended convert-intention CronJobs; turn on only while a conversion is open |
| `tenant` | `""` | Tenant whose database to convert (every step); required in multi-tenant mode, refused in single-tenant mode |
| `freeBytes` | `nil` | Free disk of the database volume, in bytes, for the `--free-bytes` of check and run; empty leaves the flag out |
| `activeDeadlineSeconds` | `nil` | Hard timeout for one step, in seconds; empty sets none (a deadline that cuts the key build loses it) |
| `ttlSecondsAfterFinished` | `2592000` | How long a finished convert-intention Job and its log are kept (30 days) |

#### Why this matters

The `transaction_intention` table conversion is only needed if the table holds data. Most deployments have an empty `transaction_intention` table and do not need this conversion. The convert-intention command is separate from the main schema conversion and can be run before or after it.

> **Note:** If the `transaction_intention` table is empty, the check step exits 0 with a no-op message. The run step is not needed.

#### Enabling the convert-intention CronJobs

Enable the convert-intention CronJobs only while a conversion is open. Set `enabled: true` and configure the tenant (multi-tenant mode only):

```yaml
ledger:
  partition:
    convertIntention:
      enabled: true
      tenant: "my-tenant"  # Required in multi-tenant mode
      freeBytes: 107374182400  # Optional: 100 GB free disk for check and run
```

After the conversion completes (or aborts), set `enabled: false` to remove the CronJobs:

```yaml
ledger:
  partition:
    convertIntention:
      enabled: false
```

#### Conversion workflow

1. **Check:** Run the check step to validate the `transaction_intention` table is ready. It reports the schema version, free disk, and row count.

   ```bash
   kubectl create job --from=cronjob/midaz-ledger-partition-convert-intention-check -n midaz convert-intention-check-1
   ```

2. **Run:** Run the run step to migrate the rows from the legacy table to the partitioned table.

   ```bash
   kubectl create job --from=cronjob/midaz-ledger-partition-convert-intention-run -n midaz convert-intention-run-1
   ```

3. **Status:** Run the status step to verify the migration completed successfully.

   ```bash
   kubectl create job --from=cronjob/midaz-ledger-partition-convert-intention-status -n midaz convert-intention-status-1
   ```

#### Aborting a conversion

If the conversion must be aborted, run the abort step:

```bash
kubectl create job --from=cronjob/midaz-ledger-partition-convert-intention-abort -n midaz convert-intention-abort-1
```

The abort step drops the partitioned table, leaving the legacy table intact. After abort, set `enabled: false` to remove the CronJobs.

### 3. Partition archive command for historical data archival

Chart v11.9.0 introduces a **partition archive** command that exports historical data from the ledger database to an S3-compatible object store. This is a scheduled operation that runs hourly by default.

| Setting | v11.8.0 | v11.9.0 |
|---------|---------|---------|
| `ledger.partition.archive.enabled` | (not present) | `false` |
| `ledger.partition.archive.schedule` | (not present) | `"17 * * * *"` |
| `ledger.partition.archive.before` | (not present) | `""` |
| `ledger.partition.archive.tenant` | (not present) | `""` |
| `ledger.partition.archive.activeDeadlineSeconds` | (not present) | `21600` |
| `ledger.partition.archive.goMemLimit` | (not present) | `"1260MiB"` |
| `ledger.partition.archive.resources` | (not present) | `{ requests: { memory: 1260Mi } }` |
| `ledger.partition.archive.tmp.size` | (not present) | `""` |
| `ledger.partition.archive.tmp.storageClassName` | (not present) | `""` |
| `ledger.partition.archive.storeCredentials.existingSecret` | (not present) | `""` |
| `ledger.partition.archive.storeCredentials.accessKeyIdKey` | (not present) | `"AWS_ACCESS_KEY_ID"` |
| `ledger.partition.archive.storeCredentials.secretAccessKeyKey` | (not present) | `"AWS_SECRET_ACCESS_KEY"` |

#### What changed

The ledger now ships with a `/partition archive` command that exports historical data to an S3-compatible object store. Chart v11.9.0 renders an hourly CronJob when `ledger.partition.archive.enabled: true`. The archive command requires:

1. **Bucket configuration:** Set via `ledger.extraEnvVars` (the `ARCHIVE_STORE_*` keys land in the ledger ConfigMap, which the archive Job reads)
2. **Credentials:** Either IRSA (the ledger service account), static keys (via `storeCredentials.existingSecret`), or the AWS default credential chain
3. **Temporary storage:** A generic ephemeral volume for the runner's `TMPDIR` (size it to 1.5x the peak temp files of the largest unit)

**Auto-enablement logic:**

The archive CronJob is **never auto-enabled**. Set `enabled: true` explicitly to render it. The chart validates that the ledger image tag supports the archive command (tags >= `4.5.0-beta.51`, the first tag writing format 3 archives). On an unsupported tag, the chart fails the render with an error.

#### Default configuration

```yaml
ledger:
  partition:
    archive:
      enabled: false
      schedule: "17 * * * *"
      before: ""
      tenant: ""
      activeDeadlineSeconds: 21600
      goMemLimit: "1260MiB"
      resources:
        requests:
          memory: 1260Mi
      tmp:
        size: ""
        storageClassName: ""
      storeCredentials:
        existingSecret: ""
        accessKeyIdKey: AWS_ACCESS_KEY_ID
        secretAccessKeyKey: AWS_SECRET_ACCESS_KEY
```

| Flag | Default | Description |
|------|---------|-------------|
| `enabled` | `false` | Render the archive CronJob |
| `schedule` | `"17 * * * *"` | Cron schedule of the archive run (hourly at 17 minutes past the hour) |
| `before` | `""` | Keep every unit ending after this instant, RFC 3339 (`--before`); empty leaves the flag out |
| `tenant` | `""` | Tenant to archive (`--tenant`), multi-tenant only; empty archives every tenant |
| `activeDeadlineSeconds` | `21600` | Hard timeout for one run, in seconds (6 hours); size it above the export of the largest unit |
| `goMemLimit` | `"1260MiB"` | GOMEMLIMIT of the runner |
| `resources` | `{ requests: { memory: 1260Mi } }` | Resources of the archive runner; replaces `ledger.partition.resources` for this Job |
| `tmp.size` | `""` | Size of the TMPDIR volume (a generic ephemeral volume); required when enabled |
| `tmp.storageClassName` | `""` | Storage class of the TMPDIR volume; empty takes the cluster default |
| `storeCredentials.existingSecret` | `""` | Existing Secret with static bucket keys, mounted in this Job only; empty uses the ledger service account (IRSA) or the rest of the AWS default chain |
| `storeCredentials.accessKeyIdKey` | `"AWS_ACCESS_KEY_ID"` | Key of the access key id, mounted as AWS_ACCESS_KEY_ID |
| `storeCredentials.secretAccessKeyKey` | `"AWS_SECRET_ACCESS_KEY"` | Key of the secret access key, mounted as AWS_SECRET_ACCESS_KEY |

#### Why this matters

The archive command exports historical data to an object store, freeing up database space and enabling long-term retention at lower cost. The archive is incremental: each run exports only the units (time ranges) that have not been exported yet. The archive format is append-only and immutable: once a unit is exported, it is never re-exported or modified.

> **Important:** The archive command requires a converted database (the partitioned schema). Run the partition convert workflow first.

#### Enabling the archive CronJob

Enable the archive CronJob and configure the bucket, credentials, and temporary storage:

```yaml
ledger:
  extraEnvVars:
    - name: ARCHIVE_STORE_BUCKET
      value: "my-archive-bucket"
    - name: ARCHIVE_STORE_REGION
      value: "us-east-1"
    - name: ARCHIVE_STORE_ENDPOINT
      value: ""  # Empty for AWS S3; set for S3-compatible stores
  partition:
    archive:
      enabled: true
      schedule: "17 * * * *"
      tmp:
        size: "50Gi"  # Size to 1.5x the peak temp files of the largest unit
        storageClassName: "gp3"
      storeCredentials:
        existingSecret: "my-s3-credentials"  # Optional: use IRSA if empty
```

#### Bucket configuration

The bucket configuration arrives through the ledger ConfigMap. Set the `ARCHIVE_STORE_*` keys in `ledger.extraEnvVars`:

```yaml
ledger:
  extraEnvVars:
    - name: ARCHIVE_STORE_BUCKET
      value: "my-archive-bucket"
    - name: ARCHIVE_STORE_REGION
      value: "us-east-1"
    - name: ARCHIVE_STORE_ENDPOINT
      value: ""  # Empty for AWS S3; set for S3-compatible stores (e.g. "https://minio.example.com")
    - name: ARCHIVE_STORE_PATH_STYLE
      value: "false"  # Set "true" for S3-compatible stores that require path-style addressing
```

#### Credentials configuration

The archive Job reads credentials in this order:

1. **IRSA:** If the ledger service account has an IRSA annotation (`eks.amazonaws.com/role-arn`), the Job uses the service account token to assume the role
2. **Static keys:** If `storeCredentials.existingSecret` is set, the Job mounts the secret and reads `AWS_ACCESS_KEY_ID` and `AWS_SECRET_ACCESS_KEY`
3. **AWS default chain:** If neither IRSA nor static keys are configured, the Job falls back to the AWS SDK's default credential chain (instance profile, environment variables, etc.)

##### Option 1: Use IRSA (recommended)

Annotate the ledger service account with the IAM role ARN:

```yaml
ledger:
  serviceAccount:
    create: true
    annotations:
      eks.amazonaws.com/role-arn: "arn:aws:iam::123456789012:role/midaz-ledger-archive"
```

The IAM role must have `s3:PutObject`, `s3:GetObject`, and `s3:ListBucket` permissions on the archive bucket.

##### Option 2: Use static keys

Create a Kubernetes secret with the S3 access keys:

```bash
kubectl create secret generic my-s3-credentials \
  --from-literal=AWS_ACCESS_KEY_ID=AKIAIOSFODNN7EXAMPLE \
  --from-literal=AWS_SECRET_ACCESS_KEY=wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY \
  -n midaz
```

Reference the secret in your values:

```yaml
ledger:
  partition:
    archive:
      storeCredentials:
        existingSecret: my-s3-credentials
```

#### Temporary storage configuration

The archive runner spills intermediate files to a temporary directory. Size the `TMPDIR` volume to 1.5x the peak temp files of the largest unit. The chart renders a generic ephemeral volume with the specified size and storage class:

```yaml
ledger:
  partition:
    archive:
      tmp:
        size: "50Gi"  # Required when enabled
        storageClassName: "gp3"  # Optional: empty takes the cluster default
```

The volume is mounted at `/scratch` and the runner sets `TMPDIR=/scratch`. The chart sets `fsGroup` from the container's group (or user) to make the volume writable, unless `ledger.podSecurityContext` already sets `fsGroup`.

> **Note:** The generic ephemeral volume is created and deleted with each Job. It is not reused across runs.

#### Archive schedule

The default schedule runs hourly at 17 minutes past the hour. Adjust the schedule to run outside your database's maintenance window:

```yaml
ledger:
  partition:
    archive:
      schedule: "0 2 * * *"  # Daily at 02:00 UTC
```

#### Archive before flag

The `before` flag keeps every unit ending after the specified instant. Units ending before the instant are eligible for archival. Set it to prevent archival of recent data:

```yaml
ledger:
  partition:
    archive:
      before: "2024-01-01T00:00:00Z"  # Archive units ending before 2024-01-01
```

> **Note:** The `before` flag is optional. Empty archives every eligible unit.

#### Archive tenant flag

In multi-tenant mode, the `tenant` flag archives a specific tenant. Empty archives every tenant:

```yaml
ledger:
  partition:
    archive:
      tenant: "my-tenant"  # Archive only this tenant
```

#### MongoDB passwords for archive

The archive pass opens two MongoDB databases: transaction and Fees. The chart injects the MongoDB passwords into the archive Job's environment via the same logic as the ledger Deployment:

- If `mongodb.enabled: true` (the managed MongoDB subchart), the chart reads the root password from the `mongodb` secret
- If `mongodb.external: true`, the chart reads `MONGO_TRANSACTION_PASSWORD` and `MONGO_FEES_PASSWORD` from the ledger secret (set via `ledger.secrets` or `ledger.useExistingSecret`)

No additional configuration is needed.

#### Archive floor slices

When `ledger.partition.archiveFloor.enabled: true` (see [Partition archive-floor commands](#4-partition-archive-floor-commands-for-converted-database-archival)), the chart sets `ARCHIVE_FLOOR_SLICES_ENABLED=true` in the archive CronJob. The archive runner then reads the floor plan and archives slices instead of whole units. The `archiveFloor.slicesPerPass` and `archiveFloor.reverifyDownload` flags also land in the archive CronJob's environment.

### 4. Partition archive-floor commands for converted database archival

Chart v11.9.0 introduces **partition archive-floor** commands that record and show the floor plan of a converted database. The floor plan is a registry of the database's partitioned tables and their slice boundaries, which the archive command uses to export slices instead of whole units.

| Setting | v11.8.0 | v11.9.0 |
|---------|---------|---------|
| `ledger.partition.archiveFloor.enabled` | (not present) | `false` |
| `ledger.partition.archiveFloor.tenant` | (not present) | `""` |
| `ledger.partition.archiveFloor.freeBytes` | (not present) | `nil` |
| `ledger.partition.archiveFloor.maxRows` | (not present) | `nil` |
| `ledger.partition.archiveFloor.slicesPerPass` | (not present) | `nil` |
| `ledger.partition.archiveFloor.reverifyDownload` | (not present) | `false` |
| `ledger.partition.archiveFloor.activeDeadlineSeconds` | (not present) | `nil` |
| `ledger.partition.archiveFloor.ttlSecondsAfterFinished` | (not present) | `2592000` |

#### What changed

The ledger now ships with a `/partition archive-floor` command that records and shows the floor plan of a converted database. The floor plan is a two-step manual process: plan and status. Chart v11.9.0 renders two suspended CronJobs when `ledger.partition.archiveFloor.enabled: true`, one per step. Operators start each step with:

```bash
kubectl create job --from=cronjob/midaz-ledger-partition-archive-floor-<step> -n midaz <job-name>
```

**Auto-enablement logic:**

The archive-floor CronJobs are **never auto-enabled**. Set `enabled: true` explicitly to render them. The chart validates that the ledger image tag supports the archive-floor command (tags >= `4.7.0-beta.140`, excluding `4.7.0-rc.1` to `4.7.0-rc.3` which were cut before the verb shipped). On an unsupported tag, the chart fails the render with an error.

**Floor plan steps:**

| Step | CronJob Name | Description |
|------|--------------|-------------|
| `plan` | `midaz-ledger-partition-archive-floor-plan` | Records the floor plan of the database; builds the slice registry |
| `status` | `midaz-ledger-partition-archive-floor-status` | Shows the current floor plan and validates the plan is complete |

#### Default configuration

```yaml
ledger:
  partition:
    archiveFloor:
      enabled: false
      tenant: ""
      freeBytes:
      maxRows:
      slicesPerPass:
      reverifyDownload: false
      activeDeadlineSeconds:
      ttlSecondsAfterFinished: 2592000
```

| Flag | Default | Description |
|------|---------|-------------|
| `enabled` | `false` | Render the two suspended archive-floor CronJobs; turn on only while a floor plan is being recorded |
| `tenant` | `""` | Tenant whose database each step runs on (both steps); required in multi-tenant mode, refused in single-tenant mode |
| `freeBytes` | `nil` | Free disk of the database volume, in bytes
