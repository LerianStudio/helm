# Helm Upgrade from v0.x to v1.x

## Table of Contents

- **[Breaking Changes](#breaking-changes)**
  - [Chart Name Change](#chart-name-change)
  - [Required Configuration](#required-configuration)
  - [Image Pull Secrets](#image-pull-secrets)
  - [Namespace Handling](#namespace-handling)
- **[Features](#features)**
  - [1. Multi-Tenant Support](#1-multi-tenant-support)
  - [2. Streaming Integration](#2-streaming-integration)
  - [3. Bundled Datastores](#3-bundled-datastores)
  - [4. External PostgreSQL Bootstrap](#4-external-postgresql-bootstrap)
  - [5. Database Migrations](#5-database-migrations)
  - [6. Health and Observability](#6-health-and-observability)
  - [7. Rate Limiting and Circuit Breaker](#7-rate-limiting-and-circuit-breaker)
  - [8. Outbox Pattern](#8-outbox-pattern)
- **[Deployment Scenarios](#deployment-scenarios)**
  - [Scenario 1: External Datastores (Recommended for Production)](#scenario-1-external-datastores-recommended-for-production)
  - [Scenario 2: Bundled Datastores (Development/Testing)](#scenario-2-bundled-datastores-developmenttesting)
  - [Scenario 3: Multi-Tenant Mode](#scenario-3-multi-tenant-mode)
- **[Configuration Reference](#configuration-reference)**
  - [Global Configuration](#global-configuration)
  - [Charter Service Configuration](#charter-service-configuration)
  - [Datastore Configuration](#datastore-configuration)
  - [Security Configuration](#security-configuration)
  - [New Environment Variables](#new-environment-variables)
- **[Migration Steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Breaking Changes

### Chart Name Change

The chart name has changed from `charter` to `charter-helm` in the Chart.yaml metadata.

| Setting | v0.0.0 | v1.0.0 |
|---------|--------|--------|
| Chart name | N/A (new chart) | `charter-helm` |
| OCI registry | N/A | `oci://ghcr.io/lerianstudio` |

> **Important:** This is the initial release of the Charter Helm chart. If you are migrating from a custom deployment, you will need to adapt your existing configuration to match the chart's structure.

### Required Configuration

The v1.0.0 release introduces several **mandatory** configuration values that must be set before deployment:

| Configuration | Required When | Failure Behavior |
|---------------|---------------|------------------|
| `charter.trustedProxies` | `ENVIRONMENT_NAME=production` | Service refuses to boot |
| `charter.secrets.POSTGRES_PASSWORD` | Always (production) | Service refuses to boot |
| `charter.configmap.MIDAZ_LEDGER_URL` | Always | Service refuses to boot |
| `charter.configmap.MIDAZ_TRACER_URL` | Always | Service refuses to boot |
| `charter.secrets.IDP_M2M_CLIENT_ID` and `IDP_M2M_CLIENT_SECRET` | `global.idp.declarationEnabled=true` | Service refuses to boot |
| `charter.secrets.MULTI_TENANT_SERVICE_API_KEY` | `charter.multiTenant.enabled=true` | Service refuses to boot |

> **Warning:** The service will fail to start if these required values are not provided in the appropriate deployment mode.

**Example minimal production configuration:**

```yaml
charter:
  trustedProxies: "10.0.0.0/8"
  configmap:
    MIDAZ_LEDGER_URL: "https://midaz.example.com"
    MIDAZ_TRACER_URL: "https://tracer.example.com"
  secrets:
    POSTGRES_PASSWORD: "your-secure-password"
```

### Image Pull Secrets

The Charter container images are hosted in a private GitHub Container Registry (`ghcr.io/lerianstudio/charter`). You **must** configure image pull secrets to authenticate.

```yaml
charter:
  imagePullSecrets:
    - name: ghcr-pull-secret
```

> **Important:** Create the secret in your namespace before installing:
> ```bash
> kubectl create secret docker-registry ghcr-pull-secret \
>   --docker-server=ghcr.io \
>   --docker-username=YOUR_GITHUB_USERNAME \
>   --docker-password=YOUR_GITHUB_TOKEN \
>   --namespace=charter
> ```

The same applies to the migrations image:

```yaml
migrations:
  imagePullSecrets:
    - name: ghcr-pull-secret
```

### Namespace Handling

The chart defaults to creating resources in the `charter` namespace:

```yaml
namespaceOverride: "charter"
```

| Setting | v0.0.0 | v1.0.0 |
|---------|--------|--------|
| Default namespace | Release namespace | `charter` |
| Override field | N/A | `namespaceOverride` |

> **Note:** If you want to use the Helm release namespace instead, set `namespaceOverride: ""` in your values.

## Features

### 1. Multi-Tenant Support

The chart now supports multi-tenant deployments through the Lerian Tenant Manager integration.

**Configuration:**

```yaml
charter:
  multiTenant:
    enabled: true
  secrets:
    MULTI_TENANT_SERVICE_API_KEY: "your-tenant-manager-api-key"

global:
  multiTenant:
    url: "https://tenant-manager.example.com"
    redisHost: "tenant-redis.example.com:6379"
    redisPort: "6379"
    redisTls: "true"
```

| Flag | Default | Description |
|------|---------|-------------|
| `charter.multiTenant.enabled` | `false` | Enable multi-tenant mode |
| `global.multiTenant.url` | `""` | Tenant Manager URL (must be HTTPS) |
| `global.multiTenant.redisHost` | `""` | Redis host for tenant events |
| `global.multiTenant.redisPort` | `""` | Redis port for tenant events |
| `global.multiTenant.redisTls` | `""` | Enable TLS for tenant Redis connection |

> **Warning:** When `charter.multiTenant.enabled=true`, the service requires `charter.secrets.MULTI_TENANT_SERVICE_API_KEY` and will refuse to boot without it.

### 2. Streaming Integration

The chart supports event streaming through Kafka-compatible brokers.

**Configuration:**

```yaml
charter:
  streaming:
    enabled: true
    clientId: "charter"
    cloudeventsSource: "charter"
  configmap:
    OUTBOX_ENABLED: "true"

global:
  streaming:
    brokers: "kafka-broker-1:9092,kafka-broker-2:9092"
```

| Flag | Default | Description |
|------|---------|-------------|
| `charter.streaming.enabled` | `false` | Enable streaming integration |
| `charter.streaming.clientId` | `charter` | Kafka client ID |
| `charter.streaming.cloudeventsSource` | `charter` | CloudEvents source identifier |
| `global.streaming.brokers` | `""` | Comma-separated Kafka broker addresses |

> **Note:** Streaming requires `charter.configmap.OUTBOX_ENABLED="true"` to function properly.

### 3. Bundled Datastores

The chart can optionally bundle PostgreSQL and Valkey (Redis-compatible) for development and testing environments.

**Before (v0.0.0):**
No bundled datastores were available.

**After (v1.0.0):**

```yaml
postgresql:
  enabled: true
  external: false
  auth:
    username: "charter"
    database: "charter"
    password: "dev-password"

valkey:
  enabled: true
  external: false
  auth:
    enabled: true
```

| Setting | Default | Description |
|---------|---------|-------------|
| `postgresql.enabled` | `false` | Enable bundled PostgreSQL |
| `postgresql.external` | `true` | Mark as external (when disabled) |
| `valkey.enabled` | `false` | Enable bundled Valkey |
| `valkey.external` | `true` | Mark as external (when disabled) |

> **Warning:** Bundled datastores are **NOT recommended for production**. They default to `enabled: false` and `external: true`, expecting pre-provisioned external databases.

### 4. External PostgreSQL Bootstrap

A pre-install hook Job can bootstrap the `charter` database and role on an external PostgreSQL instance.

**Configuration:**

```yaml
global:
  externalPostgresDefinitions:
    enabled: true
    connection:
      host: "postgres.example.com"
      port: "5432"
    postgresAdminLogin:
      username: "postgres"
      password: "admin-password"
    charterCredentials:
      password: "charter-password"
```

| Flag | Default | Description |
|------|---------|-------------|
| `global.externalPostgresDefinitions.enabled` | `false` | Enable bootstrap Job |
| `global.externalPostgresDefinitions.connection.host` | `""` | PostgreSQL host |
| `global.externalPostgresDefinitions.connection.port` | `"5432"` | PostgreSQL port |
| `global.externalPostgresDefinitions.postgresAdminLogin.username` | `"postgres"` | Admin username |
| `global.externalPostgresDefinitions.charterCredentials.password` | `""` | Password for charter role |

> **Important:** The bootstrap Job only creates the database and role named `charter`. If your application uses different names, create them manually and leave this feature disabled.

**Using existing secrets:**

```yaml
global:
  externalPostgresDefinitions:
    enabled: true
    postgresAdminLogin:
      useExistingSecret:
        name: "postgres-admin-secret"
    charterCredentials:
      useExistingSecret:
        name: "charter-db-secret"
```

### 5. Database Migrations

Schema migrations are applied automatically via a Helm hook Job before the service starts.

**Configuration:**

```yaml
migrations:
  enabled: true
  image:
    repository: ghcr.io/lerianstudio/charter-migrations
    tag: "1.0.0-beta.6"
    pullPolicy: IfNotPresent
  imagePullSecrets:
    - name: ghcr-pull-secret
  backoffLimit: 3
  activeDeadlineSeconds: 600
  ttlSecondsAfterFinished: 600
```

| Flag | Default | Description |
|------|---------|-------------|
| `migrations.enabled` | `true` | Render the migrations Job |
| `migrations.image.repository` | `ghcr.io/lerianstudio/charter-migrations` | Migrations runner image |
| `migrations.image.tag` | `1.0.0-beta.6` | Image tag (defaults to appVersion) |
| `migrations.backoffLimit` | `3` | Job retry limit |
| `migrations.activeDeadlineSeconds` | `600` | Job timeout |
| `migrations.ttlSecondsAfterFinished` | `600` | Job cleanup delay |

> **Note:** The migrations Job uses Helm hooks (`pre-install`, `pre-upgrade`) and ArgoCD hooks (`Sync`) to run before the main deployment.

**Override connection details:**

```yaml
migrations:
  postgres:
    host: "postgres-primary.example.com"
    port: "5432"
    user: "charter"
    database: "charter"
    sslMode: "require"
    passwordSecret:
      name: "charter-db-secret"
      key: POSTGRES_PASSWORD
```

### 6. Health and Observability

The chart integrates the `lerian-common.health` preset, providing standardized health checks and observability.

**Configuration:**

```yaml
charter:
  health:
    stack: go
  otel:
    enabled: true

global:
  observability:
    enabled: true
    otlpEndpoint: "http://otel-collector:4317"
    deploymentEnvironment: "production"
    allowInsecureOtel: false
```

| Flag | Default | Description |
|------|---------|-------------|
| `charter.health.stack` | `go` | Health check preset (go/node/java) |
| `charter.otel.enabled` | `false` | Enable OpenTelemetry |
| `global.observability.enabled` | `""` | Global observability toggle |
| `global.observability.otlpEndpoint` | `""` | OTLP collector endpoint |
| `global.observability.deploymentEnvironment` | `""` | Environment label for traces |

**Health endpoints:**

- **API port:** `8080` (HTTP API traffic)
- **Health port:** `8099` (internal health checks, never exposed via Ingress)

> **Warning:** Never route Ingress traffic to port `8099`. It is for internal probes only.

**Probes configuration:**

The health preset automatically configures:
- Liveness probe on `/health/live`
- Readiness probe on `/health/ready`
- Startup probe on `/health/startup`

### 7. Rate Limiting and Circuit Breaker

Built-in rate limiting and circuit breaker patterns are configurable.

**Configuration:**

```yaml
charter:
  configmap:
    RATE_LIMIT_ENABLED: "true"
    RATE_LIMIT_MAX: "500"
    RATE_LIMIT_WINDOW_SEC: "60"
    AGGRESSIVE_RATE_LIMIT_MAX: "100"
    AGGRESSIVE_RATE_LIMIT_WINDOW_SEC: "60"
    CIRCUIT_BREAKER_ENABLED: "false"
```

| Flag | Default | Description |
|------|---------|-------------|
| `RATE_LIMIT_ENABLED` | `"true"` | Enable rate limiting |
| `RATE_LIMIT_MAX` | `"500"` | Max requests per window |
| `RATE_LIMIT_WINDOW_SEC` | `"60"` | Rate limit window in seconds |
| `AGGRESSIVE_RATE_LIMIT_MAX` | `"100"` | Aggressive limit for sensitive endpoints |
| `AGGRESSIVE_RATE_LIMIT_WINDOW_SEC` | `"60"` | Aggressive limit window |
| `CIRCUIT_BREAKER_ENABLED` | `"false"` | Enable circuit breaker |

### 8. Outbox Pattern

The chart supports the transactional outbox pattern for reliable event publishing.

**Configuration:**

```yaml
charter:
  configmap:
    OUTBOX_ENABLED: "false"
    OUTBOX_TABLE_NAME: "outbox_events"
    OUTBOX_DISPATCH_INTERVAL_SEC: "2"
    OUTBOX_BATCH_SIZE: "50"
    OUTBOX_PUBLISH_MAX_ATTEMPTS: "3"
    OUTBOX_PUBLISH_BACKOFF_MS: "200"
    OUTBOX_RETRY_WINDOW_SEC: "300"
    OUTBOX_MAX_DISPATCH_ATTEMPTS: "10"
    OUTBOX_PROCESSING_TIMEOUT_SEC: "600"
    OUTBOX_MAX_FAILED_PER_BATCH: "25"
    OUTBOX_INCLUDE_TENANT_METRICS: "false"
    OUTBOX_PRIORITY_EVENT_TYPES: ""
    OUTBOX_ALLOW_EMPTY_TENANT: "true"
```

| Flag | Default | Description |
|------|---------|-------------|
| `OUTBOX_ENABLED` | `"false"` | Enable outbox pattern |
| `OUTBOX_TABLE_NAME` | `"outbox_events"` | Database table name |
| `OUTBOX_DISPATCH_INTERVAL_SEC` | `"2"` | Polling interval |
| `OUTBOX_BATCH_SIZE` | `"50"` | Events per batch |
| `OUTBOX_PUBLISH_MAX_ATTEMPTS` | `"3"` | Retry attempts per event |

> **Note:** Outbox requires `OUTBOX_ENABLED="true"` and is typically used with `charter.streaming.enabled=true`.

## Deployment Scenarios

### Scenario 1: External Datastores (Recommended for Production)

This is the **recommended production configuration** using pre-provisioned PostgreSQL and Redis.

**Step 1:** Create the namespace and secrets

```bash
kubectl create namespace charter

kubectl create secret generic charter-secrets \
  --from-literal=POSTGRES_PASSWORD='your-postgres-password' \
  --from-literal=REDIS_PASSWORD='your-redis-password' \
  --namespace=charter

kubectl create secret docker-registry ghcr-pull-secret \
  --docker-server=ghcr.io \
  --docker-username=YOUR_GITHUB_USERNAME \
  --docker-password=YOUR_GITHUB_TOKEN \
  --namespace=charter
```

**Step 2:** Configure values.yaml

```yaml
namespaceOverride: "charter"

global:
  cloud: "aws"
  datastores:
    postgres:
      host: "postgres.example.com"
      port: "5432"
      user: "charter"
      ssl: "require"
    redis:
      host: "redis.example.com:6379"
      tls: "true"
  observability:
    enabled: true
    otlpEndpoint: "http://otel-collector:4317"
    deploymentEnvironment: "production"
  auth:
    enabled: "true"

charter:
  enabled: true
  replicaCount: 3
  imagePullSecrets:
    - name: ghcr-pull-secret
  trustedProxies: "10.0.0.0/8"
  configmap:
    ENVIRONMENT_NAME: "production"
    MIDAZ_LEDGER_URL: "https://midaz.example.com"
    MIDAZ_TRACER_URL: "https://tracer.example.com"
  useExistingSecret: true
  existingSecretName: "charter-secrets"
  ingress:
    enabled: true
    className: "nginx"
    hosts:
      - host: "charter.example.com"
        paths:
          - path: /
            pathType: Prefix
    tls:
      - secretName: charter-tls
        hosts:
          - charter.example.com

migrations:
  enabled: true
  imagePullSecrets:
    - name: ghcr-pull-secret

postgresql:
  enabled: false
  external: true

valkey:
  enabled: false
  external: true
```

**Step 3:** Install the chart

```bash
helm install charter oci://ghcr.io/lerianstudio/charter-helm \
  --namespace charter \
  --version 1.0.0 \
  --values values.yaml
```

### Scenario 2: Bundled Datastores (Development/Testing)

For local development or testing, you can enable bundled PostgreSQL and Valkey.

```yaml
namespaceOverride: "charter"

charter:
  enabled: true
  replicaCount: 1
  imagePullSecrets:
    - name: ghcr-pull-secret
  trustedProxies: "10.0.0.0/8"
  configmap:
    ENVIRONMENT_NAME: "development"
    MIDAZ_LEDGER_URL: "http://midaz:8080"
    MIDAZ_TRACER_URL: "http://midaz-tracer:4020"
  secrets:
    POSTGRES_PASSWORD: "dev-password"
    REDIS_PASSWORD: "dev-password"
  autoscaling:
    enabled: false

migrations:
  enabled: true
  imagePullSecrets:
    - name: ghcr-pull-secret

postgresql:
  enabled: true
  external: false
  auth:
    username: "charter"
    database: "charter"
    password: "dev-password"

valkey:
  enabled: true
  external: false
  auth:
    enabled: true
    password: "dev-password"
```

> **Warning:** This configuration is **NOT suitable for production**. Bundled datastores lack persistence, backup, and high-availability features.

### Scenario 3: Multi-Tenant Mode

Enable multi-tenant support with Tenant Manager integration.

```yaml
namespaceOverride: "charter"

global:
  cloud: "aws"
  datastores:
    postgres:
      host: "postgres.example.com"
      port: "5432"
      user: "charter"
      ssl: "require"
    redis:
      host: "redis.example.com:6379"
      tls: "true"
  multiTenant:
    url: "https://tenant-manager.example.com"
    redisHost: "tenant-redis.example.com:6379"
    redisPort: "6379"
    redisTls: "true"
  auth:
    enabled: "true"

charter:
  enabled: true
  imagePullSecrets:
    - name: ghcr-pull-secret
  trustedProxies: "10.0.0.0/8"
  multiTenant:
    enabled: true
  configmap:
    ENVIRONMENT_NAME: "production"
    MIDAZ_LEDGER_URL: "https://midaz.example.com"
    MIDAZ_TRACER_URL: "https://tracer.example.com"
  secrets:
    POSTGRES_PASSWORD: "your-postgres-password"
    REDIS_PASSWORD: "your-redis-password"
    MULTI_TENANT_SERVICE_API_KEY: "your-tenant-manager-api-key"
    MULTI_TENANT_REDIS_PASSWORD: "your-tenant-redis-password"

migrations:
  enabled: true
  imagePullSecrets:
    - name: ghcr-pull-secret

postgresql:
  enabled: false
  external: true

valkey:
  enabled: false
  external: true
```

## Configuration Reference

### Global Configuration

The `global` section provides environment-wide settings shared across all Lerian services.

```yaml
global:
  cloud: "aws"
  datastores:
    postgres:
      host: "postgres.example.com"
      port: "5432"
      user: "charter"
      ssl: "require"
    redis:
      host: "redis.example.com:6379"
      tls: "true"
  observability:
    enabled: true
    otlpEndpoint: "http://otel-collector:4317"
    deploymentEnvironment: "production"
    allowInsecureOtel: false
  auth:
    enabled: "true"
    host: "https://access-manager.example.com"
  idp:
    host: "https://access-manager.example.com"
    declarationEnabled: false
  multiTenant:
    url: "https://tenant-manager.example.com"
    redisHost: "tenant-redis.example.com:6379"
    redisPort: "6379"
    redisTls: "true"
  streaming:
    brokers: "kafka-1:9092,kafka-2:9092"
```

| Field | Default | Description |
|-------|---------|-------------|
| `global.cloud` | `""` | Cloud provider preset (aws/gcp/azure) |
| `global.datastores.postgres.host` | `""` | PostgreSQL host |
| `global.datastores.postgres.port` | `""` | PostgreSQL port |
| `global.datastores.postgres.user` | `""` | PostgreSQL user |
| `global.datastores.postgres.ssl` | `""` | SSL mode (disable/require/verify-ca/verify-full) |
| `global.datastores.redis.host` | `""` | Redis host:port |
| `global.datastores.redis.tls` | `""` | Enable Redis TLS |
| `global.auth.enabled` | `"true"` | Enable Access Manager authentication |
| `global.auth.host` | `""` | Access Manager URL |

### Charter Service Configuration

Core service configuration under the `charter` key.

```yaml
charter:
  name: charter
  description: "Charter, the service of the Lerian accounting module"
  enabled: true
  replicaCount: 2
  revisionHistoryLimit: 10
  image:
    repository: ghcr.io/lerianstudio/charter
    pullPolicy: IfNotPresent
    tag: "1.0.0-beta.6"
  imagePullSecrets:
    - name: ghcr-pull-secret
  podAnnotations: {}
  podSecurityContext: {}
  securityContext:
    runAsGroup: 65532
    runAsUser: 65532
    runAsNonRoot: true
    capabilities:
      drop:
        - ALL
    readOnlyRootFilesystem: true
  service:
    type: ClusterIP
    port: 8080
    annotations: {}
  resources:
    limits:
      cpu: 500m
      memory: 256Mi
    requests:
      cpu: 50m
      memory: 64Mi
  autoscaling:
    enabled: true
    minReplicas: 2
    maxReplicas: 5
    targetCPUUtilizationPercentage: 80
    targetMemoryUtilizationPercentage: 80
```

| Field | Default | Description |
|-------|---------|-------------|
| `charter.enabled` | `true` | Enable the service |
| `charter.replicaCount` | `2` | Number of replicas (ignored when autoscaling enabled) |
| `charter.image.repository` | `ghcr.io/lerianstudio/charter` | Container image repository |
| `charter.image.tag` | `1.0.0-beta.6` | Image tag (defaults to appVersion) |
| `charter.service.port` | `8080` | HTTP API port |
| `charter.autoscaling.enabled` | `true` | Enable horizontal pod autoscaling |
| `charter.autoscaling.minReplicas` | `2` | Minimum replicas |
| `charter.autoscaling.maxReplicas` | `5` | Maximum replicas |

### Datastore Configuration

PostgreSQL and Redis connection settings.

```yaml
charter:
  configmap:
    # PostgreSQL
    POSTGRES_NAME: "charter"
    POSTGRES_MAX_OPEN_CONNS: "25"
    POSTGRES_MAX_IDLE_CONNS: "5"
    POSTGRES_CONN_MAX_LIFETIME_MINS: "30"
    POSTGRES_CONN_MAX_IDLE_TIME_MINS: "5"
    POSTGRES_CONNECT_TIMEOUT_SEC: "10"
    
    # PostgreSQL Replica (optional)
    POSTGRES_REPLICA_HOST: ""
    POSTGRES_REPLICA_PORT: ""
    POSTGRES_REPLICA_USER: ""
    POSTGRES_REPLICA_NAME: ""
    POSTGRES_REPLICA_SSLMODE: ""
    
    # Redis
    REDIS_MASTER_NAME: ""
    REDIS_DB: "0"
    REDIS_PROTOCOL: "3"
    REDIS_CA_CERT: ""
    REDIS_POOL_SIZE: "10"
    REDIS_MIN_IDLE_CONNS: "2"
    REDIS_READ_TIMEOUT: "3"
    REDIS_WRITE_TIMEOUT: "3"
    REDIS_DIAL_TIMEOUT: "5"
    REDIS_POOL_TIMEOUT: "2"
    REDIS_MAX_RETRIES: "3"
    REDIS_MIN_RETRY_BACKOFF: "8"
    REDIS_MAX_RETRY_BACKOFF: "1"
  
  secrets:
    POSTGRES_PASSWORD: ""
    POSTGRES_REPLICA_PASSWORD: ""
    REDIS_PASSWORD: ""
```

### Security Configuration

Authentication, authorization, and network security settings.

```yaml
charter:
  trustedProxies: "10.0.0.0/8"
  configmap:
    CORS_ALLOWED_ORIGINS: "http://localhost:3000"
    CORS_ALLOWED_METHODS: "GET,POST,PUT,PATCH,DELETE,OPTIONS"
    CORS_ALLOWED_HEADERS: "Origin,Content-Type,Accept,Authorization,X-Request-ID"
    CORS_EXPOSE_HEADERS: ""
    CORS_ALLOW_CREDENTIALS: "false"
    SERVER_TLS_CERT_FILE: ""
    SERVER_TLS_KEY_FILE: ""
    TLS_TERMINATED_UPSTREAM: "false"
    ALLOW_INSECURE_TLS: ""
  secrets:
    IDP_M2M_CLIENT_ID: ""
    IDP_M2M_CLIENT_SECRET: ""
```

| Field | Default | Description |
|-------|---------|-------------|
| `charter.trustedProxies` | `""` | CIDR ranges of trusted proxies (required in production) |
| `CORS_ALLOWED_ORIGINS` | `"http://localhost:3000"` | Allowed CORS origins |
| `CORS_ALLOWED_METHODS` | `"GET,POST,PUT,PATCH,DELETE,OPTIONS"` | Allowed HTTP methods |
| `TLS_TERMINATED_UPSTREAM` | `"false"` | Whether TLS is terminated at load balancer |

### New Environment Variables

The following environment variables are introduced in v1.0.0:

| Variable | Default | Description |
|----------|---------|-------------|
| `ENVIRONMENT_NAME` | `"production"` | Deployment environment name |
| `LOG_LEVEL` | `"info"` | Logging level (debug/info/warn/error) |
| `SERVER_ADDRESS` | `":8080"` | HTTP server bind address |
| `HTTP_BODY_LIMIT_BYTES` | `"104857600"` | Max request body size (100MB) |
| `REQUEST_TIMEOUT_SEC` | `"30"` | HTTP request timeout |
| `TRUSTED_PROXIES` | `""` | Trusted proxy CIDRs (required in production) |
| `MIDAZ_LEDGER_URL` | `""` | Midaz ledger base URL (required) |
| `MIDAZ_TRACER_URL` | `""` | Tracer base URL (required) |
| `MULTI_TENANT_ENABLED` | `false` | Enable multi-tenant mode |
| `STREAMING_ENABLED` | `false` | Enable event streaming |
| `OUTBOX_ENABLED` | `"false"` | Enable transactional outbox |
| `RATE_LIMIT_ENABLED` | `"true"` | Enable rate limiting |
| `RATE_LIMIT_MAX` | `"500"` | Max requests per window |
| `RATE_LIMIT_WINDOW_SEC` | `"60"` | Rate limit window duration |
| `CIRCUIT_BREAKER_ENABLED` | `"false"` | Enable circuit breaker |
| `SWAGGER_ENABLED` | `"false"` | Enable Swagger UI |
| `SYSTEMPLANE_ENABLED` | `"false"` | Enable system plane endpoints |
| `DB_METRICS_INTERVAL_SEC` | `"15"` | Database metrics collection interval |
| `IDEMPOTENCY_RETRY_WINDOW_SEC` | `"300"` | Idempotency key retry window |
| `MAX_PAGINATION_LIMIT` | `"100"` | Maximum pagination page size |
| `MAX_PAGINATION_MONTH_DATE_RANGE` | `"3"` | Max month range for date filters |
| `OTEL_RESOURCE_SERVICE_NAME` | `"charter"` | OpenTelemetry service name |
| `OTEL_LIBRARY_NAME` | `"github.com/LerianStudio/charter"` | OpenTelemetry library name |
| `OTEL_TRUST_INBOUND_TRACE_CONTEXT` | `"false"` | Trust incoming trace context |

**PostgreSQL-specific:**

| Variable | Default | Description |
|----------|---------|-------------|
| `POSTGRES_NAME` | `"charter"` | Database name |
| `POSTGRES_MAX_OPEN_CONNS` | `"25"` | Max open connections |
| `POSTGRES_MAX_IDLE_CONNS` | `"5"` | Max idle connections |
| `POSTGRES_CONN_MAX_LIFETIME_MINS` | `"30"` | Connection max lifetime |
| `POSTGRES_CONN_MAX_IDLE_TIME_
