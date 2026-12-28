<!-- {% raw %} -->
# Helm Upgrade from v11.11.0 to v11.11.1

## Topics

- **[Configuration Changes](#configuration-changes)**
  - [1. PostgreSQL max_locks_per_transaction Setting](#1-postgresql-max_locks_per_transaction-setting)
  - [2. Tracer RULE_SYNC_STALENESS_THRESHOLD_SECONDS Conditional Rendering](#2-tracer-rule_sync_staleness_threshold_seconds-conditional-rendering)
- **[Configuration Reference](#configuration-reference)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Configuration Changes

### 1. PostgreSQL max_locks_per_transaction Setting

**What changed:**

The bundled PostgreSQL subchart now sets `max_locks_per_transaction = 512` in both the primary and read replica configurations, up from the PostgreSQL default of 64.

**Why it matters:**

Midaz 4.8.0 scales its partition lock-floor check by `PARTITION_LOCK_CHECK_PODS` (the chart passes the ledger HPA max, which is 9) and counts the `transaction_intention` table. With the PostgreSQL default of 64, the daily partition `ensure` job exits with status 1 (`lock_table_below_floor`) starting at approximately 20 partitions per table — roughly 11 months after a new database on the default monthly partition layout (9 tables + 12 partitions per year).

The new setting of 512 is the top of the range Midaz measured with 500 connections. It covers:
- The partition ensure check for approximately **12 years**
- Runtime query planning by up to 500 concurrent sessions (matching the chart's connection pool sizes) for approximately **5.9 years**, counting the ledger database alone

> **Important:** Midaz documentation states that when the tracer database shares the same PostgreSQL instance (the chart's default configuration with `postgresql.enabled: true`), you should multiply the lock consumption, which roughly halves the coverage periods above.

**Configuration impact:**

| Setting | v11.11.0 | v11.11.1 |
|---------|----------|----------|
| `postgresql.primary.extendedConfiguration` (includes `max_locks_per_transaction`) | Not set (PostgreSQL default: 64) | `512` |
| `postgresql.readReplicas.extendedConfiguration` (includes `max_locks_per_transaction`) | Not set (PostgreSQL default: 64) | `512` |

**Before (v11.11.0):**

```yaml
postgresql:
  primary:
    extendedConfiguration: |
      max_connections = 500
      shared_buffers = 256MB
      effective_cache_size = 1GB
      maintenance_work_mem = 64MB
      checkpoint_completion_target = 0.9
      wal_buffers = 16MB
      default_statistics_target = 100
      random_page_cost = 1.1
      effective_io_concurrency = 200
      work_mem = 2621kB
      huge_pages = off
      min_wal_size = 1GB
      max_wal_size = 4GB
      max_worker_processes = 4
      max_parallel_workers_per_gather = 2
      max_parallel_workers = 4
      max_parallel_maintenance_workers = 2
      wal_level = logical
      max_wal_senders = 20
      wal_keep_size = 512MB
      max_replication_slots = 20
```

**After (v11.11.1):**

```yaml
postgresql:
  primary:
    extendedConfiguration: |
      max_connections = 500
      shared_buffers = 256MB
      effective_cache_size = 1GB
      maintenance_work_mem = 64MB
      checkpoint_completion_target = 0.9
      wal_buffers = 16MB
      default_statistics_target = 100
      random_page_cost = 1.1
      effective_io_concurrency = 200
      work_mem = 2621kB
      huge_pages = off
      min_wal_size = 1GB
      max_wal_size = 4GB
      max_worker_processes = 4
      max_parallel_workers_per_gather = 2
      max_parallel_workers = 4
      max_parallel_maintenance_workers = 2
      wal_level = logical
      max_wal_senders = 20
      wal_keep_size = 512MB
      max_replication_slots = 20
      # max_locks_per_transaction: midaz 4.8.0 scales its lock-floor check by PARTITION_LOCK_CHECK_PODS
      # (the chart passes the ledger HPA max, 9) and counts transaction_intention. With the PostgreSQL
      # default 64 the daily partition `ensure` exits 1 (lock_table_below_floor) from about 20
      # partitions per table, roughly 11 months after a new database (9 on the default monthly layout,
      # +12 a year). 512 is the top of the range midaz measured with 500 connections: it covers the
      # ensure check for about 12 years and runtime planning by up to 500 sessions (the chart's pools)
      # for about 5.9 years, counting the ledger alone (midaz says to multiply when the tracer database
      # shares the instance, which roughly halves that). See midaz
      # docs/infra/migrations.md ("Floor") at v4.8.0.
      # Keep the same value in both blocks (a standby below the primary refuses to start); each
      # extendedConfiguration is a whole string, so set it in both if you override either.
      # An external PostgreSQL needs the same setting, set by its operator.
      max_locks_per_transaction = 512
```

The read replica configuration receives the same change:

```yaml
postgresql:
  readReplicas:
    extendedConfiguration: |
      max_connections = 500
      shared_buffers = 256MB
      effective_cache_size = 1GB
      maintenance_work_mem = 64MB
      checkpoint_completion_target = 0.9
      wal_buffers = 16MB
      default_statistics_target = 100
      random_page_cost = 1.1
      effective_io_concurrency = 200
      work_mem = 2621kB
      huge_pages = off
      min_wal_size = 1GB
      max_wal_size = 4GB
      max_worker_processes = 4
      max_parallel_workers_per_gather = 2
      max_parallel_workers = 4
      max_parallel_maintenance_workers = 2
      wal_level = logical
      max_wal_senders = 20
      max_replication_slots = 20
      wal_keep_size = 512MB
      # max_locks_per_transaction: same value as the primary (see postgresql.primary).
      max_locks_per_transaction = 512
```

**Operator impact:**

- **If you use the bundled PostgreSQL (`postgresql.enabled: true`) with default settings:** No action required. The upgrade applies the new setting automatically.

- **If you override `postgresql.primary.extendedConfiguration` or `postgresql.readReplicas.extendedConfiguration` in your release values:** You must add `max_locks_per_transaction = 512` to **both** blocks. Each `extendedConfiguration` is a complete replacement string, so your override must include all settings. A PostgreSQL standby with `max_locks_per_transaction` below the primary's value refuses to start.

  Example override preserving the new setting:

  ```yaml
  postgresql:
    primary:
      extendedConfiguration: |
        max_connections = 500
        # ... your other settings ...
        max_locks_per_transaction = 512
    readReplicas:
      extendedConfiguration: |
        max_connections = 500
        # ... your other settings ...
        max_locks_per_transaction = 512
  ```

- **If you use an external PostgreSQL instance (`postgresql.enabled: false`):** You must configure `max_locks_per_transaction = 512` in your external PostgreSQL instance through your database operator or configuration management system. Without this setting, the partition ensure job will fail after approximately 11 months of operation.

> **Warning:** PostgreSQL requires a restart to apply changes to `max_locks_per_transaction`. The bundled subchart will restart the pods automatically during the upgrade. External PostgreSQL operators must plan a maintenance window for the restart.

### 2. Tracer RULE_SYNC_STALENESS_THRESHOLD_SECONDS Conditional Rendering

**What changed:**

The tracer ConfigMap now conditionally renders the `RULE_SYNC_STALENESS_THRESHOLD_SECONDS` environment variable based on the tracer image tag. The variable is included only when the tracer image tag is below `4.8.0-beta.42`.

**Why it matters:**

Tracer version 4.8.0-beta.42 retired the `RULE_SYNC_STALENESS_THRESHOLD_SECONDS` configuration key. The new tracer ignores the setting, but older tracer versions (4.8.0-beta.41 and earlier) still read it and refuse to boot when its value is below `RULE_SYNC_POLL_INTERVAL_SECONDS`.

By conditionally rendering the key, the chart:
- Continues to support tracer images below 4.8.0-beta.42 (which require the setting)
- Avoids rendering obsolete configuration for tracer 4.8.0-beta.42 and later
- Prevents configuration drift and confusion about which settings are active

**Template changes:**

**Before (v11.11.0):**

```yaml
  # RULE SYNC — worker polling for rule changes, cache staleness and delta overlap.
  RULE_SYNC_POLL_INTERVAL_SECONDS: {{ $cm.RULE_SYNC_POLL_INTERVAL_SECONDS | default "10" | quote }}
  RULE_SYNC_STALENESS_THRESHOLD_SECONDS: {{ $cm.RULE_SYNC_STALENESS_THRESHOLD_SECONDS | default "50" | quote }}
  RULE_SYNC_OVERLAP_BUFFER_SECONDS: {{ $cm.RULE_SYNC_OVERLAP_BUFFER_SECONDS | default "2" | quote }}
```

**After (v11.11.1):**

```yaml
  # RULE SYNC — worker polling for rule changes and delta overlap (plus the cache staleness
  # threshold, rendered only for tracer tags below 4.8.0-beta.42, the first that retired it).
  RULE_SYNC_POLL_INTERVAL_SECONDS: {{ $cm.RULE_SYNC_POLL_INTERVAL_SECONDS | default "10" | quote }}
  {{- if include "midaz.tracerRuleSyncStalenessApplies" . }}
  # Tracer 4.8.0-beta.42 retired the staleness setting and ignores it; older tags still read it.
  RULE_SYNC_STALENESS_THRESHOLD_SECONDS: {{ $cm.RULE_SYNC_STALENESS_THRESHOLD_SECONDS | default "50" | quote }}
  {{- end }}
  RULE_SYNC_OVERLAP_BUFFER_SECONDS: {{ $cm.RULE_SYNC_OVERLAP_BUFFER_SECONDS | default "2" | quote }}
```

The chart adds a new helper template `midaz.tracerRuleSyncStalenessApplies` in `templates/_helpers.tpl`:

```yaml
{{/* "true" when the tracer's effective image tag is a SemVer below 4.8.0-beta.42, the first tag that
     retired RULE_SYNC_STALENESS_THRESHOLD_SECONDS (it ignores the key; beta.41 still reads it and
     refuses to boot when it is below RULE_SYNC_POLL_INTERVAL_SECONDS). Like belowHealthMin, a tag that is not
     SemVer (latest, a digest, a sha, 4.0.0.1) is not below: it renders as the current line, and the
     anchored regex keeps semverCompare off those tags. */}}
{{- define "midaz.tracerRuleSyncStalenessApplies" -}}
{{- $tag := toString (.Values.tracer.image.tag | default .Chart.AppVersion) | trimPrefix "v" -}}
{{- if regexMatch "^[0-9]+\\.[0-9]+\\.[0-9]+(-[0-9A-Za-z-]+(\\.[0-9A-Za-z-]+)*)?(\\+[0-9A-Za-z-]+(\\.[0-9A-Za-z-]+)*)?$" $tag -}}
{{- if semverCompare "<4.8.0-beta.42" $tag -}}true{{- end -}}
{{- end -}}
{{- end -}}
```

**Operator impact:**

- **If you use the default tracer image tag (`tracer.image.tag` not set, defaulting to `Chart.AppVersion: "4.8.0"`):** No action required. The chart correctly omits `RULE_SYNC_STALENESS_THRESHOLD_SECONDS` from the ConfigMap because 4.8.0 is above 4.8.0-beta.42.

- **If you pin `tracer.image.tag` to a version below 4.8.0-beta.42:** No action required. The chart continues to render `RULE_SYNC_STALENESS_THRESHOLD_SECONDS` with its default value of `"50"`.

- **If you override `tracer.configmap.RULE_SYNC_STALENESS_THRESHOLD_SECONDS` in your release values:** The override will be respected only when the tracer image tag is below 4.8.0-beta.42. When you upgrade the tracer to 4.8.0-beta.42 or later, the chart will stop rendering the key regardless of your override. You may remove the override from your values at that time to avoid confusion.

- **If you use a non-SemVer tracer image tag (e.g., `latest`, a digest, or a custom tag like `4.0.0.1`):** The chart treats the tag as "not below 4.8.0-beta.42" and omits `RULE_SYNC_STALENESS_THRESHOLD_SECONDS`. If your custom image actually requires the setting, you must either:
  - Use a SemVer-compliant tag below 4.8.0-beta.42, or
  - Manually add the environment variable via `tracer.extraEnvVars`

> **Note:** This change affects only the tracer ConfigMap rendering logic. It does not change the default value of `RULE_SYNC_STALENESS_THRESHOLD_SECONDS` (still `"50"` when rendered) or any other rule sync settings.

## Configuration Reference

The following table shows the configuration changes in v11.11.1:

| Setting | v11.11.0 | v11.11.1 |
|---------|----------|----------|
| `postgresql.primary.extendedConfiguration` (includes `max_locks_per_transaction`) | PostgreSQL default (64) | `512` |
| `postgresql.readReplicas.extendedConfiguration` (includes `max_locks_per_transaction`) | PostgreSQL default (64) | `512` |
| `tracer.configmap.RULE_SYNC_STALENESS_THRESHOLD_SECONDS` (rendering) | Always rendered | Rendered only when `tracer.image.tag < 4.8.0-beta.42` |

**New template helpers:**

| Helper | Purpose |
|--------|---------|
| `midaz.tracerRuleSyncStalenessApplies` | Returns `"true"` when the tracer image tag is a SemVer below 4.8.0-beta.42, controlling whether `RULE_SYNC_STALENESS_THRESHOLD_SECONDS` is rendered in the ConfigMap |

## Preview changes before upgrading

```bash
helm diff upgrade midaz oci://registry-1.docker.io/lerianstudio/midaz-helm -n midaz --version 11.11.1
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade midaz oci://registry-1.docker.io/lerianstudio/midaz-helm -n midaz --version 11.11.1
```
<!-- {% endraw %} -->
