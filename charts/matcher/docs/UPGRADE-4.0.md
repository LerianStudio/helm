# Helm Upgrade from v3.x to v4.x

## Topics

- **[Breaking Changes](#breaking-changes)**
  - [Minimum Kubernetes version](#minimum-kubernetes-version)
  - [Chart type and dependencies](#chart-type-and-dependencies)
  - [Health preset replaces manual probe configuration](#health-preset-replaces-manual-probe-configuration)
  - [PodDisruptionBudget and deployment strategy](#poddisruptionbudget-and-deployment-strategy)
  - [RabbitMQ connection security](#rabbitmq-connection-security)
  - [Multi-tenancy configuration](#multi-tenancy-configuration)
  - [PostgreSQL migrations path removed](#postgresql-migrations-path-removed)
  - [Redis protocol version removed](#redis-protocol-version-removed)
  - [Authentication configuration](#authentication-configuration)
  - [Swagger configuration](#swagger-configuration)
  - [Object storage endpoint](#object-storage-endpoint)
  - [Archival storage prefix removed](#archival-storage-prefix-removed)
  - [Systemplane secret master key renamed](#systemplane-secret-master-key-renamed)
  - [Tolerations type change](#tolerations-type-change)
  - [Image tags and digest pinning](#image-tags-and-digest-pinning)
  - [PostgreSQL replica password source](#postgresql-replica-password-source)
  - [RabbitMQ host derivation](#rabbitmq-host-derivation)
  - [PostgreSQL bootstrap privilege change](#postgresql-bootstrap-privilege-change)
- **[New Features](#new-features)**
  - [1. Detached migrations](#1-detached-migrations)
  - [2. License file support](#2-license-file-support)
  - [3. Deployment mode configuration](#3-deployment-mode-configuration)
  - [4. Go memory limit](#4-go-memory-limit)
  - [5. Public base URL configuration](#5-public-base-url-configuration)
  - [6. Actor PII encryption](#6-actor-pii-encryption)
  - [7. Streaming integration](#7-streaming-integration)
  - [8. Permission declaration](#8-permission-declaration)
  - [9. RabbitMQ TLS CA bundle](#9-rabbitmq-tls-ca-bundle)
- **[Configuration Reference](#configuration-reference)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Breaking Changes

### Minimum Kubernetes version

**Before (v3.0.0):**
No explicit Kubernetes version requirement.

**After (v4.0.0):**
```yaml
kubeVersion: ">=1.27.0-0"
```

> **Warning:** Chart v4.0.0 requires Kubernetes 1.27 or later because the health preset's PodDisruptionBudget uses `unhealthyPodEvictionPolicy`, which is only available from Kubernetes 1.27.

**Migration:**
Ensure your cluster is running Kubernetes 1.27 or later before upgrading.

### Chart type and dependencies

| Setting | v3.0.0 | v4.0.0 |
|---------|--------|--------|
| `annotations.lerian.studio/chart-type` | `single-service` | `multi-component` |
| Dependencies | valkey, postgresql | lerian-common-helm (2.7.0), valkey, postgresql |

**After (v4.0.0):**
```yaml
dependencies:
  - name: lerian-common-helm
    version: "2.7.0"
    repository: "oci://ghcr.io/lerianstudio"
  - name: valkey
    version: "2.4.7"
    repository: "oci://registry-1.docker.io/bitnamicharts"
```

The chart now includes the `lerian-common-helm` library chart as a dependency, which provides shared templates for health presets, probes, and other common patterns.

**Migration:**
No operator action required. The dependency is automatically pulled during `helm upgrade`.

### Health preset replaces manual probe configuration

**Before (v3.0.0):**
```yaml
matcher:
  readinessProbe: {}
  livenessProbe: {}
```

**After (v4.0.0):**
```yaml
matcher:
  health:
    stack: go
```

| Setting | v3.0.0 | v4.0.0 |
|---------|--------|--------|
| `matcher.readinessProbe` | Operator-defined | Removed (owned by health preset) |
| `matcher.livenessProbe` | Operator-defined | Removed (owned by health preset) |
| `matcher.health.stack` | N/A | `go` (required) |

The health preset owns probes, grace periods, drain seconds, rollout strategy, and PodDisruptionBudget. Operators can tune only `drainSeconds` (default 15) and `shutdownSeconds` (default 30); grace period is calculated as `drain + shutdown + 10`.

> **Warning:** If you have custom `readinessProbe` or `livenessProbe` configurations in your values.yaml, remove them. The health preset will fail the render if these fields are present.

**Migration:**

1. Remove any custom `matcher.readinessProbe` and `matcher.livenessProbe` overrides from your values.yaml.
2. If you need to adjust drain or shutdown timing, set:

```yaml
matcher:
  health:
    stack: go
    drainSeconds: 20
    shutdownSeconds: 40
```

### PodDisruptionBudget and deployment strategy

**Before (v3.0.0):**
```yaml
matcher:
  pdb:
    enabled: true
    minAvailable: 1
    maxUnavailable: 1
    annotations: {}
  deploymentUpdate:
    type: RollingUpdate
    maxSurge: 100%
    maxUnavailable: 0
```

**After (v4.0.0):**
```yaml
matcher:
  pdb:
    annotations: {}
  # deploymentUpdate removed (owned by health preset)
```

| Setting | v3.0.0 | v4.0.0 |
|---------|--------|--------|
| `matcher.pdb.enabled` | Operator-controlled | Removed (owned by health preset) |
| `matcher.pdb.minAvailable` | Operator-controlled | Removed (owned by health preset) |
| `matcher.pdb.maxUnavailable` | Operator-controlled | Removed (owned by health preset) |
| `matcher.deploymentUpdate` | Operator-controlled | Removed (owned by health preset) |

> **Warning:** The health preset now controls PDB and deployment strategy. Any custom `matcher.pdb.enabled`, `matcher.pdb.minAvailable`, `matcher.pdb.maxUnavailable`, or `matcher.deploymentUpdate` settings will cause the render to fail.

**Migration:**

1. Remove `matcher.pdb.enabled`, `matcher.pdb.minAvailable`, `matcher.pdb.maxUnavailable` from your values.yaml.
2. Remove the entire `matcher.deploymentUpdate` block from your values.yaml.
3. Keep `matcher.pdb.annotations` if you have custom annotations.

### RabbitMQ connection security

**Before (v3.0.0):**
```yaml
global:
  externalRabbitmqDefinitions:
    connection:
      protocol: "http"
      host: "matcher-rabbitmq"
      port: "15672"
      portAmqp: "5672"
```

**After (v4.0.0):**
```yaml
global:
  externalRabbitmqDefinitions:
    connection:
      protocol: "https"
      allowInsecureHttp: false
      host: "matcher-rabbitmq"
      port: "15672"
      portAmqp: "5672"
      caBundle: ""
```

| Setting | v3.0.0 | v4.0.0 |
|---------|--------|--------|
| `global.externalRabbitmqDefinitions.connection.protocol` | `http` | `https` (required) |
| `global.externalRabbitmqDefinitions.connection.allowInsecureHttp` | N/A | `false` (explicit opt-in for HTTP) |
| `global.externalRabbitmqDefinitions.connection.caBundle` | N/A | `""` (optional PEM CA bundle) |

> **Warning:** The RabbitMQ bootstrap Job sends administrator credentials with every management API request. Chart v4.0.0 refuses to render if `protocol` is `http` unless `allowInsecureHttp` is explicitly set to `true`. This is only recommended for isolated/dev environments.

**Migration:**

#### Option 1: Use HTTPS (recommended)

1. Ensure your RabbitMQ management API is accessible over HTTPS.
2. Update your values.yaml:

```yaml
global:
  externalRabbitmqDefinitions:
    connection:
      protocol: "https"
```

3. If using a private CA, provide the CA bundle:

```yaml
global:
  externalRabbitmqDefinitions:
    connection:
      protocol: "https"
      caBundle: |
        -----BEGIN CERTIFICATE-----
        MIIDXTCCAkWgAwIBAgIJAKZ...
        -----END CERTIFICATE-----
```

#### Option 2: Explicitly allow HTTP (not recommended)

Only for isolated/dev environments:

```yaml
global:
  externalRabbitmqDefinitions:
    connection:
      protocol: "http"
      allowInsecureHttp: true
```

### Multi-tenancy configuration

**Before (v3.0.0):**
```yaml
matcher:
  configmap:
    MULTI_TENANT_ENABLED: "false"
    MULTI_TENANT_URL: ""
    MULTI_TENANT_ENVIRONMENT: ""
    MULTI_TENANT_MAX_TENANT_POOLS: "100"
    MULTI_TENANT_IDLE_TIMEOUT_SEC: "300"
    MULTI_TENANT_CIRCUIT_BREAKER_THRESHOLD: "5"
    MULTI_TENANT_CIRCUIT_BREAKER_TIMEOUT_SEC: "30"
```

**After (v4.0.0):**
```yaml
matcher:
  configmap:
    MULTI_TENANT_ENABLED: "false"
    # Multi-tenant settings are only emitted when MULTI_TENANT_ENABLED="true"
```

| Setting | v3.0.0 | v4.0.0 |
|---------|--------|--------|
| Multi-tenant environment variables | Always present in ConfigMap | Only emitted when `MULTI_TENANT_ENABLED="true"` |

The multi-tenant configuration variables (`MULTI_TENANT_URL`, `MULTI_TENANT_ENVIRONMENT`, `MULTI_TENANT_MAX_TENANT_POOLS`, `MULTI_TENANT_IDLE_TIMEOUT_SEC`, `MULTI_TENANT_CIRCUIT_BREAKER_THRESHOLD`, `MULTI_TENANT_CIRCUIT_BREAKER_TIMEOUT_SEC`) are now conditionally rendered. When `MULTI_TENANT_ENABLED` is `"false"`, these variables are not added to the ConfigMap.

**Migration:**

If you are using multi-tenancy (`MULTI_TENANT_ENABLED="true"`), ensure all required multi-tenant variables are set:

```yaml
matcher:
  configmap:
    MULTI_TENANT_ENABLED: "true"
  extraEnvVars:
    MULTI_TENANT_URL: "https://tenant-manager.example.com"
    MULTI_TENANT_ENVIRONMENT: "production"
    MULTI_TENANT_MAX_TENANT_POOLS: "100"
    MULTI_TENANT_IDLE_TIMEOUT_SEC: "300"
    MULTI_TENANT_CIRCUIT_BREAKER_THRESHOLD: "5"
    MULTI_TENANT_CIRCUIT_BREAKER_TIMEOUT_SEC: "30"
```

If multi-tenancy is disabled, no action is required.

### PostgreSQL migrations path removed

**Before (v3.0.0):**
```yaml
matcher:
  configmap:
    MIGRATIONS_PATH: "migrations"
```

**After (v4.0.0):**
The `MIGRATIONS_PATH` environment variable has been removed from the ConfigMap.

**Migration:**
Remove `MIGRATIONS_PATH` from your values.yaml if present. The application now uses a hardcoded migrations path or the detached migrations Job (see [New Features](#1-detached-migrations)).

### Redis protocol version removed

**Before (v3.0.0):**
```yaml
matcher:
  configmap:
    REDIS_PROTOCOL: "3"
```

**After (v4.0.0):**
The `REDIS_PROTOCOL` environment variable has been removed from the ConfigMap.

**Migration:**
Remove `REDIS_PROTOCOL` from your values.yaml if present. The application now auto-negotiates the Redis protocol version.

### Authentication configuration

**Before (v3.0.0):**
```yaml
matcher:
  configmap:
    AUTH_ENABLED: "false"
    AUTH_SERVICE_ADDRESS: "http://plugin-access-manager-auth.midaz-plugins.svc.cluster.local.:4000"
  secrets:
    AUTH_JWT_SECRET: ""
```

**After (v4.0.0):**
```yaml
matcher:
  configmap:
    PLUGIN_AUTH_ENABLED: ""
    PLUGIN_AUTH_ADDRESS: ""
```

| Setting | v3.0.0 | v4.0.0 |
|---------|--------|--------|
| `matcher.configmap.AUTH_ENABLED` | `"false"` | Removed (replaced by `PLUGIN_AUTH_ENABLED`) |
| `matcher.configmap.AUTH_SERVICE_ADDRESS` | Hardcoded URL | Removed (replaced by `PLUGIN_AUTH_ADDRESS`) |
| `matcher.secrets.AUTH_JWT_SECRET` | Operator-provided | Removed |
| `matcher.configmap.PLUGIN_AUTH_ENABLED` | N/A | `""` (effective default `"false"`) |
| `matcher.configmap.PLUGIN_AUTH_ADDRESS` | N/A | `""` (effective default: in-cluster plugin-access-manager URL) |

Authentication is now delegated to plugin-auth in app v4. The new canonical knobs are `PLUGIN_AUTH_ENABLED` and `PLUGIN_AUTH_ADDRESS`. Leave empty to take the default; the ConfigMap template resolves empty values to legacy `AUTH_ENABLED` / `AUTH_SERVICE_ADDRESS` (fallback for migration) or hard defaults.

**Migration:**

#### Option 1: Keep existing authentication disabled

No action required. The effective default is `PLUGIN_AUTH_ENABLED="false"`.

#### Option 2: Enable plugin-auth

```yaml
matcher:
  configmap:
    PLUGIN_AUTH_ENABLED: "true"
    PLUGIN_AUTH_ADDRESS: "http://plugin-access-manager-auth.midaz-plugins.svc.cluster.local.:4000"
```

Remove `AUTH_ENABLED`, `AUTH_SERVICE_ADDRESS`, and `AUTH_JWT_SECRET` from your values.yaml.

### Swagger configuration

**Before (v3.0.0):**
```yaml
matcher:
  configmap:
    SWAGGER_ENABLED: "false"
    SWAGGER_HOST: ""
    SWAGGER_SCHEMES: "https"
```

**After (v4.0.0):**
```yaml
matcher:
  configmap:
    SWAGGER_ENABLED: "false"
```

| Setting | v3.0.0 | v4.0.0 |
|---------|--------|--------|
| `matcher.configmap.SWAGGER_HOST` | Operator-provided | Removed |
| `matcher.configmap.SWAGGER_SCHEMES` | `"https"` | Removed |

**Migration:**
Remove `SWAGGER_HOST` and `SWAGGER_SCHEMES` from your values.yaml. The application now derives these from the new `PUBLIC_BASE_HOST` and `PUBLIC_BASE_SCHEMES` settings (see [New Features](#5-public-base-url-configuration)).

### Object storage endpoint

**Before (v3.0.0):**
```yaml
matcher:
  configmap:
    OBJECT_STORAGE_ENDPOINT: "http://matcher-seaweedfs.matcher.svc.cluster.local.:8333"
```

**After (v4.0.0):**
```yaml
matcher:
  configmap:
    OBJECT_STORAGE_ENDPOINT: ""
```

| Setting | v3.0.0 | v4.0.0 |
|---------|--------|--------|
| `matcher.configmap.OBJECT_STORAGE_ENDPOINT` | Hardcoded namespace | `""` (derives namespace-aware default) |

The default value is now empty and derives a namespace-aware endpoint (`matcher-seaweedfs` in the release namespace).

**Migration:**

#### Option 1: Use the derived default

Remove `OBJECT_STORAGE_ENDPOINT` from your values.yaml or set it to empty:

```yaml
matcher:
  configmap:
    OBJECT_STORAGE_ENDPOINT: ""
```

#### Option 2: Use a custom endpoint

Set the full endpoint URL:

```yaml
matcher:
  configmap:
    OBJECT_STORAGE_ENDPOINT: "http://my-s3.example.com:9000"
```

### Archival storage prefix removed

**Before (v3.0.0):**
```yaml
matcher:
  configmap:
    # ARCHIVAL_STORAGE_PREFIX: "archives/audit-logs"
```

**After (v4.0.0):**
The `ARCHIVAL_STORAGE_PREFIX` environment variable has been removed.

**Migration:**
Remove `ARCHIVAL_STORAGE_PREFIX` from your values.yaml if present. The application now uses a hardcoded or derived prefix.

### Systemplane secret master key renamed

**Before (v3.0.0):**
```yaml
matcher:
  secrets:
    SYSTEMPLANE_SECRET_MASTER_KEY: ""
```

**After (v4.0.0):**
```yaml
matcher:
  secrets:
    APP_ENC_KEY: ""
```

| Setting | v3.0.0 | v4.0.0 |
|---------|--------|--------|
| `matcher.secrets.SYSTEMPLANE_SECRET_MASTER_KEY` | Engine credential master key | Removed (renamed to `APP_ENC_KEY`) |
| `matcher.secrets.APP_ENC_KEY` | N/A | Engine credential master key (base64 32-byte, required in production) |

> **Important:** `APP_ENC_KEY` is REQUIRED in production. Generate with: `openssl rand -base64 32 | tr -d '\n'`

**Migration:**

1. Generate a new master key or migrate your existing `SYSTEMPLANE_SECRET_MASTER_KEY`:

```bash
openssl rand -base64 32 | tr -d '\n'
```

2. Update your values.yaml:

```yaml
matcher:
  secrets:
    APP_ENC_KEY: "your-base64-encoded-32-byte-key"
```

3. Remove `SYSTEMPLANE_SECRET_MASTER_KEY` from your values.yaml.

> **Warning:** If you are rotating the key, ensure you have a migration plan for existing encrypted data.

### Tolerations type change

**Before (v3.0.0):**
```yaml
matcher:
  tolerations: {}
```

**After (v4.0.0):**
```yaml
matcher:
  tolerations: []
```

| Setting | v3.0.0 | v4.0.0 |
|---------|--------|--------|
| `matcher.tolerations` | Object (`{}`) | Array (`[]`) |

**Migration:**

If you have custom tolerations, change from object to array format:

**Before:**
```yaml
matcher:
  tolerations:
    key: "node-role"
    operator: "Equal"
    value: "worker"
    effect: "NoSchedule"
```

**After:**
```yaml
matcher:
  tolerations:
    - key: "node-role"
      operator: "Equal"
      value: "worker"
      effect: "NoSchedule"
```

### Image tags and digest pinning

**Before (v3.0.0):**
```yaml
matcher:
  image:
    tag: "1.0.0"

valkey:
  image:
    tag: "latest"

postgresql:
  image:
    tag: "latest"
```

**After (v4.0.0):**
```yaml
matcher:
  image:
    tag: "6.1.0"

valkey:
  image:
    tag: ""
    digest: "sha256:5d43ca8bb57aa263ef78d1684dbf1e4b4f63844727eafdd5ea2b0e102a25b141"

postgresql:
  image:
    tag: ""
    digest: "sha256:db2312d9b243afa8c3b3f5496e478d17d0dff9791d06f3b93b9567abd86ae92f"
```

| Setting | v3.0.0 | v4.0.0 |
|---------|--------|--------|
| `matcher.image.tag` | `1.0.0` | `6.1.0` |
| `valkey.image.tag` | `latest` (mutable) | `""` (pinned by digest) |
| `valkey.image.digest` | N/A | `sha256:5d43...b141` |
| `postgresql.image.tag` | `latest` (mutable) | `""` (pinned by digest) |
| `postgresql.image.digest` | N/A | `sha256:db23...e92f` |

> **Note:** Valkey and PostgreSQL images are now pinned by digest instead of mutable tags. This prevents silent drift across restarts. The digests are validated in live clusters.

**Migration:**

No action required unless you are using custom image repositories. If you override `valkey.image.repository` or `postgresql.image.repository`, ensure the digest is available in your registry or override the digest:

```yaml
valkey:
  image:
    repository: "my-registry.example.com/valkey"
    digest: "sha256:your-custom-digest"
```

### PostgreSQL replica password source

**Before (v3.0.0):**
```yaml
matcher:
  secrets:
    POSTGRES_REPLICA_PASSWORD: ""
```

The comment indicated the replica password was sourced from `<release>-postgresql / replication-password`.

**After (v4.0.0):**
```yaml
matcher:
  secrets:
    POSTGRES_REPLICA_PASSWORD: ""
```

The comment now indicates the replica password is sourced from `<release>-postgresql / password` (matcher logs in to the replica as the matcher user, not the replication user).

**Migration:**

If you are using an external PostgreSQL with read replicas and have set `POSTGRES_REPLICA_PASSWORD`, ensure it matches the `matcher` user's password, not the replication user's password.

### RabbitMQ host derivation

**Before (v3.0.0):**
```yaml
matcher:
  configmap:
    RABBITMQ_HOST: "matcher-rabbitmq.matcher.svc.cluster.local."
    RABBITMQ_HEALTH_URL: "http://matcher-rabbitmq.matcher.svc.cluster.local.:15672"
```

**After (v4.0.0):**
```yaml
matcher:
  configmap:
    RABBITMQ_HOST: ""
    RABBITMQ_HEALTH_URL: ""
```

| Setting | v3.0.0 | v4.0.0 |
|---------|--------|--------|
| `matcher.configmap.RABBITMQ_HOST` | Hardcoded FQDN | `""` (derives from rabbitmq subchart Service name) |
| `matcher.configmap.RABBITMQ_HEALTH_URL` | Hardcoded FQDN | `""` (derives from rabbitmq subchart Service name) |

**Migration:**

#### Option 1: Use the derived default

Remove `RABBITMQ_HOST` and `RABBITMQ_HEALTH_URL` from your values.yaml or set them to empty:

```yaml
matcher:
  configmap:
    RABBITMQ_HOST: ""
    RABBITMQ_HEALTH_URL: ""
```

#### Option 2: Use an external RabbitMQ

Set the full host and health URL:

```yaml
matcher:
  configmap:
    RABBITMQ_HOST: "my-rabbitmq.example.com"
    RABBITMQ_HEALTH_URL: "https://my-rabbitmq.example.com:15672"
```

### PostgreSQL bootstrap privilege change

**Before (v3.0.0):**
The bootstrap Job granted the `matcher` role the `CREATEDB` privilege:

```bash
PGPASSWORD="$DB_ADMIN_PASSWORD" psql -v ON_ERROR_STOP=1 -h "$DB_HOST" -p "$DB_PORT" -U "$DB_USER_ADMIN" -d "$DB_DATABASE" -c "ALTER USER matcher CREATEDB" || true
```

**After (v4.0.0):**
The `ALTER USER matcher CREATEDB` statement has been removed from the bootstrap Job.

**Migration:**

If your application requires the `matcher` user to have `CREATEDB` privileges, grant them manually after the bootstrap Job completes:

```bash
kubectl exec -n matcher deployment/matcher-postgresql -- psql -U postgres -c "ALTER USER matcher CREATEDB"
```

Or use an external PostgreSQL where you control user privileges.

## New Features

### 1. Detached migrations

Chart v4.0.0 introduces an optional detached migration Job that applies the database schema (up-only, single-tenant) before the app Deployment. This is useful for ArgoCD PreSync hooks and controlled schema upgrades.

**Configuration:**

```yaml
migrations:
  enabled: false
  image:
    repository: ghcr.io/lerianstudio/matcher-migrations
    tag: ""
    pullPolicy: IfNotPresent
  imagePullSecrets: []
  waitImage: busybox
  postgres:
    host: ""
    port: ""
    user: ""
    database: ""
    sslMode: ""
    password: ""
  backoffLimit: 3
  activeDeadlineSeconds: 600
  ttlSecondsAfterFinished: 600
  resources:
    requests:
      cpu: 50m
      memory: 64Mi
    limits:
      cpu: 250m
      memory: 256Mi
```

| Flag | Default | Description |
|------|---------|-------------|
| `migrations.enabled` | `false` | Enable the detached migration PreSync Job |
| `migrations.image.repository` | `ghcr.io/lerianstudio/matcher-migrations` | Migration runner image repository |
| `migrations.image.tag` | `""` | Migration image tag (empty falls back to `matcher.image.tag`) |
| `migrations.postgres.host` | `""` | Postgres host (empty falls back to `matcher.configmap.POSTGRES_HOST`) |
| `migrations.postgres.port` | `""` | Postgres port (empty falls back to `matcher.configmap.POSTGRES_PORT`) |
| `migrations.postgres.user` | `""` | Postgres user (empty falls back to `matcher.configmap.POSTGRES_USER`) |
| `migrations.postgres.database` | `""` | Postgres database (empty falls back to `matcher.configmap.POSTGRES_DATABASE`) |
| `migrations.postgres.sslMode` | `""` | Postgres SSL mode (empty falls back to `matcher.configmap.POSTGRES_SSL_MODE`) |
| `migrations.postgres.password` | `""` | Postgres password for external PostgreSQL (empty falls back to `matcher.secrets.POSTGRES_PASSWORD`) |
| `migrations.backoffLimit` | `3` | Job backoff limit |
| `migrations.activeDeadlineSeconds` | `600` | Job active deadline (seconds) |
| `migrations.ttlSecondsAfterFinished` | `600` | TTL after the Job finishes (seconds) |

**Usage:**

Enable the migration Job:

```yaml
migrations:
  enabled: true
```

With the bundled PostgreSQL, the Job reads the subchart Secret automatically. For external PostgreSQL, provide the password:

```yaml
migrations:
  enabled: true
  postgres:
    host: "my-postgres.example.com"
    port: "5432"
    user: "matcher"
    database: "matcher"
    sslMode: "require"
    password: "my-secure-password"
```

Or use an existing Secret:

```yaml
matcher:
  useExistingSecret: true
  existingSecretName: "matcher-secrets"

migrations:
  enabled: true
```

### 2. License file support

Chart v4.0.0 supports mounting a signed license file from an operator-created Secret. This replaces the `LICENSE_KEY` environment variable for customers using Keygen license files.

**Configuration:**

```yaml
matcher:
  licenseFile:
    existingSecret: ""
```

| Flag | Default | Description |
|------|---------|-------------|
| `matcher.licenseFile.existingSecret` | `""` | Operator-created Secret holding the signed license file (key `license.lic`) |

**Usage:**

1. Create a Secret with your license file:

```bash
kubectl create secret generic matcher-license \
  --from-file=license.lic=/path/to/your/license.lic \
  -n matcher
```

2. Reference the Secret in your values.yaml:

```yaml
matcher:
  licenseFile:
    existingSecret: "matcher-license"
```

The license file is mounted as a directory at `/etc/lerian/license` on the app and the migration Job. The application reads the file from `/etc/lerian/license/license.lic`.

> **Note:** Requires an image on lib-license-go v5 or later.

### 3. Deployment mode configuration

Chart v4.0.0 introduces a required `DEPLOYMENT_MODE` environment variable that controls security posture and feature availability.

**Configuration:**

```yaml
matcher:
  extraEnvVars:
    DEPLOYMENT_MODE: "production"
```

| Flag | Default | Description |
|------|---------|-------------|
| `DEPLOYMENT_MODE` | No default (required) | Deployment mode: `saas` (Lerian-hosted, multi-tenant), `byoc` (client-hosted), or `local` (development posture, admits http webhooks) |

> **Important:** The render fails without `DEPLOYMENT_MODE`. `saas` and `byoc` modes will refuse to boot without `IDEMPOTENCY_HMAC_SECRET` once the app enforces it.

**Usage:**

Set the deployment mode in your values.yaml:

```yaml
matcher:
  extraEnvVars:
    DEPLOYMENT_MODE: "byoc"
```

### 4. Go memory limit

Chart v4.0.0 supports setting the Go soft memory limit (`GOMEMLIMIT`) to prevent OOM kills. This is opt-in and only emitted when non-empty.

**Configuration:**

```yaml
matcher:
  configmap:
    GOMEMLIMIT: "435MiB"
```

| Flag | Default | Description |
|------|---------|-------------|
| `GOMEMLIMIT` | `""` (not set) | Go soft memory limit (opt-in). Set ~85% of the pod memory limit. Only emitted when non-empty. |

> **Note:** Go 1.26 does not auto-detect cgroup limits, so this must be set manually.

**Usage:**

If your matcher pod has a memory limit of 512Mi, set:

```yaml
matcher:
  configmap:
    GOMEMLIMIT: "435MiB"
  resources:
    limits:
      memory: 512Mi
```

### 5. Public base URL configuration

Chart v4.0.0 introduces `PUBLIC_BASE_HOST` and `PUBLIC_BASE_SCHEMES` to build the externally advertised host and scheme for inbound webhooks and callback URLs.

**Configuration:**

```yaml
matcher:
  configmap:
    PUBLIC_BASE_HOST: ""
    PUBLIC_BASE_SCHEMES: ""
```

| Flag | Default | Description |
|------|---------|-------------|
| `PUBLIC_BASE
