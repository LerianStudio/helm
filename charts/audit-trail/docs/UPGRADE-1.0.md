# Helm Upgrade from v0.x to v1.x

## Topics

- **[Breaking Changes](#breaking-changes)**
  - [Chart is now available](#chart-is-now-available)
  - [Required secrets](#required-secrets)
  - [Image pull secrets](#image-pull-secrets)
  - [Minimum image version](#minimum-image-version)
- **[Features](#features)**
  - [1. Multi-tenant mode support](#1-multi-tenant-mode-support)
  - [2. Bundled datastore options](#2-bundled-datastore-options)
  - [3. Database bootstrap job](#3-database-bootstrap-job)
  - [4. Schema migrations](#4-schema-migrations)
  - [5. Observability and telemetry](#5-observability-and-telemetry)
  - [6. Streaming and outbox patterns](#6-streaming-and-outbox-patterns)
  - [7. Production guards](#7-production-guards)
- **[Deployment Scenarios](#deployment-scenarios)**
  - [Scenario 1: External datastores (default)](#scenario-1-external-datastores-default)
  - [Scenario 2: Bundled PostgreSQL and Valkey](#scenario-2-bundled-postgresql-and-valkey)
  - [Scenario 3: Multi-tenant mode](#scenario-3-multi-tenant-mode)
- **[Configuration Reference](#configuration-reference)**
  - [Top-level configuration](#top-level-configuration)
  - [Global configuration](#global-configuration)
  - [Audit-trail service configuration](#audit-trail-service-configuration)
  - [Migrations configuration](#migrations-configuration)
  - [Bundled datastores](#bundled-datastores)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

---

## Breaking Changes

### Chart is now available

| Setting | v0.0.0 | v1.0.0 |
|---------|--------|--------|
| Chart availability | Does not exist | Published at `oci://ghcr.io/lerianstudio/audit-trail-helm` |

**What changed:** This is the initial release of the audit-trail Helm chart. Version 0.0.0 did not exist as a published chart.

**Why it matters:** Operators can now deploy and manage the audit-trail service using Helm with standardized configuration patterns.

**Migration steps:**

1. This is a new installation, not an upgrade from a previous Helm release
2. If you were running audit-trail without Helm, you must migrate your configuration to the values.yaml format shown in this guide
3. Review all configuration sections below to understand the available options

### Required secrets

| Setting | v0.0.0 | v1.0.0 |
|---------|--------|--------|
| PostgreSQL password | N/A | Required in production mode |
| Image pull secrets | N/A | Required for private registry access |

**What changed:** The chart requires specific secrets to be configured for production deployments.

**Why it matters:** The service refuses to boot in production mode (when `audit-trail.configmap.ENV_NAME` is `"production"`) without a PostgreSQL password. Additionally, the audit-trail images are hosted in a private registry (ghcr.io/lerianstudio), requiring pull secrets.

**Migration steps:**

1. Set the PostgreSQL password in your values:

```yaml
audit-trail:
  secrets:
    POSTGRES_PASSWORD: "your-secure-password"
```

2. Create and configure image pull secrets:

```bash
kubectl create secret docker-registry ghcr-pull-secret \
  --docker-server=ghcr.io \
  --docker-username=your-username \
  --docker-password=your-token \
  --namespace=audit-trail
```

3. Reference the secret in your values:

```yaml
audit-trail:
  imagePullSecrets:
    - name: ghcr-pull-secret
```

> **Important:** The production guard will prevent the service from starting if `POSTGRES_PASSWORD` is empty and `ENV_NAME` is set to `"production"`. For non-production environments, you can set `audit-trail.configmap.ENV_NAME` to a different value, but this is not recommended for production deployments.

### Image pull secrets

**What changed:** The chart does not create image pull secrets automatically. The `audit-trail.imagePullSecrets` field defaults to an empty list.

**Why it matters:** Without valid pull secrets, Kubernetes cannot pull the audit-trail images from ghcr.io, and pods will fail with `ImagePullBackOff`.

**Migration steps:**

See the previous section for creating and configuring image pull secrets. The same secret must be configured for the migrations job:

```yaml
migrations:
  imagePullSecrets:
    - name: ghcr-pull-secret
```

### Minimum image version

| Setting | v0.0.0 | v1.0.0 |
|---------|--------|--------|
| Minimum supported image | N/A | `1.0.0-beta.21` |

**What changed:** The chart enforces a minimum image version of `1.0.0-beta.21` for both the service and migrations.

**Why it matters:** Older images are incompatible with the chart's configuration structure and health check implementation. The chart will fail to render if you specify an older tag.

**Migration steps:**

Ensure your image tags are at least `1.0.0-beta.21`:

```yaml
audit-trail:
  image:
    tag: "1.0.0-beta.21"  # or newer

migrations:
  image:
    tag: "1.0.0-beta.21"  # or newer, defaults to audit-trail.image.tag
```

> **Note:** The `audit-trail.image.tag` defaults to the chart's `appVersion` (`1.0.0-beta.21`), and `migrations.image.tag` defaults to `audit-trail.image.tag`, so you typically don't need to set these explicitly unless you want to use a newer version.

---

## Features

### 1. Multi-tenant mode support

The chart now supports multi-tenant deployments where each client's audit records are stored in separate databases managed by the Tenant Manager service.

**Configuration:**

```yaml
audit-trail:
  configmap:
    MULTI_TENANT_ENABLED: "true"
  secrets:
    MULTI_TENANT_SERVICE_API_KEY: "your-tenant-manager-api-key"
    MULTI_TENANT_REDIS_PASSWORD: "your-tenant-redis-password"

global:
  multiTenant:
    url: "https://tenant-manager.example.com"
    redisHost: "tenant-redis.example.com"
    redisPort: "6379"
    redisTls: "true"
```

| Flag | Default | Description |
|------|---------|-------------|
| `MULTI_TENANT_ENABLED` | `"false"` | Enable multi-tenant mode where records go to client-specific databases |
| `MULTI_TENANT_SERVICE_API_KEY` | `""` | API key for authenticating with the Tenant Manager (required when multi-tenant is enabled) |
| `MULTI_TENANT_REDIS_PASSWORD` | `""` | Password for the tenant events Redis instance |

> **Important:** Multi-tenant mode requires the Tenant Manager service to be deployed and accessible. The `global.multiTenant.url` must use HTTPS, and `redisTls` should be set to `"true"` to prevent passwords from crossing the network in clear text.

### 2. Bundled datastore options

The chart can optionally bundle PostgreSQL and Valkey (Redis-compatible) instances for development or testing environments.

**Default behavior (external datastores):**

```yaml
postgresql:
  enabled: false
  external: true

valkey:
  enabled: false
  external: true
```

**Bundled datastores:**

```yaml
postgresql:
  enabled: true
  external: false
  auth:
    username: "audit-trail"
    database: "audit-trail"
    password: "your-db-password"

valkey:
  enabled: true
  external: false
  auth:
    enabled: true
    password: "your-redis-password"
```

> **Warning:** Bundled datastores are intended for development and testing only. For production deployments, use external, managed database services and set `postgresql.enabled: false` and `valkey.enabled: false`.

### 3. Database bootstrap job

A pre-install hook job can bootstrap an external PostgreSQL instance by creating the `audit-trail` database and role.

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
    auditTrailCredentials:
      password: "audit-trail-password"
```

> **Important:** The bootstrap job only creates a database and role named `"audit-trail"`. If your application uses different names (via `audit-trail.configmap.POSTGRES_NAME` or datastore configuration), the chart will refuse to render. The `auditTrailCredentials.password` must match `audit-trail.secrets.POSTGRES_PASSWORD`.

**Using existing secrets:**

```yaml
global:
  externalPostgresDefinitions:
    enabled: true
    connection:
      host: "postgres.example.com"
      port: "5432"
    postgresAdminLogin:
      useExistingSecret:
        name: "postgres-admin-secret"
      username: "postgres"
    auditTrailCredentials:
      useExistingSecret:
        name: "audit-trail-db-secret"
```

The admin secret must contain `DB_USER_ADMIN` and `DB_ADMIN_PASSWORD` keys. The credentials secret must contain `DB_PASSWORD_AUDIT_TRAIL`.

### 4. Schema migrations

A Helm hook job applies database schema migrations after the Deployment is created.

**Configuration:**

```yaml
migrations:
  enabled: true
  image:
    repository: ghcr.io/lerianstudio/audit-trail-migrations
    tag: ""  # defaults to audit-trail.image.tag
  backoffLimit: 3
  activeDeadlineSeconds: 600
  ttlSecondsAfterFinished: 600
```

| Flag | Default | Description |
|------|---------|-------------|
| `migrations.enabled` | `true` | Render the migrations Job |
| `migrations.image.repository` | `ghcr.io/lerianstudio/audit-trail-migrations` | Migrations runner image (must not be the service image) |
| `migrations.image.tag` | `audit-trail.image.tag` | Image tag, defaults to match the service version |
| `migrations.backoffLimit` | `3` | Number of retries before marking the job as failed |
| `migrations.activeDeadlineSeconds` | `600` | Maximum time the job can run before being terminated |
| `migrations.ttlSecondsAfterFinished` | `600` | Time to keep the job after completion before cleanup |

> **Note:** The migrations job runs as a Helm hook with `pre-install` and `pre-upgrade` annotations. It waits for the Deployment to exist before applying migrations. The job uses a separate migrations image that contains the `migrate` binary, not the service image.

**Override connection settings:**

```yaml
migrations:
  postgres:
    host: "postgres-primary.example.com"
    port: "5432"
    user: "audit-trail"
    database: "audit-trail"
    sslMode: "require"
    passwordSecret:
      name: "custom-secret"
      key: "DB_PASSWORD"
```

### 5. Observability and telemetry

The chart integrates with OpenTelemetry for distributed tracing and metrics.

**Configuration:**

```yaml
audit-trail:
  otel:
    enabled: true

global:
  observability:
    enabled: "true"
    otlpEndpoint: "http://otel-collector:4317"
    deploymentEnvironment: "production"
    allowInsecureOtel: ""  # leave empty to require TLS
```

| Flag | Default | Description |
|------|---------|-------------|
| `audit-trail.otel.enabled` | `false` | Enable OpenTelemetry instrumentation |
| `global.observability.enabled` | `""` | Global toggle for observability features |
| `global.observability.otlpEndpoint` | `""` | OTLP collector endpoint (defaults to node-local collector at `$(HOST_IP):4317`) |
| `global.observability.deploymentEnvironment` | `""` | Environment label for telemetry data |
| `global.observability.allowInsecureOtel` | `""` | Allow plaintext OTLP (leave empty to require TLS) |

> **Warning:** The `ALLOW_INSECURE_OTEL` variable refuses plaintext connections by default. Only set it to a non-empty value (the reason for allowing insecure connections) in development environments.

### 6. Streaming and outbox patterns

The chart supports Kafka-based event streaming for both consuming audit events from other products and producing events about audit trail access.

**Consumer configuration (ingest audit events):**

```yaml
audit-trail:
  configmap:
    AUDIT_CONSUMER_ENABLED: "true"
    AUDIT_CONSUMER_SOURCES: "product-a,product-b"  # empty admits any product

global:
  streaming:
    brokers: "kafka-1:9092,kafka-2:9092"
    tlsEnabled: "true"
    saslMechanism: "SCRAM-SHA-512"
    saslUsername: "audit-trail-consumer"
  
audit-trail:
  secrets:
    STREAMING_SASL_PASSWORD: "consumer-password"
    STREAMING_TLS_CA_CERT: "base64-encoded-ca-cert"
```

**Producer configuration (publish access events):**

```yaml
audit-trail:
  configmap:
    STREAMING_ENABLED: "true"
    OUTBOX_ENABLED: "true"

global:
  streaming:
    brokers: "kafka-1:9092,kafka-2:9092"
    tlsEnabled: "true"
    saslMechanism: "SCRAM-SHA-512"
    saslUsername: "audit-trail-producer"

audit-trail:
  secrets:
    STREAMING_SASL_PASSWORD: "producer-password"
```

| Flag | Default | Description |
|------|---------|-------------|
| `AUDIT_CONSUMER_ENABLED` | `"true"` | Enable ingestion of audit events from Kafka |
| `AUDIT_CONSUMER_SOURCES` | `""` | Comma-separated list of allowed product names (empty admits all) |
| `STREAMING_ENABLED` | `"false"` | Enable publishing of audit trail access events |
| `OUTBOX_ENABLED` | `"false"` | Enable transactional outbox pattern for event publishing |
| `STREAMING_SASL_PASSWORD` | `""` | Kafka SASL password (required when a SASL mechanism is set) |
| `STREAMING_TLS_CA_CERT` | `""` | Base64-encoded PEM of the CA certificate for Kafka TLS |

> **Important:** Both `STREAMING_ENABLED` and `OUTBOX_ENABLED` must be set to the same value (`"true"` or `"false"`). The streaming configuration is only read when the consumer or producer is enabled.

### 7. Production guards

The chart implements several production safety checks that refuse to boot the service in unsafe configurations.

**Configuration:**

```yaml
audit-trail:
  configmap:
    ENV_NAME: "production"
    DEPLOYMENT_MODE: "saas"
    TRUSTED_PROXIES: "10.0.0.0/8,172.16.0.0/12"
```

| Flag | Default | Description |
|------|---------|-------------|
| `ENV_NAME` | `"production"` | Environment name; triggers production guards when set to `"production"` |
| `DEPLOYMENT_MODE` | `""` | Set to `"saas"` to refuse connections without TLS |
| `TRUSTED_PROXIES` | `""` | CIDRs of proxies for client IP forwarding (max /8) |

**Production guards enforce:**

1. **PostgreSQL password required:** The service refuses to start if `POSTGRES_PASSWORD` is empty and `ENV_NAME` is `"production"`
2. **TLS enforcement:** When `DEPLOYMENT_MODE` is `"saas"`, the service refuses plaintext database and Redis connections
3. **Multi-tenant security:** In multi-tenant mode with production settings, the service refuses to boot without proper TLS configuration for tenant Redis

> **Note:** The `ENV_NAME` variable alone does not enable production guards; it must be set to exactly `"production"`. The `DEPLOYMENT_MODE` check is independent and applies whenever it is set to `"saas"`.

---

## Deployment Scenarios

### Scenario 1: External datastores (default)

This is the recommended production configuration using pre-provisioned PostgreSQL and Redis instances.

**values.yaml:**

```yaml
audit-trail:
  enabled: true
  replicaCount: 2
  
  image:
    repository: ghcr.io/lerianstudio/audit-trail
    tag: "1.0.0-beta.21"
  
  imagePullSecrets:
    - name: ghcr-pull-secret
  
  configmap:
    ENV_NAME: "production"
    DEPLOYMENT_MODE: "saas"
    POSTGRES_NAME: "audit-trail"
    POSTGRES_MAX_OPEN_CONNS: "25"
    AUDIT_CONSUMER_ENABLED: "true"
  
  secrets:
    POSTGRES_PASSWORD: "your-secure-db-password"
    REDIS_PASSWORD: "your-secure-redis-password"
  
  ingress:
    enabled: true
    className: "nginx"
    hosts:
      - host: "audit-trail.example.com"
        paths:
          - path: /v1
            pathType: Prefix
    tls:
      - secretName: audit-trail-tls
        hosts:
          - audit-trail.example.com

global:
  datastores:
    postgres:
      host: "postgres.example.com"
      port: "5432"
      user: "audit-trail"
      ssl: "require"
    redis:
      host: "redis.example.com:6379"
      tls: "true"
  
  auth:
    enabled: "true"
    host: "https://access-manager.example.com"

postgresql:
  enabled: false
  external: true

valkey:
  enabled: false
  external: true

migrations:
  enabled: true
  imagePullSecrets:
    - name: ghcr-pull-secret
```

### Scenario 2: Bundled PostgreSQL and Valkey

For development or testing environments, you can bundle the datastores with the chart.

**values.yaml:**

```yaml
audit-trail:
  enabled: true
  replicaCount: 1
  
  imagePullSecrets:
    - name: ghcr-pull-secret
  
  configmap:
    ENV_NAME: "development"
    AUDIT_CONSUMER_ENABLED: "true"
  
  secrets:
    POSTGRES_PASSWORD: ""  # reads from postgresql subchart secret
    REDIS_PASSWORD: ""     # reads from valkey subchart secret

postgresql:
  enabled: true
  external: false
  auth:
    username: "audit-trail"
    database: "audit-trail"
    password: "dev-db-password"

valkey:
  enabled: true
  external: false
  auth:
    enabled: true
    password: "dev-redis-password"

migrations:
  enabled: true
  imagePullSecrets:
    - name: ghcr-pull-secret
```

> **Warning:** This configuration is not suitable for production. The bundled datastores do not provide high availability, backup, or production-grade performance.

### Scenario 3: Multi-tenant mode

Deploy audit-trail in multi-tenant mode where each client's data is isolated in separate databases.

**values.yaml:**

```yaml
audit-trail:
  enabled: true
  replicaCount: 3
  
  imagePullSecrets:
    - name: ghcr-pull-secret
  
  configmap:
    ENV_NAME: "production"
    DEPLOYMENT_MODE: "saas"
    MULTI_TENANT_ENABLED: "true"
    POSTGRES_MAX_OPEN_CONNS: "10"  # per-client pool, lower in multi-tenant
    AUDIT_CONSUMER_ENABLED: "true"
  
  secrets:
    POSTGRES_PASSWORD: "your-secure-db-password"
    REDIS_PASSWORD: "your-secure-redis-password"
    MULTI_TENANT_SERVICE_API_KEY: "tenant-manager-api-key"
    MULTI_TENANT_REDIS_PASSWORD: "tenant-redis-password"

global:
  datastores:
    postgres:
      host: "postgres.example.com"
      port: "5432"
      user: "audit-trail"
      ssl: "require"
    redis:
      host: "redis.example.com:6379"
      tls: "true"
  
  multiTenant:
    url: "https://tenant-manager.example.com"
    redisHost: "tenant-redis.example.com"
    redisPort: "6379"
    redisTls: "true"
  
  auth:
    enabled: "true"
    host: "https://access-manager.example.com"

postgresql:
  enabled: false
  external: true

valkey:
  enabled: false
  external: true

migrations:
  enabled: true
  imagePullSecrets:
    - name: ghcr-pull-secret
```

> **Important:** In multi-tenant mode, lower the `POSTGRES_MAX_OPEN_CONNS` value since the service maintains a connection pool per client database per replica. The default of `25` is appropriate for single-tenant deployments.

---

## Configuration Reference

### Top-level configuration

```yaml
# Override the chart name (defaults to "audit-trail")
nameOverride: "audit-trail"

# Override the full resource name
fullnameOverride: ""

# Override the namespace (defaults to Release.Namespace)
namespaceOverride: "audit-trail"

# Extra labels added to all resources (never added to selectors)
commonLabels:
  environment: production
  team: platform
```

| Flag | Default | Description |
|------|---------|-------------|
| `nameOverride` | `"audit-trail"` | Override the chart name used in resource names |
| `fullnameOverride` | `""` | Override the full resource name (takes precedence over nameOverride) |
| `namespaceOverride` | `""` | Override the namespace for all resources |
| `commonLabels` | `{}` | Extra labels added to all resource metadata |

### Global configuration

The `global` section provides environment-wide configuration that can be shared across multiple charts in a Lerian deployment.

```yaml
global:
  # Managed cloud topology preset
  cloud: ""  # aws | gcp | azure | "" (unset = on-premises)
  
  # Datastore connection defaults
  datastores:
    postgres:
      host: "postgres.example.com"
      port: "5432"
      user: "audit-trail"
      ssl: "require"
    redis:
      host: "redis.example.com:6379"
      tls: "true"
  
  # Observability configuration
  observability:
    enabled: "true"
    otlpEndpoint: "http://otel-collector:4317"
    deploymentEnvironment: "production"
    allowInsecureOtel: ""
  
  # Access Manager authentication
  auth:
    enabled: "true"
    host: "https://access-manager.example.com"
  
  # Multi-tenant infrastructure
  multiTenant:
    url: "https://tenant-manager.example.com"
    redisHost: "tenant-redis.example.com"
    redisPort: "6379"
    redisTls: "true"
  
  # Kafka broker configuration
  streaming:
    brokers: "kafka-1:9092,kafka-2:9092"
    tlsEnabled: "true"
    saslMechanism: "SCRAM-SHA-512"
    saslUsername: "audit-trail"
  
  # External PostgreSQL bootstrap
  externalPostgresDefinitions:
    enabled: false
    connection:
      host: ""
      port: "5432"
    postgresAdminLogin:
      useExistingSecret:
        name: ""
      username: "postgres"
      password: ""
    auditTrailCredentials:
      useExistingSecret:
        name: ""
      password: ""
```

| Flag | Default | Description |
|------|---------|-------------|
| `global.cloud` | `""` | Cloud provider preset (aws, gcp, azure, or empty for on-premises) |
| `global.datastores` | `{}` | Shared datastore connection settings |
| `global.observability` | `{}` | Shared observability configuration |
| `global.auth.enabled` | `"true"` | Enable Access Manager authentication (turn off only in development) |
| `global.auth.host` | `""` | Access Manager service URL |
| `global.multiTenant` | `{}` | Multi-tenant infrastructure settings |
| `global.streaming` | `{}` | Kafka broker configuration |
| `global.externalPostgresDefinitions.enabled` | `false` | Enable database bootstrap job |

> **Warning:** Setting `global.auth.enabled` to `"false"` disables authentication, making every route open. In multi-tenant mode, an unsigned token can access any client's records. Only disable authentication in development environments.

### Audit-trail service configuration

```yaml
audit-trail:
  name: audit-trail
  enabled: true
  replicaCount: 2
  
  # Health check and graceful shutdown
  health:
    drainSeconds: 15
    shutdownSeconds: 30
  
  revisionHistoryLimit: 10
  
  # Container image
  image:
    repository: ghcr.io/lerianstudio/audit-trail
    pullPolicy: IfNotPresent
    tag: "1.0.0-beta.21"
  
  imagePullSecrets:
    - name: ghcr-pull-secret
  
  # Pod configuration
  podAnnotations: {}
  podSecurityContext: {}
  
  securityContext:
    runAsGroup: 65532
    runAsUser: 65532
    runAsNonRoot: true
    allowPrivilegeEscalation: false
    seccompProfile:
      type: RuntimeDefault
    capabilities:
      drop:
        - ALL
    readOnlyRootFilesystem: true
  
  # Pod disruption budget
  pdb:
    enabled: true
    annotations: {}
  
  # Service
  service:
    type: ClusterIP
    port: 8080
    annotations: {}
  
  # Ingress
  ingress:
    enabled: false
    className: "nginx"
    annotations: {}
    hosts:
      - host: "audit-trail.example.com"
        paths:
          - path: /v1
            pathType: Prefix
    tls: []
  
  # Resources
  resources:
    limits:
      cpu: 500m
      memory: 256Mi
    requests:
      cpu: 50m
      memory: 64Mi
  
  nodeSelector: {}
  tolerations: {}
  affinity: {}
  
  # OpenTelemetry
  otel:
    enabled: false
  
  # Non-secret environment variables
  configmap:
    ENV_NAME: "production"
    DEPLOYMENT_MODE: ""
    TRUSTED_PROXIES: ""
    MULTI_TENANT_ENABLED: "false"
    AUDIT_CONSUMER_ENABLED: "true"
    AUDIT_CONSUMER_SOURCES: ""
    STREAMING_ENABLED: "false"
    OUTBOX_ENABLED: "false"
    POSTGRES_NAME: "audit-trail"
    POSTGRES_MAX_OPEN_CONNS: "25"
    SYSTEMPLANE_ENABLED: "false"
  
  # Secrets
  secrets:
    POSTGRES_PASSWORD: ""
    REDIS_PASSWORD: ""
    STREAMING_SASL_PASSWORD: ""
    STREAMING_TLS_CA_CERT: ""
    MULTI_TENANT_SERVICE_API_KEY: ""
    MULTI_TENANT_REDIS_PASSWORD: ""
  
  # Use existing secret instead of creating one
  useExistingSecret: false
  existingSecretName: ""
  
  # Service account
  serviceAccount:
    create: true
    annotations: {}
    name: ""
```

| Flag | Default | Description |
|------|---------|-------------|
| `audit-trail.enabled` | `true` | Enable or disable the service |
| `audit-trail.replicaCount` | `2` | Number of pod replicas |
| `audit-trail.health.drainSeconds` | `15` | Seconds to drain connections after SIGTERM |
| `audit-trail.health.shutdownSeconds` | `30` | Seconds for graceful shutdown after drain |
| `audit-trail.service.port` | `8080` | API port (also serves /health, /readyz, /metrics) |
| `audit-trail.useExistingSecret` | `false` | Use an existing secret instead of creating one |
| `audit-trail.existingSecretName` | `""` | Name of the existing secret to use |

> **Note:** The `health.drainSeconds` and `health.shutdownSeconds` values determine the pod's `terminationGracePeriodSeconds`, which is calculated as `drainSeconds + shutdownSeconds + 10`.

**Environment variables in configmap:**

The `audit-trail.configmap` section accepts any environment variable the service reads. The chart provides defaults for common variables, but you can add any additional variables:

```yaml
audit-trail:
  configmap:
    # Chart defaults
    ENV_NAME: "production"
    AUDIT_CONSUMER_ENABLED: "true"
    
    # Custom variables
    LOG_LEVEL: "info"
    CUSTOM_FEATURE_FLAG: "enabled"
```

> **Important:** Connection endpoints (`POSTGRES_HOST`, `POSTGRES_PORT`, `POSTGRES_USER`, `POSTGRES_SSLMODE`, `REDIS_HOST`, `REDIS_TLS`) resolve from `global.datastores` unless explicitly set in the configmap. A key set in the configmap overrides the global value and chart defaults.

**SYSTEMPLANE_ENABLED flag:**

```yaml
audit-trail:
  configmap:
    SYSTEMPLANE_ENABLED: "false"
```

> **Warning:** Only set `SYSTEMPLANE_ENABLED` to `"true"` after the database schema exists. The systemplane table is created by migration `000003`, and the migrations job runs after the pods are ready. Setting this to `"true"` before migrations complete will cause the service to fail health checks.

### Migrations configuration

```yaml
migrations:
  enabled: true
  
  image:
    repository: ghcr.io/lerianstudio/audit-trail-migrations
    tag: ""  # defaults to audit-trail.image.tag
    pullPolicy: IfNotPresent
  
  imagePullSecrets:
    - name: ghcr-pull-secret
  
  annotations: {}
  
  waitImage: busybox:1.37
  
  # Override connection settings
  postgres:
    host: ""
    port: ""
    user: ""
    database: ""
    sslMode: ""
    passwordSecret:
      name: ""
      key: POSTGRES_PASSWORD
  
  backoffLimit: 3
  activeDeadlineSeconds: 600
  ttlSecondsAfterFinished: 600
  
  resources:
    requests:
      cpu: 50m
      memory: 64Mi
    limits:
      memory: 256Mi
```

| Flag | Default | Description |
|------|---------|-------------|
| `migrations.enabled` | `true` | Render the migrations Job |
| `migrations.image.repository` | `gh
