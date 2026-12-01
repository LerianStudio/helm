<!-- {% raw %} -->
# Helm Upgrade from v1.0.11 to v1.0.12

## Topics

- **[Release scope](#release-scope)**
- **[Multi-tenant removal](#multi-tenant-removal)**
  - [Configuration changes](#configuration-changes)
  - [Migration steps](#migration-steps)
- **[Outbox configuration removal](#outbox-configuration-removal)**
- **[Environment variable cleanup](#environment-variable-cleanup)**
  - [Removed application settings](#removed-application-settings)
  - [Removed worker settings](#removed-worker-settings)
  - [Removed RabbitMQ settings](#removed-rabbitmq-settings)
  - [Removed Swagger settings](#removed-swagger-settings)
  - [Removed pagination and audit API settings](#removed-pagination-and-audit-api-settings)
  - [Removed AWS and M2M settings](#removed-aws-and-m2m-settings)
- **[Documentation updates](#documentation-updates)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Release scope

Chart 1.0.12 removes multi-tenant support and simplifies the configuration schema by eliminating unused environment variables. This is a **breaking change** for installations that have multi-tenancy enabled. The chart now assumes single-tenant deployment only, with direct PostgreSQL and Redis connections configured via `global.datastores`.

The `appVersion` remains `1.4.2`. No application image tags change by default. The release focuses on configuration schema cleanup and removal of the multi-tenant code path.

> **Warning:** If your installation has `global.multiTenant.enabled=true` or `common.configmap.MULTI_TENANT_ENABLED=true`, you **must** migrate to single-tenant mode before upgrading. Multi-tenant configurations will cause the upgrade to fail.

## Multi-tenant removal

### Configuration changes

The following multi-tenant configuration blocks and fields have been completely removed:

| Setting | v1.0.11 | v1.0.12 |
|---------|---------|---------|
| `global.multiTenant` | Supported (enabled, url, redisHost, redisPort, redisTls, redisCaCert) | **Removed** |
| `common.multiTenant` | Supported (poolMaxConns, poolMaxIdleConns, maxTenantPools, idleTimeoutSec, timeoutSec, cacheTtlSec, connectionsCheckIntervalSec, circuitBreakerThreshold, circuitBreakerTimeoutSec, allowInsecureHttp) | **Removed** |
| `common.m2m` | Supported (targetService, credentialCacheTtlSec) | **Removed** |
| `common.secrets.MULTI_TENANT_SERVICE_API_KEY` | Required when multi-tenant enabled | **Removed** |
| `common.secrets.MULTI_TENANT_REDIS_PASSWORD` | Required when multi-tenant enabled | **Removed** |
| `migrations.enabled` behavior | Suppressed when multi-tenant enabled | Always rendered when enabled (single-tenant only) |

**Before (v1.0.11):**

```yaml
global:
  multiTenant:
    enabled: true
    url: "http://tenant-manager:4026"
    redisHost: "valkey.internal"
    redisPort: 6379
    redisTls: true

common:
  multiTenant:
    poolMaxConns: 20
    poolMaxIdleConns: 5
    timeoutSec: 30
  m2m:
    targetService: "br-sta"
    credentialCacheTtlSec: 300
  secrets:
    MULTI_TENANT_SERVICE_API_KEY: "secret-key"
    MULTI_TENANT_REDIS_PASSWORD: "redis-password"
```

**After (v1.0.12):**

```yaml
# Multi-tenant blocks removed entirely
# Use direct datastore configuration instead:
global:
  datastores:
    postgres:
      host: "postgres.internal"
      port: 5432
    redis:
      host: "valkey.internal:6379"

common:
  secrets:
    POSTGRES_PASSWORD: "postgres-password"
    REDIS_PASSWORD: "redis-password"
```

### Migration steps

If your installation currently uses multi-tenant mode:

1. **Verify single-tenant compatibility**: Confirm that your deployment serves only one client/organization and can use direct PostgreSQL and Redis connections.

2. **Extract tenant-specific configuration**: If you have tenant-specific database credentials or connection strings managed by the tenant-manager, obtain the direct connection details for your single tenant.

3. **Update values.yaml**: Remove all `global.multiTenant` and `common.multiTenant` blocks. Configure direct datastores:

```yaml
global:
  datastores:
    postgres:
      host: "your-postgres-host"
      port: 5432
      database: "br_sta"
      username: "br_sta_user"
    redis:
      host: "your-redis-host:6379"

common:
  secrets:
    POSTGRES_PASSWORD: "your-postgres-password"
    REDIS_PASSWORD: "your-redis-password"
```

4. **Remove multi-tenant secrets**: Delete `MULTI_TENANT_SERVICE_API_KEY`, `MULTI_TENANT_REDIS_PASSWORD`, and any M2M-related secrets from `common.secrets` or `common.secretRefs`.

5. **Verify migrations configuration**: The `migrations.enabled` flag now always renders the migration Job when enabled. In v1.0.11, multi-tenant mode suppressed this Job. Ensure your migration strategy accounts for this change:

```yaml
migrations:
  enabled: true  # Now always creates Job/Hook in single-tenant mode
```

> **Important:** The chart will fail to render if any multi-tenant configuration keys remain in your values. The NOTES.txt template will warn about removed keys if detected.

## Outbox configuration removal

The `common.outbox` configuration block has been removed. The application now uses lib-commons outbox dispatcher with non-configurable defaults for cadence, retries, and the 30-day purge of published rows.

| Setting | v1.0.11 | v1.0.12 |
|---------|---------|---------|
| `common.outbox.enabled` | Configurable (default: true) | **Removed** (always enabled internally) |
| `common.outbox.tableName` | Configurable (default: outbox_events) | **Removed** (hardcoded) |
| `common.outbox.dispatchIntervalSec` | Configurable (default: 2) | **Removed** (lib-commons default) |
| `common.outbox.batchSize` | Configurable (default: 50) | **Removed** (lib-commons default) |
| `common.outbox.publishMaxAttempts` | Configurable (default: 3) | **Removed** (lib-commons default) |
| `common.outbox.publishBackoffMs` | Configurable (default: 200) | **Removed** (lib-commons default) |
| `common.outbox.retryWindowSec` | Configurable (default: 300) | **Removed** (lib-commons default) |
| `common.outbox.maxDispatchAttempts` | Configurable (default: 10) | **Removed** (lib-commons default) |
| `common.outbox.processingTimeoutSec` | Configurable (default: 600) | **Removed** (lib-commons default) |
| `common.outbox.maxFailedPerBatch` | Configurable (default: 25) | **Removed** (lib-commons default) |
| `common.outbox.includeTenantMetrics` | Configurable (default: false) | **Removed** |
| `common.outbox.priorityEventTypes` | Configurable | **Removed** |
| `common.outbox.allowEmptyTenant` | Configurable (default: true) | **Removed** |

**Before (v1.0.11):**

```yaml
common:
  outbox:
    enabled: true
    tableName: "outbox_events"
    dispatchIntervalSec: 2
    batchSize: 50
    publishMaxAttempts: 3
    retryWindowSec: 300
```

**After (v1.0.12):**

```yaml
# Outbox block removed entirely
# The outbox is always enabled with lib-commons defaults
# No configuration required
```

> **Note:** If you previously tuned outbox dispatch parameters, those settings will be ignored after upgrade. The lib-commons dispatcher uses its own internal defaults. Monitor outbox delivery metrics after upgrade to verify acceptable performance.

## Environment variable cleanup

### Removed application settings

The following application-level environment variables are no longer rendered:

| Environment Variable | v1.0.11 Default | Removal Reason |
|---------------------|-----------------|----------------|
| `DEFAULT_TENANT_ID` | 11111111-1111-1111-1111-111111111111 | Multi-tenant removal |
| `DB_METRICS_INTERVAL_SEC` | 15 | Unused by application |
| `IDEMPOTENCY_RETRY_WINDOW_SEC` | 300 | Unused by application |

**Before (v1.0.11):**

```yaml
common:
  app:
    defaultTenantId: "11111111-1111-1111-1111-111111111111"
    dbMetricsIntervalSec: 15
    idempotencyRetryWindowSec: 300
```

**After (v1.0.12):**

```yaml
common:
  app:
    # defaultTenantId removed
    # dbMetricsIntervalSec removed
    # idempotencyRetryWindowSec removed
```

### Removed worker settings

Worker job configuration has been simplified by removing `serviceName` fields and unused parameters:

| Environment Variable | v1.0.11 | v1.0.12 |
|---------------------|---------|---------|
| `SCHEDULER_SERVICE_NAME` | Configurable | **Removed** |
| `SCHEDULER_STALE_CLEANUP_INTERVAL_HOURS` | Configurable | **Removed** |
| `AUDIT_PUBLISHER_INTERVAL_SEC` | Configurable | **Removed** (lib-commons default) |
| `AUDIT_PUBLISHER_BATCH_SIZE` | Configurable | **Removed** (lib-commons default) |
| `AUDIT_PUBLISHER_MAX_ATTEMPTS` | Configurable | **Removed** (lib-commons default) |
| `AUDIT_PUBLISHER_LOCK_CLASS_ID` | Configurable | **Removed** |
| `AUDIT_PUBLISHER_SERVICE_NAME` | Configurable | **Removed** |
| `AUDIT_CONSUMER_DEDUP_TTL_SEC` | Configurable | **Removed** |
| `AUDIT_CONSUMER_SERVICE_NAME` | Configurable | **Removed** |
| `AUDIT_PARTITION_SERVICE_NAME` | Configurable | **Removed** |
| `AUDIT_CLEANUP_ENABLED` | Configurable (default: false) | **Removed** (30-day purge in lib-commons) |
| `AUDIT_CLEANUP_INTERVAL_HOURS` | Configurable | **Removed** |
| `AUDIT_CLEANUP_RETENTION_DAYS` | Configurable | **Removed** |
| `AUDIT_CLEANUP_SERVICE_NAME` | Configurable | **Removed** |
| `AUDIT_VERIFIER_SERVICE_NAME` | Configurable | **Removed** |
| `AUDIT_EXPORT_GENERATOR_SERVICE_NAME` | Configurable | **Removed** |
| `BUSINESS_EVENTS_INTERVAL_SEC` | Configurable | **Removed** (lib-commons default) |
| `BUSINESS_EVENTS_BATCH_SIZE` | Configurable | **Removed** (lib-commons default) |
| `BUSINESS_EVENTS_MAX_ATTEMPTS` | Configurable | **Removed** (lib-commons default) |
| `BUSINESS_EVENTS_SERVICE_NAME` | Configurable | **Removed** |
| `BUSINESS_EVENTS_LOCK_CLASS_ID` | Configurable | **Removed** |

**Before (v1.0.11):**

```yaml
worker:
  scheduler:
    serviceName: "br-sta-scheduler"
    staleCleanupIntervalHours: 24
  auditPublisher:
    intervalSec: 2
    batchSize: 50
    maxAttempts: 3
    serviceName: "br-sta-audit-publisher"
    lockClassId: 1001
  auditCleanup:
    enabled: true
    intervalHours: 24
    retentionDays: 30
    serviceName: "br-sta-audit-cleanup"
  businessEvents:
    intervalSec: 5
    batchSize: 100
    maxAttempts: 5
    serviceName: "br-sta-business-events"
    lockClassId: 1002
```

**After (v1.0.12):**

```yaml
worker:
  scheduler:
    # serviceName removed
    # staleCleanupIntervalHours removed
  auditPublisher:
    # intervalSec removed (lib-commons default)
    # batchSize removed (lib-commons default)
    # maxAttempts removed (lib-commons default)
    # serviceName removed
    # lockClassId removed
  # auditCleanup block removed entirely (30-day purge in lib-commons)
  businessEvents:
    # intervalSec removed (lib-commons default)
    # batchSize removed (lib-commons default)
    # maxAttempts removed (lib-commons default)
    # serviceName removed
    # lockClassId removed
```

> **Note:** The audit outbox publisher and business events delivery now use lib-commons outbox dispatcher defaults. The 30-day purge of published rows is automatic and not configurable.

### Removed RabbitMQ settings

| Environment Variable | v1.0.11 | v1.0.12 |
|---------------------|---------|---------|
| `RABBITMQ_PORT_HOST` | Configurable (management port) | **Removed** (only used for health check URL default) |
| `RABBITMQ_EXCHANGE` | Configurable (default: events) | **Removed** |

**Before (v1.0.11):**

```yaml
common:
  rabbitmq:
    exchange: "events"
```

**After (v1.0.12):**

```yaml
common:
  rabbitmq:
    # exchange removed (not used by application)
```

### Removed Swagger settings

Most Swagger configuration fields have been removed, leaving only essential runtime toggles:

| Environment Variable | v1.0.11 | v1.0.12 |
|---------------------|---------|---------|
| `SWAGGER_TITLE` | Configurable (default: BR-STA Service API) | **Removed** |
| `SWAGGER_VERSION` | Configurable (default: appVersion) | **Removed** |
| `SWAGGER_BASE_PATH` | Configurable (default: /) | **Removed** |
| `SWAGGER_LEFT_DELIM` | Configurable (default: {{) | **Removed** |
| `SWAGGER_RIGHT_DELIM` | Configurable (default: }}) | **Removed** |
| `SWAGGER_DESCRIPTION` | Configurable | **Removed** |

**Before (v1.0.11):**

```yaml
common:
  swagger:
    enabled: false
    title: "BR-STA Service API"
    version: "1.4.2"
    basePath: "/"
    leftDelim: "{{"
    rightDelim: "}}"
    description: "Custom description"
    host: "api.example.com"
    schemes: "https"
```

**After (v1.0.12):**

```yaml
common:
  swagger:
    enabled: false
    host: "api.example.com"
    schemes: "https"
```

### Removed pagination and audit API settings

All pagination and audit API configuration blocks have been removed:

| Block | v1.0.11 | v1.0.12 |
|-------|---------|---------|
| `common.pagination` | Supported (maxLimit, maxMonthDateRange) | **Removed** |
| `common.auditApi` | Supported (defaultPageSize, maxPageSize, maxExportDateRangeDays) | **Removed** |

**Before (v1.0.11):**

```yaml
common:
  pagination:
    maxLimit: 100
    maxMonthDateRange: 3
  auditApi:
    defaultPageSize: 50
    maxPageSize: 1000
    maxExportDateRangeDays: 90
```

**After (v1.0.12):**

```yaml
# pagination and auditApi blocks removed entirely
```

### Removed AWS and M2M settings

The AWS SDK configuration comment has been updated to reflect removal of M2M usage:

| Setting | v1.0.11 | v1.0.12 |
|---------|---------|---------|
| `common.aws` comment | "AWS SDK: region (AWS_REGION — S3 signing region fallback, M2M, KMS region fallback)" | "AWS SDK: region (AWS_REGION — S3 signing region fallback, KMS region fallback)" |
| `common.m2m` | Supported (targetService, credentialCacheTtlSec) | **Removed** |

**Before (v1.0.11):**

```yaml
common:
  m2m:
    targetService: "br-sta"
    credentialCacheTtlSec: 300
  aws:
    region: "us-east-1"
```

**After (v1.0.12):**

```yaml
common:
  aws:
    region: "us-east-1"
  # m2m block removed
```

## Documentation updates

The Chart.yaml `appVersion` comment has been updated to reflect that the mock STA server image is now released alongside the manager, worker, and migrations images:

**Before (v1.0.11):**

```yaml
# NOTE: appVersion is the default image tag for the manager, the worker and the
# migrations Job (the three images are released together under one tag). Override
# via manager.image.tag / worker.image.tag / migrations.image.tag when needed.
```

**After (v1.0.12):**

```yaml
# NOTE: appVersion is the default image tag for the manager, the worker, the
# migrations Job and the dev-only mock STA server (the four images are released
# together under one tag). Override via manager.image.tag / worker.image.tag /
# migrations.image.tag / mockSta.image.tag when needed.
```

The values.yaml top-level comment has been updated to clarify the worker's responsibilities:

**Before (v1.0.11):**

```yaml
# Multi-component chart: the MANAGER (cmd/manager — HTTP API: transfers,
# credentials, audit read API) and the WORKER (cmd/worker — the BACEN transfer
# scheduler, inbound polling, audit publisher/consumer, business-event delivery,
# scheduled jobs).
```

**After (v1.0.12):**

```yaml
# Multi-component chart: the MANAGER (cmd/manager — HTTP API: transfers,
# credentials, audit read API) and the WORKER (cmd/worker — the BACEN transfer
# scheduler, inbound polling, outbox delivery (audit + business facts), audit
# consumer, scheduled jobs).
```

The migrations section comment has been updated to remove multi-tenant references:

**Before (v1.0.11):**

```yaml
# SINGLE-TENANT ONLY: the runner refuses MULTI_TENANT_ENABLED=true, so the Job is
# not rendered when multi-tenancy is on (tenant schemas are provisioned by the
# tenant manager).
```

**After (v1.0.12):**

```yaml
# (No special multi-tenant note — single-tenant is the only mode)
```

## Preview changes before upgrading

```bash
helm diff upgrade br-sta oci://ghcr.io/lerianstudio/br-sta-helm -n br-sta --version 1.0.12
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade br-sta oci://ghcr.io/lerianstudio/br-sta-helm -n br-sta --version 1.0.12
```
<!-- {% endraw %} -->
