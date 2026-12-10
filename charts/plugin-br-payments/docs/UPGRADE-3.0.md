# Helm Upgrade from v2.9.0 to v3.0.0

## Topics

- **[Overview](#overview)**
- **[Breaking Changes](#breaking-changes)**
  - [Valkey dependency now required](#valkey-dependency-now-required)
  - [Production password requirements](#production-password-requirements)
  - [Namespace restrictions with bundled Valkey](#namespace-restrictions-with-bundled-valkey)
- **[New Features](#new-features)**
  - [1. Rate limiter with Valkey](#1-rate-limiter-with-valkey)
  - [2. New configuration variables](#2-new-configuration-variables)
- **[Application Version Update](#application-version-update)**
- **[Migration Scenarios](#migration-scenarios)**
  - [Scenario 1: Non-production environments](#scenario-1-non-production-environments)
  - [Scenario 2: Production with bundled Valkey](#scenario-2-production-with-bundled-valkey)
  - [Scenario 3: Production with external Valkey](#scenario-3-production-with-external-valkey)
- **[Configuration Reference](#configuration-reference)**
  - [Valkey subchart configuration](#valkey-subchart-configuration)
  - [Redis connection variables](#redis-connection-variables)
  - [New application variables](#new-application-variables)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This guide covers the `plugin-br-payments` chart upgrade from `2.9.0` to `3.0.0`. This is a **major release** that updates the application version from `1.7.0` to `1.8.0` and introduces a **mandatory Valkey dependency** for rate limiting.

**Key changes:**

- **Valkey subchart added** as a new dependency (Bitnami Valkey 2.4.7) to hold rate limiter counters
- **Application 1.8.0** requires `REDIS_HOST` in production environments
- **Production deployments** must explicitly set Valkey passwords (no auto-generation allowed)
- New configuration variables for rate limiting, collections, ledger held settlements, and payment PII

> **Warning:** Application 1.8.0 refuses to boot in production (`ENV_NAME=production`) without `REDIS_HOST` configured. Plan your Valkey deployment before upgrading production environments.

## Breaking Changes

### Valkey dependency now required

Application 1.8.0 implements distributed rate limiting using Valkey (Redis-compatible). The rate limiter is **fail-closed**: if Valkey is unreachable, the API returns HTTP 503 and the readiness probe fails.

**What changed:**

- Chart now includes a Valkey subchart dependency (enabled by default)
- Application requires `REDIS_HOST` environment variable in production
- Without Valkey, the application will not start in production environments

**Impact:**

| Environment | v2.9.0 | v3.0.0 |
|-------------|--------|--------|
| Non-production | No Valkey required | Valkey bundled by default; app starts without `REDIS_HOST` |
| Production (`ENV_NAME=production`) | No Valkey required | **Valkey mandatory**; app refuses to boot without `REDIS_HOST` |

> **Important:** The bundled Valkey subchart is enabled by default (`valkey.enabled=true`). If you want to use an external Valkey instance, set `valkey.enabled=false` and configure `REDIS_HOST` manually (see [Scenario 3](#scenario-3-production-with-external-valkey)).

### Production password requirements

In production environments, Valkey passwords must be explicitly configured. The chart will **fail to render** if passwords are left for auto-generation.

**Why this matters:**

Renderers without cluster access (such as Argo CD) cannot read existing Secrets. If the password is auto-generated, every sync would generate a new password, breaking the application.

**Required in production:**

- **Bundled Valkey:** Set `valkey.auth.existingSecret` (preferred) or `valkey.auth.password`
- **External Valkey:** Set `valkey.auth.existingSecret`, `app.secrets.REDIS_PASSWORD`, or `app.useExistingSecret` with a Secret containing `REDIS_PASSWORD`

> **Warning:** Upgrades to production will fail with a validation error if no password is configured. See [Migration Scenarios](#migration-scenarios) for step-by-step instructions.

### Namespace restrictions with bundled Valkey

If you use `namespaceOverride` to deploy the application in a different namespace than the release namespace, and Valkey is bundled (`valkey.enabled=true`), the chart will fail to render.

**Why:**

The application reads `REDIS_PASSWORD` from the Valkey Secret via a `secretKeyRef`. Kubernetes does not allow cross-namespace Secret references in environment variables. The Valkey subchart deploys its Secret in the release namespace (or `valkey.namespaceOverride`), but the application Deployment would be in a different namespace.

**Solution:**

- **Option 1:** Remove `namespaceOverride` and deploy everything in the release namespace
- **Option 2:** Set `valkey.enabled=false` and point the application to an external Valkey instance

## New Features

### 1. Rate limiter with Valkey

Application 1.8.0 moves rate limiting from in-memory (per-replica) to distributed counters in Valkey. All replicas share the same limits.

**How it works:**

- Rate limiter counters are stored in Valkey with TTL matching the rate limit window
- The limiter is fail-closed: if Valkey is unreachable, requests are rejected with HTTP 503
- Counters expire automatically; no persistence is required
- The bundled Valkey uses `maxmemory-policy volatile-ttl` to evict counters closest to expiry when memory is full

**Default configuration:**

- **Architecture:** Standalone (single primary)
- **Persistence:** Disabled (counters are ephemeral)
- **Max memory:** 256 MB
- **Eviction policy:** `volatile-ttl`
- **TLS:** Disabled for bundled Valkey (plaintext inside cluster)

**Connection details:**

| Variable | Bundled Valkey | External Valkey |
|----------|----------------|-----------------|
| `REDIS_HOST` | Auto-configured to `<release>-valkey-primary.namespace.svc.cluster.local:6379` | Must be set via `app.configmap.REDIS_HOST` or `datastores.redis.host` |
| `REDIS_TLS` | `"false"` (unless `app.configmap.REDIS_TLS` overrides) | Resolved from `datastores.redis.tls`, `global.datastores.redis.tls`, or `global.cloud` preset |
| `REDIS_PASSWORD` | Read from Valkey Secret (`<release>-valkey`, key `valkey-password`) | Read from `valkey.auth.existingSecret`, `app.secrets.REDIS_PASSWORD`, or `app.useExistingSecret` |
| `REDIS_USER` | Unset (logs in as default user) | Set via `app.configmap.REDIS_USER` if needed |

### 2. New configuration variables

Application 1.8.0 introduces several new configuration variables across multiple domains.

#### Rate limiting

| Variable | Default | Description |
|----------|---------|-------------|
| `RATE_LIMIT_REDIS_TIMEOUT_MS` | Not set | Timeout in milliseconds for Valkey operations during rate limiting |

#### Collections

| Variable | Default | Description |
|----------|---------|-------------|
| `COLLECTIONS_PAYER_FACT_DISPATCH_INTERVAL_SEC` | Not set | Interval in seconds for dispatching payer fact events |
| `ELECTRONIC_PAYER_CONSENT_WINDOW` | Not set | Time window for electronic payer consent validation |

#### Ledger held settlements

These variables control how the ledger holds boletos until the provider settles them:

| Variable | Default | Description |
|----------|---------|-------------|
| `LEDGER_HELD_SETTLEMENT_WINDOW_SEC` | Not set | Time window in seconds for settlement of held ledger entries |
| `LEDGER_HELD_PRESENTATION_MARGIN_SEC` | Not set | Margin in seconds before presentation deadline for held entries |
| `LEDGER_HELD_DEFERRED_STALE_AFTER_SEC` | Not set | Time in seconds after which deferred held entries are considered stale |

#### Payment PII

| Variable | Default | Description |
|----------|---------|-------------|
| `PAYMENT_PII_SEALED_WRITES_ENABLED` | Not set | Enable sealed writes for payment PII (encryption keys live in `app.secrets`) |

> **Note:** All new variables are optional. If not set, the ConfigMap data is unchanged and the application uses its internal defaults.

## Application Version Update

| Setting | v2.9.0 | v3.0.0 |
|---------|--------|--------|
| `appVersion` | `1.7.0` | `1.8.0` |
| `app.image.tag` | `"1.7.0"` | `"1.8.0"` |

## Migration Scenarios

### Scenario 1: Non-production environments

For development, staging, or any environment where `ENV_NAME` is not `"production"`, the bundled Valkey works out of the box with auto-generated passwords.

**Steps:**

1. **Review your values overlay.** Ensure `global.env.name` or `app.configmap.ENV_NAME` is not set to `"production"`.

2. **Upgrade with default values.** The bundled Valkey subchart will deploy automatically:

```bash
helm upgrade my-payments oci://ghcr.io/lerianstudio/plugin-br-payments-helm --version 3.0.0 -n midaz-plugins -f your-values.yaml
```

3. **Verify Valkey is running:**

```bash
kubectl get pods -n midaz-plugins -l app.kubernetes.io/name=valkey
```

4. **Verify the application started:**

```bash
kubectl logs -n midaz-plugins -l app.kubernetes.io/name=plugin-br-payments --tail=50 | grep REDIS_HOST
```

You should see the application log the resolved `REDIS_HOST`.

> **Note:** The bundled Valkey generates a random password on first install and keeps it across upgrades. The application reads it automatically from the Valkey Secret.

### Scenario 2: Production with bundled Valkey

For production environments using the bundled Valkey subchart, you must explicitly set the Valkey password before upgrading.

**Steps:**

1. **Create a Secret with the Valkey password** (if you don't have one already):

```bash
kubectl create secret generic valkey-password \
  --from-literal=valkey-password='YOUR_SECURE_PASSWORD' \
  -n midaz-plugins
```

2. **Update your values overlay** to reference the Secret:

```yaml
valkey:
  enabled: true
  auth:
    enabled: true
    existingSecret: "valkey-password"
    existingSecretPasswordKey: "valkey-password"
```

Alternatively, set the password directly in values (less secure):

```yaml
valkey:
  enabled: true
  auth:
    enabled: true
    password: "YOUR_SECURE_PASSWORD"
```

3. **Upgrade the chart:**

```bash
helm upgrade my-payments oci://ghcr.io/lerianstudio/plugin-br-payments-helm --version 3.0.0 -n midaz-plugins -f your-values.yaml
```

4. **Verify the Valkey password Secret exists:**

```bash
kubectl get secret -n midaz-plugins valkey-password
```

5. **Verify the application started and connected to Valkey:**

```bash
kubectl logs -n midaz-plugins -l app.kubernetes.io/name=plugin-br-payments --tail=50 | grep -E "REDIS_HOST|rate"
```

> **Important:** If you set `valkey.auth.password` in values, the password is visible in Helm release data. Use `valkey.auth.existingSecret` for production.

### Scenario 3: Production with external Valkey

If you have an existing Valkey or Redis instance outside the cluster, disable the bundled subchart and configure the application to connect to it.

**Steps:**

1. **Create a Secret with the external Valkey password:**

```bash
kubectl create secret generic external-valkey-password \
  --from-literal=valkey-password='EXTERNAL_VALKEY_PASSWORD' \
  -n midaz-plugins
```

2. **Update your values overlay** to disable the bundled Valkey and configure the external connection:

```yaml
valkey:
  enabled: false
  auth:
    existingSecret: "external-valkey-password"
    existingSecretPasswordKey: "valkey-password"

app:
  configmap:
    REDIS_HOST: "external-valkey.example.com:6379"
    REDIS_TLS: "true"
    REDIS_CA_CERT: |
      -----BEGIN CERTIFICATE-----
      ... your CA certificate ...
      -----END CERTIFICATE-----
```

Alternatively, use the `datastores.redis` block for environment-wide configuration:

```yaml
valkey:
  enabled: false
  auth:
    existingSecret: "external-valkey-password"
    existingSecretPasswordKey: "valkey-password"

datastores:
  redis:
    host: "external-valkey.example.com:6379"
    tls: true
```

3. **Upgrade the chart:**

```bash
helm upgrade my-payments oci://ghcr.io/lerianstudio/plugin-br-payments-helm --version 3.0.0 -n midaz-plugins -f your-values.yaml
```

4. **Verify the application connected to the external Valkey:**

```bash
kubectl logs -n midaz-plugins -l app.kubernetes.io/name=plugin-br-payments --tail=50 | grep REDIS_HOST
```

You should see the external host in the logs.

> **Note:** If your external Valkey requires a non-default user, set `app.configmap.REDIS_USER`. The application logs in as the default user if `REDIS_USER` is unset.

## Configuration Reference

### Valkey subchart configuration

The bundled Valkey subchart is configured for ephemeral rate limiter counters. Below is the default configuration with annotations:

```yaml
valkey:
  # Enable or disable the bundled Valkey subchart
  enabled: true

  global:
    security:
      # Allow non-secure images (required for Bitnami Valkey)
      allowInsecureImages: true

  image:
    repository: bitnamisecure/valkey
    tag: "latest"
    # Pinned digest for Valkey 9.1.2 (same as midaz chart)
    digest: "sha256:4dc6511a8a9d4d4cbf3ccf1270ddcc6929819a1e0f4005462cf782cc96d1c3b6"

  # Standalone architecture (single primary, no replicas)
  architecture: standalone

  auth:
    # Enable authentication (required in production)
    enabled: true
    # Preferred: reference an existing Secret with the password
    existingSecret: ""
    existingSecretPasswordKey: "valkey-password"
    # Alternative: set password directly (visible in Helm release data)
    password: ""

  # Disable persistence and appendonly (counters are ephemeral)
  commonConfiguration: |-
    appendonly no
    save ""

  primary:
    kind: Deployment
    resourcesPreset: "small"
    persistence:
      enabled: false
    extraFlags:
      # Max memory for counters (256 MB)
      - "--maxmemory 256mb"
      # Evict counters closest to expiry when memory is full
      - "--maxmemory-policy volatile-ttl"
```

**Key settings:**

| Flag | Default | Description |
|------|---------|-------------|
| `valkey.enabled` | `true` | Deploy the bundled Valkey subchart |
| `valkey.auth.enabled` | `true` | Enable password authentication |
| `valkey.auth.existingSecret` | `""` | Name of existing Secret with password (preferred in production) |
| `valkey.auth.existingSecretPasswordKey` | `"valkey-password"` | Key in the Secret holding the password |
| `valkey.auth.password` | `""` | Password set directly in values (less secure) |
| `valkey.primary.persistence.enabled` | `false` | Disable persistence (counters are ephemeral) |
| `valkey.primary.resourcesPreset` | `"small"` | Resource preset for the primary pod |

### Redis connection variables

These variables configure the application's connection to Valkey (bundled or external):

```yaml
app:
  configmap:
    # Host and port (auto-configured for bundled Valkey)
    REDIS_HOST: ""
    # Username (unset = default user)
    REDIS_USER: ""
    # Enable TLS (false for bundled Valkey, resolved from datastores for external)
    REDIS_TLS: "false"
    # CA certificate for TLS (PEM format)
    REDIS_CA_CERT: ""
    # Sentinel master name (for Redis Sentinel setups)
    REDIS_MASTER_NAME: ""
    # Database number (default 0)
    REDIS_DB: ""
    # Protocol version (2 or 3)
    REDIS_PROTOCOL: ""
    # Connection pool size
    REDIS_POOL_SIZE: ""
    # Minimum idle connections in pool
    REDIS_MIN_IDLE_CONNS: ""
    # Pool timeout
    REDIS_POOL_TIMEOUT: ""
    # Read timeout
    REDIS_READ_TIMEOUT: ""
    # Write timeout
    REDIS_WRITE_TIMEOUT: ""
    # Dial timeout
    REDIS_DIAL_TIMEOUT: ""
    # Max retries for failed operations
    REDIS_MAX_RETRIES: ""
    # Allow insecure TLS (skip certificate verification)
    ALLOW_INSECURE_REDIS: ""
    # Rate limiter Valkey operation timeout (milliseconds)
    RATE_LIMIT_REDIS_TIMEOUT_MS: ""

  secrets:
    # Password for external Valkey (not used with bundled Valkey)
    REDIS_PASSWORD: ""
```

**Bundled vs. external Valkey:**

| Variable | Bundled Valkey | External Valkey |
|----------|----------------|-----------------|
| `REDIS_HOST` | Auto-configured to `<release>-valkey-primary.namespace.svc.cluster.local:6379` | Must be set via `app.configmap.REDIS_HOST` or `datastores.redis.host` |
| `REDIS_TLS` | `"false"` (plaintext inside cluster) | Resolved from `datastores.redis.tls`, `global.datastores.redis.tls`, or `global.cloud` |
| `REDIS_PASSWORD` | Read from Valkey Secret (`<release>-valkey`, key `valkey-password`) | Read from `valkey.auth.existingSecret`, `app.secrets.REDIS_PASSWORD`, or `app.useExistingSecret` |

**Datastore mask for external Valkey:**

```yaml
datastores:
  redis:
    host: "external-valkey.example.com:6379"
    tls: true

# Or environment-wide:
global:
  datastores:
    redis:
      host: "shared-valkey.example.com:6379"
      tls: true
```

> **Note:** The `datastores.redis` and `global.datastores.redis` blocks are ignored when `valkey.enabled=true`. The application always dials the bundled Valkey's plaintext Service.

### New application variables

Application 1.8.0 introduces these optional configuration variables:

```yaml
app:
  configmap:
    # Rate limiting
    RATE_LIMIT_REDIS_TIMEOUT_MS: ""

    # Collections
    COLLECTIONS_PAYER_FACT_DISPATCH_INTERVAL_SEC: ""
    ELECTRONIC_PAYER_CONSENT_WINDOW: ""

    # Ledger held settlements
    LEDGER_HELD_SETTLEMENT_WINDOW_SEC: ""
    LEDGER_HELD_PRESENTATION_MARGIN_SEC: ""
    LEDGER_HELD_DEFERRED_STALE_AFTER_SEC: ""

    # Payment PII
    PAYMENT_PII_SEALED_WRITES_ENABLED: ""
```

All variables are optional. If not set, the ConfigMap does not include them and the application uses its internal defaults.

## Preview changes before upgrading

```bash
helm diff upgrade my-payments oci://ghcr.io/lerianstudio/plugin-br-payments-helm --namespace midaz-plugins --version 3.0.0 -f your-values.yaml
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade my-payments oci://ghcr.io/lerianstudio/plugin-br-payments-helm --namespace midaz-plugins --version 3.0.0 -f your-values.yaml
```
