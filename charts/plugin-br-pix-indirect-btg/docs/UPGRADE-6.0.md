# Helm Upgrade from v5.7.0 to v6.0.0

## Topics

- **[Overview](#overview)**
- **[Breaking Changes](#breaking-changes)**
  - [1. Antifraud hook configuration removed](#1-antifraud-hook-configuration-removed)
  - [2. New antifraud configuration model](#2-new-antifraud-configuration-model)
  - [3. Schedule worker interval constraints](#3-schedule-worker-interval-constraints)
- **[Features](#features)**
  - [1. Application version upgrade to 2.1.1](#1-application-version-upgrade-to-211)
  - [2. Antifraud review hold for outbound transfers](#2-antifraud-review-hold-for-outbound-transfers)
  - [3. Inbound cautelar handling](#3-inbound-cautelar-handling)
  - [4. Private host allowlist for antifraud destinations](#4-private-host-allowlist-for-antifraud-destinations)
- **[Configuration Reference](#configuration-reference)**
- **[Migration Steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This is a major release that upgrades the application version from `1.15.0` to `2.1.1` across all five components (`pix`, `inbound`, `outbound`, `reconciliation`, `schedule`) and fundamentally changes how antifraud integration is configured. The chart version moves from `5.7.0` to `6.0.0`.

**Critical breaking change:** The entire `ANTIFRAUD_HOOK_*` configuration family has been removed. Application version `2.x` refuses to boot when `ANTIFRAUD_HOOK_ENABLED` is set to `true`, and the chart now fails the render when it detects this configuration. Antifraud routes and credentials are now managed at runtime through the systemplane API and a secret manager (AWS Secrets Manager or Vault), not through Helm values.

**New features:** Two new antifraud capabilities are introduced: outbound transfer review hold (`ANTIFRAUD_OUT_REVIEW_HOLD_ENABLED`) and inbound cautelar handling (`ANTIFRAUD_IN_CAUTELAR_ENABLED`). Both require the schedule worker to run with a strict interval constraint (≤ 30s for review hold, ≤ 1m for cautelar), and the chart enforces these constraints at render time.

The expected upgrade path requires removing all `ANTIFRAUD_HOOK_*` keys from your values file and reconfiguring antifraud integration using the new runtime API. All component deployments will perform a rolling restart due to the image tag and ConfigMap changes.

## Breaking Changes

### 1. Antifraud hook configuration removed

The entire `ANTIFRAUD_HOOK_*` configuration family has been removed from the application and the chart. Application version `2.x` refuses to boot when `ANTIFRAUD_HOOK_ENABLED` is set to `true`, and the chart now validates this at render time to prevent failed deployments.

**What changed:**

The following environment variables and secrets have been removed from the chart:

| Removed ConfigMap keys | Removed Secret keys |
|------------------------|---------------------|
| `ANTIFRAUD_HOOK_ENABLED` | `ANTIFRAUD_HOOK_HMAC_SECRET` |
| `ANTIFRAUD_HOOK_URL` | `ANTIFRAUD_HOOK_AUTH_HEADER_VALUE` |
| `ANTIFRAUD_HOOK_TIMEOUT_MS` | |
| `ANTIFRAUD_HOOK_FALLBACK_DECISION` | |
| `ANTIFRAUD_HOOK_FALLBACK_MAX_APPROVE_AMOUNT` | |
| `ANTIFRAUD_HOOK_AUTH_HEADER_NAME` | |
| `ANTIFRAUD_HOOK_ALLOW_PRIVATE_NETWORK` | |
| `ANTIFRAUD_HOOK_CB_ENABLED` | |
| `ANTIFRAUD_HOOK_CB_MAX_REQUESTS` | |
| `ANTIFRAUD_HOOK_CB_INTERVAL` | |
| `ANTIFRAUD_HOOK_CB_TIMEOUT` | |
| `ANTIFRAUD_HOOK_CB_FAILURE_THRESHOLD` | |
| `ANTIFRAUD_HOOK_PREWARM_ENABLED` | |

**Before (v5.7.0):**

```yaml
pix:
  configmap:
    ANTIFRAUD_HOOK_ENABLED: "true"
    ANTIFRAUD_HOOK_URL: "https://antifraud.example.com/analyze"
    ANTIFRAUD_HOOK_TIMEOUT_MS: "500"
    ANTIFRAUD_HOOK_FALLBACK_DECISION: "APPROVE"
    ANTIFRAUD_HOOK_AUTH_HEADER_NAME: "X-API-Key"
    ANTIFRAUD_HOOK_ALLOW_PRIVATE_NETWORK: "false"
    ANTIFRAUD_HOOK_CB_ENABLED: "true"
    ANTIFRAUD_HOOK_CB_MAX_REQUESTS: "3"
    ANTIFRAUD_HOOK_CB_INTERVAL: "60s"
    ANTIFRAUD_HOOK_CB_TIMEOUT: "30s"
    ANTIFRAUD_HOOK_CB_FAILURE_THRESHOLD: "5"
    ANTIFRAUD_HOOK_PREWARM_ENABLED: "true"
  secrets:
    ANTIFRAUD_HOOK_HMAC_SECRET: "your-hmac-secret-here"
    ANTIFRAUD_HOOK_AUTH_HEADER_VALUE: "your-api-key-here"
```

**After (v6.0.0):**

All `ANTIFRAUD_HOOK_*` keys must be removed. The chart will fail to render if `ANTIFRAUD_HOOK_ENABLED` is set to any truthy value (`true`, `True`, `1`, `t`).

```yaml
pix:
  configmap:
    # ANTIFRAUD_HOOK_* keys removed - antifraud is now configured at runtime
    ANTIFRAUD_SECRETS_BACKEND: "aws"  # or "vault"
    ANTIFRAUD_PARTNER_HOSTS: "antifraud.example.com"
    ANTIFRAUD_PARTNER_TOKEN_URLS: "https://auth.example.com/token"
  secrets:
    # ANTIFRAUD_HOOK_HMAC_SECRET and ANTIFRAUD_HOOK_AUTH_HEADER_VALUE removed
```

**Why it matters:**

Application version `2.x` fundamentally changes the antifraud integration model. Instead of configuring a single webhook URL and credentials at deploy time, you now configure multiple antifraud routes and their credentials at runtime through the systemplane API. Each route can have its own URL, timeout, fallback behavior, and credentials stored in AWS Secrets Manager or Vault.

This change provides:
- **Multiple antifraud providers:** Configure different providers for different transaction types or amounts
- **Runtime updates:** Change antifraud routes without redeploying the application
- **Centralized credential management:** Store credentials in AWS Secrets Manager or Vault instead of Kubernetes Secrets
- **Per-route configuration:** Each route has its own timeout, fallback, and circuit breaker settings

**Operational impact:**

The upgrade will fail to render if your values file contains `ANTIFRAUD_HOOK_ENABLED: "true"` (or any truthy variant). You must remove all `ANTIFRAUD_HOOK_*` keys before upgrading.

**Render-time validation:**

The chart includes a new validation helper that runs before deployment:

```
plugin-br-pix-indirect-btg: pix.configmap.ANTIFRAUD_HOOK_ENABLED is retired. App 2.x removed the ANTIFRAUD_HOOK_* family and refuses to boot with it true. Remove every ANTIFRAUD_HOOK_* key, then configure antifraud at runtime (systemplane keys and the secret-manager bundle); deploy-level keys are ANTIFRAUD_SECRETS_BACKEND, ANTIFRAUD_ALLOWED_PRIVATE_HOSTS, ANTIFRAUD_OUT_REVIEW_HOLD_ENABLED and ANTIFRAUD_IN_CAUTELAR_ENABLED, plus ANTIFRAUD_PARTNER_HOSTS and ANTIFRAUD_PARTNER_TOKEN_URLS for app 2.2.0+
```

This validation checks both `pix.configmap` and `pix.extraEnvVars` for the retired `ANTIFRAUD_HOOK_ENABLED` key.

> **Warning:** If you have `ANTIFRAUD_HOOK_ENABLED: "false"` in your values file, the chart will render successfully but will not include that key in the ConfigMap. However, it is recommended to remove all `ANTIFRAUD_HOOK_*` keys to avoid confusion.

> **Important:** The chart default values no longer include any `ANTIFRAUD_HOOK_*` keys. If your values file still carries the old defaults from v5.7.0, they will be ignored during rendering (except for `ANTIFRAUD_HOOK_ENABLED: "true"`, which fails the render).

### 2. New antifraud configuration model

Antifraud integration is now configured at runtime through the systemplane API and a secret manager. The chart provides only the deploy-level foundation: the secret backend type and approved destination hosts.

**What changed:**

The chart now renders only these antifraud-related environment variables:

| ConfigMap key | Purpose | Required |
|---------------|---------|----------|
| `ANTIFRAUD_SECRETS_BACKEND` | Secret manager type: `"aws"` or `"vault"` | Yes, when antifraud is used |
| `ANTIFRAUD_PARTNER_HOSTS` | Comma-separated list of approved antifraud destination hosts | Yes, when antifraud is used |
| `ANTIFRAUD_PARTNER_TOKEN_URLS` | Comma-separated list of approved OAuth token URLs | Yes, when antifraud uses OAuth |
| `ANTIFRAUD_ALLOWED_PRIVATE_HOSTS` | Comma-separated list of hosts exempt from HTTPS/private-address checks | No (defaults to empty) |
| `ANTIFRAUD_OUT_REVIEW_HOLD_ENABLED` | Enable outbound transfer review hold | No (defaults to `"false"`) |
| `ANTIFRAUD_IN_CAUTELAR_ENABLED` | Enable inbound cautelar handling | No (defaults to `"false"`) |

**Runtime configuration:**

After deploying the chart with the foundation settings above, you configure antifraud routes through the systemplane API:

1. **Create a secret bundle** in AWS Secrets Manager or Vault containing the credentials for each antifraud provider
2. **Create antifraud routes** using the systemplane API, referencing the secret bundle and specifying:
   - Route URL
   - Timeout
   - Fallback decision (APPROVE or REJECT)
   - Fallback max approve amount
   - Circuit breaker settings
   - HMAC secret reference
   - Optional OAuth credentials reference

**Example deploy-level configuration:**

```yaml
pix:
  configmap:
    # Secret manager backend (required when using antifraud)
    ANTIFRAUD_SECRETS_BACKEND: "aws"
    
    # Approved antifraud destinations (required when using antifraud)
    # Only these hosts will be allowed as antifraud route URLs
    ANTIFRAUD_PARTNER_HOSTS: "antifraud.example.com,backup-antifraud.example.com"
    
    # Approved OAuth token URLs (required when antifraud routes use OAuth)
    ANTIFRAUD_PARTNER_TOKEN_URLS: "https://auth.example.com/token,https://backup-auth.example.com/token"
    
    # Optional: hosts exempt from HTTPS/private-address checks (empty by default)
    # ANTIFRAUD_ALLOWED_PRIVATE_HOSTS: "internal-antifraud.local"
    
    # Optional: enable outbound transfer review hold (false by default)
    # ANTIFRAUD_OUT_REVIEW_HOLD_ENABLED: "false"
    
    # Optional: enable inbound cautelar handling (false by default)
    # ANTIFRAUD_IN_CAUTELAR_ENABLED: "false"
```

**Why it matters:**

The new model separates deploy-level concerns (which secret manager to use, which hosts are approved) from runtime concerns (specific route URLs, timeouts, fallback behavior). This allows you to:

- Add, modify, or remove antifraud routes without redeploying
- Use different antifraud providers for different transaction types
- Update credentials in the secret manager without touching Kubernetes
- Manage antifraud configuration through the systemplane API with proper access control

**Operational impact:**

You must reconfigure antifraud integration after upgrading:

1. Remove all `ANTIFRAUD_HOOK_*` keys from your values file
2. Set `ANTIFRAUD_SECRETS_BACKEND` to `"aws"` or `"vault"`
3. Set `ANTIFRAUD_PARTNER_HOSTS` to a comma-separated list of approved destination hosts
4. Set `ANTIFRAUD_PARTNER_TOKEN_URLS` if your antifraud provider uses OAuth
5. Deploy the chart
6. Create a secret bundle in your secret manager with antifraud credentials
7. Configure antifraud routes through the systemplane API

> **Important:** Application version `2.1.x` does not enforce the `ANTIFRAUD_PARTNER_HOSTS` and `ANTIFRAUD_PARTNER_TOKEN_URLS` allowlists. These keys are read by application version `2.2.0` (beta.14+). Until you upgrade to `2.2.0`, routes are runtime-configurable by anyone with the systemplane editor role and are only checked as public HTTPS. Grant the editor role only to people trusted to choose where credentials are sent.

> **Note:** The chart validates that `ANTIFRAUD_SECRETS_BACKEND` is set when antifraud features are enabled, but it cannot validate that you have configured routes through the systemplane API. The application will deny antifraud decisions until routes are configured.

### 3. Schedule worker interval constraints

The new antifraud features (`ANTIFRAUD_OUT_REVIEW_HOLD_ENABLED` and `ANTIFRAUD_IN_CAUTELAR_ENABLED`) require the schedule worker to run with a strict interval constraint. The chart now enforces these constraints at render time.

**What changed:**

When either antifraud feature is enabled, the chart validates:

1. `SCHEDULE_WORKER_ENABLED` must be exactly `"true"` (case-sensitive)
2. The schedule Deployment must not run zero pods (`schedule.replicaCount` must not be `0`, and `schedule.autoscaling.minReplicas` must not be `0`)
3. `SCHEDULE_WORKER_INTERVAL` must satisfy the feature's bound:
   - `ANTIFRAUD_OUT_REVIEW_HOLD_ENABLED: "true"` requires `SCHEDULE_WORKER_INTERVAL` ≤ 30s
   - `ANTIFRAUD_IN_CAUTELAR_ENABLED: "true"` requires `SCHEDULE_WORKER_INTERVAL` ≤ 1m
   - Both enabled: the stricter bound (30s) applies

**Before (v5.7.0):**

The chart default for `SCHEDULE_WORKER_INTERVAL` was `"15m"` with no constraints.

```yaml
schedule:
  replicaCount: 1
  configmap:
    SCHEDULE_WORKER_ENABLED: "true"
    SCHEDULE_WORKER_INTERVAL: "15m"  # 15 minutes
```

**After (v6.0.0):**

The chart default remains `"15m"`, but enabling either antifraud feature will fail the render unless you lower the interval.

```yaml
schedule:
  replicaCount: 1
  configmap:
    SCHEDULE_WORKER_ENABLED: "true"
    # Must be <= 30s when ANTIFRAUD_OUT_REVIEW_HOLD_ENABLED is true
    # Must be <= 1m when ANTIFRAUD_IN_CAUTELAR_ENABLED is true
    SCHEDULE_WORKER_INTERVAL: "30s"

pix:
  configmap:
    ANTIFRAUD_OUT_REVIEW_HOLD_ENABLED: "true"
```

**Why it matters:**

The schedule worker's tick is the only mechanism that releases a held Pix transfer or a cautelar block:

- **Outbound review hold:** When a Pix transfer is sent to antifraud review, it is held until the antifraud provider responds or the decision deadline (`decideBy`) is reached. A transfer that reaches `decideBy` while still in analysis waits for the next schedule worker tick to be released. The `/resolve` endpoint is refused from `decideBy` onward.

- **Inbound cautelar:** When a cautelar block is placed on an inbound Pix, it is held until the block deadline is reached. A block that is due waits for the next schedule worker tick to be released.

A long interval (e.g., the chart default of 15 minutes) means a transfer or block could wait up to 15 minutes after its deadline before being released, which is unacceptable for real-time payment processing.

**Operational impact:**

The chart includes render-time validation that fails the upgrade if the constraints are not met:

```
plugin-br-pix-indirect-btg: ANTIFRAUD_OUT_REVIEW_HOLD_ENABLED true needs SCHEDULE_WORKER_INTERVAL of 30s or less, got "15m" (the chart default is 15m). The schedule worker tick is the only release of a held Pix: a Pix in analysis that reaches its decision deadline (decideBy) waits for the next tick, and /resolve is refused from decideBy on. Set schedule.configmap.SCHEDULE_WORKER_INTERVAL to 30s or less (the app default is 15s)
```

```
plugin-br-pix-indirect-btg: ANTIFRAUD_IN_CAUTELAR_ENABLED true needs SCHEDULE_WORKER_INTERVAL of 1m or less, got "15m" (the chart default is 15m). The schedule worker tick is the only release of a cautelar block: a block that is due waits for the next tick. Set schedule.configmap.SCHEDULE_WORKER_INTERVAL to 1m or less (the app default is 15s)
```

The validation also checks that the schedule worker is enabled and running:

```
plugin-br-pix-indirect-btg: ANTIFRAUD_OUT_REVIEW_HOLD_ENABLED true needs the schedule worker on, but SCHEDULE_WORKER_ENABLED renders as "false" and the app accepts only exactly "true" (anything else leaves the worker off or refuses boot). Its tick calls expire-due, the only release of a held Pix or a cautelar block. Set schedule.configmap.SCHEDULE_WORKER_ENABLED to "true"
```

```
plugin-br-pix-indirect-btg: ANTIFRAUD_OUT_REVIEW_HOLD_ENABLED true needs a running schedule worker, but the schedule Deployment would run zero pods (schedule.replicaCount 0, or schedule.autoscaling.minReplicas 0). Its tick calls expire-due, the only release of a held Pix or a cautelar block. Set schedule.replicaCount to 1 or more
```

> **Important:** The application's own default for `SCHEDULE_WORKER_INTERVAL` is `15s`, which satisfies both constraints. However, the chart default is `15m`. If you enable either antifraud feature, you must explicitly set `schedule.configmap.SCHEDULE_WORKER_INTERVAL` to `30s` or less (for review hold) or `1m` or less (for cautelar).

> **Note:** The chart accepts durations in Go format (`15s`, `30s`, `1m`, `1h30m`, `500ms`, `1.5h`) or as a bare number of seconds. The validation converts the interval to seconds and compares it to the bound.

## Features

### 1. Application version upgrade to 2.1.1

All five component images are upgraded from `1.15.0` to `2.1.1`. This is a major version bump that includes the antifraud configuration model change and new features.

**What changed:**

| Component | v5.7.0 image tag | v6.0.0 image tag |
|-----------|------------------|------------------|
| `pix` | `1.15.0` | `2.1.1` |
| `inbound` | `1.15.0` | `2.1.1` |
| `outbound` | `1.15.0` | `2.1.1` |
| `reconciliation` | `1.15.0` | `2.1.1` |
| `schedule` | `1.15.0` | `2.1.1` |

**Why it matters:**

Application version `2.x` is a major release that changes how antifraud integration works. Review the application release notes for `2.1.1` to understand all behavioral changes, bug fixes, and new features.

**Operational impact:**

The upgrade will trigger a rolling restart of all five deployments. Depending on your replica count and readiness probe configuration, this may cause brief service interruptions. Plan the upgrade during a maintenance window if you run single replicas.

**Example configuration:**

The image tags are set automatically by the chart. If you need to pin a specific version or use a custom registry, override the image configuration per component:

```yaml
pix:
  image:
    repository: custom-registry.example.com/pix
    tag: "2.1.1"
    pullPolicy: IfNotPresent
```

### 2. Antifraud review hold for outbound transfers

A new feature allows outbound Pix transfers to be held when sent to antifraud review, preventing them from being processed until the antifraud provider responds or the decision deadline is reached.

**What changed:**

A new environment variable `ANTIFRAUD_OUT_REVIEW_HOLD_ENABLED` controls whether outbound transfers are held during antifraud review.

| ConfigMap key | Default | Description |
|---------------|---------|-------------|
| `ANTIFRAUD_OUT_REVIEW_HOLD_ENABLED` | `"false"` | Hold outbound transfers sent to antifraud review |

**Before (v5.7.0):**

This feature did not exist. Outbound transfers were processed immediately, and antifraud decisions were applied asynchronously.

**After (v6.0.0):**

When enabled, outbound transfers sent to antifraud review are held until:
- The antifraud provider responds with a decision (APPROVE or REJECT)
- The decision deadline (`decideBy`) is reached, at which point the next schedule worker tick releases the transfer

```yaml
pix:
  configmap:
    ANTIFRAUD_OUT_REVIEW_HOLD_ENABLED: "true"

schedule:
  configmap:
    SCHEDULE_WORKER_ENABLED: "true"
    SCHEDULE_WORKER_INTERVAL: "30s"  # Must be <= 30s
```

**Why it matters:**

This feature provides stronger fraud prevention by ensuring that suspicious transfers are not processed until they have been reviewed. Without this feature, a transfer could be processed before the antifraud provider responds, and you would need to reverse it if fraud is detected.

**Operational impact:**

Enabling this feature requires:

1. The schedule worker must be running (`SCHEDULE_WORKER_ENABLED: "true"`)
2. The schedule Deployment must not run zero pods
3. `SCHEDULE_WORKER_INTERVAL` must be ≤ 30s

The chart validates these requirements at render time and fails the upgrade if they are not met.

**Example configuration:**

```yaml
pix:
  configmap:
    ANTIFRAUD_OUT_REVIEW_HOLD_ENABLED: "true"
    ANTIFRAUD_SECRETS_BACKEND: "aws"
    ANTIFRAUD_PARTNER_HOSTS: "antifraud.example.com"

schedule:
  replicaCount: 1
  configmap:
    SCHEDULE_WORKER_ENABLED: "true"
    SCHEDULE_WORKER_INTERVAL: "15s"  # App default, satisfies the <= 30s constraint
```

> **Important:** The `/resolve` endpoint is refused from `decideBy` onward. If you need to manually resolve a held transfer, you must do so before the decision deadline.

> **Note:** A transfer in analysis that reaches `decideBy` waits for the next schedule worker tick to be released. With a 30s interval, this means up to 30 seconds of additional delay after the deadline.

### 3. Inbound cautelar handling

A new feature allows the application to handle inbound cautelar blocks, which are temporary holds placed on inbound Pix transfers by the Brazilian Central Bank.

**What changed:**

A new environment variable `ANTIFRAUD_IN_CAUTELAR_ENABLED` controls whether the application handles inbound cautelar blocks.

| ConfigMap key | Default | Description |
|---------------|---------|-------------|
| `ANTIFRAUD_IN_CAUTELAR_ENABLED` | `"false"` | Enable inbound cautelar handling |

**Before (v5.7.0):**

This feature did not exist. The application did not handle cautelar blocks.

**After (v6.0.0):**

When enabled, the application handles inbound cautelar blocks and releases them when the block deadline is reached.

```yaml
pix:
  configmap:
    ANTIFRAUD_IN_CAUTELAR_ENABLED: "true"

schedule:
  configmap:
    SCHEDULE_WORKER_ENABLED: "true"
    SCHEDULE_WORKER_INTERVAL: "30s"  # Must be <= 1m
```

**Why it matters:**

Cautelar blocks are a regulatory requirement in Brazil. When the Central Bank places a cautelar block on an inbound Pix, the funds are held and cannot be used until the block is released. This feature allows the application to automatically release blocks when their deadline is reached.

**Operational impact:**

Enabling this feature requires:

1. The schedule worker must be running (`SCHEDULE_WORKER_ENABLED: "true"`)
2. The schedule Deployment must not run zero pods
3. `SCHEDULE_WORKER_INTERVAL` must be ≤ 1m
4. Midaz version must be ≥ 4.1.0 (the application refuses to boot otherwise)

The chart validates the first three requirements at render time and fails the upgrade if they are not met. The Midaz version requirement is validated at application boot time.

**Example configuration:**

```yaml
pix:
  configmap:
    ANTIFRAUD_IN_CAUTELAR_ENABLED: "true"

schedule:
  replicaCount: 1
  configmap:
    SCHEDULE_WORKER_ENABLED: "true"
    SCHEDULE_WORKER_INTERVAL: "30s"  # Satisfies both <= 1m (cautelar) and <= 30s (review hold)
```

> **Important:** The application refuses to boot with `ANTIFRAUD_IN_CAUTELAR_ENABLED: "true"` unless Midaz version is ≥ 4.1.0. Ensure your Midaz installation is up to date before enabling this feature.

> **Note:** A cautelar block that is due waits for the next schedule worker tick to be released. With a 1m interval, this means up to 1 minute of additional delay after the deadline.

### 4. Private host allowlist for antifraud destinations

A new configuration key allows you to exempt specific hosts from the HTTPS and private-address checks that the application performs on antifraud destination URLs.

**What changed:**

A new environment variable `ANTIFRAUD_ALLOWED_PRIVATE_HOSTS` allows you to specify hosts that are exempt from security checks.

| ConfigMap key | Default | Description |
|---------------|---------|-------------|
| `ANTIFRAUD_ALLOWED_PRIVATE_HOSTS` | `""` (empty) | Comma-separated list of exact hosts (no port, no path) exempt from HTTPS/private-address checks |

**Before (v5.7.0):**

The old `ANTIFRAUD_HOOK_ALLOW_PRIVATE_NETWORK` flag was a boolean that applied globally to the single antifraud hook URL.

**After (v6.0.0):**

The new `ANTIFRAUD_ALLOWED_PRIVATE_HOSTS` is a comma-separated list of exact hostnames that are exempt from checks. This allows you to use internal antifraud services without disabling security checks globally.

```yaml
pix:
  configmap:
    ANTIFRAUD_ALLOWED_PRIVATE_HOSTS: "internal-antifraud.local,backup-antifraud.local"
```

**Why it matters:**

This feature allows you to use internal antifraud services (e.g., running on a private network or using HTTP instead of HTTPS) without disabling security checks for all antifraud routes. Only the specific hosts you list are exempt.

**Operational impact:**

This is an optional configuration. If you do not set it, all antifraud destination URLs must use HTTPS and must not resolve to private IP addresses (RFC 1918, loopback, link-local).

**Example configuration:**

```yaml
pix:
  configmap:
    ANTIFRAUD_SECRETS_BACKEND: "aws"
    ANTIFRAUD_PARTNER_HOSTS: "antifraud.example.com,internal-antifraud.local"
    # Exempt internal-antifraud.local from HTTPS/private-address checks
    ANTIFRAUD_ALLOWED_PRIVATE_HOSTS: "internal-antifraud.local"
```

> **Warning:** Never set this to production external hosts. This is intended only for internal development or testing environments where you control the antifraud service.

> **Note:** The hostnames must be exact matches (no port, no path). For example, `"internal-antifraud.local"` matches `http://internal-antifraud.local/analyze` but not `http://internal-antifraud.local:8080/analyze`.

## Configuration Reference

The following configuration keys are new or changed in v6.0.0. All keys are under `pix.configmap` unless otherwise noted.

### Antifraud foundation settings

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| `ANTIFRAUD_SECRETS_BACKEND` | string | Not set | Secret manager type: `"aws"` or `"vault"`. Required when using antifraud. |
| `ANTIFRAUD_PARTNER_HOSTS` | string | Not set | Comma-separated list of approved antifraud destination hosts. Required when using antifraud. Read by app 2.2.0+; app 2.1.x ignores this. |
| `ANTIFRAUD_PARTNER_TOKEN_URLS` | string | Not set | Comma-separated list of approved OAuth token URLs. Required when antifraud routes use OAuth. Read by app 2.2.0+; app 2.1.x ignores this. |
| `ANTIFRAUD_ALLOWED_PRIVATE_HOSTS` | string | `""` (empty) | Comma-separated list of exact hosts (no port, no path) exempt from HTTPS/private-address checks. |

### Antifraud feature flags

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| `ANTIFRAUD_OUT_REVIEW_HOLD_ENABLED` | string | `"false"` | Hold outbound transfers sent to antifraud review. Requires schedule worker with `SCHEDULE_WORKER_INTERVAL` ≤ 30s. |
| `ANTIFRAUD_IN_CAUTELAR_ENABLED` | string | `"false"` | Enable inbound cautelar handling. Requires schedule worker with `SCHEDULE_WORKER_INTERVAL` ≤ 1m and Midaz ≥ 4.1.0. |

### Schedule worker interval

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| `schedule.configmap.SCHEDULE_WORKER_INTERVAL` | string | `"15m"` | Schedule worker polling interval. Must be ≤ 30s when `ANTIFRAUD_OUT_REVIEW_HOLD_ENABLED` is `"true"`, and ≤ 1m when `ANTIFRAUD_IN_CAUTELAR_ENABLED` is `"true"`. |

**Example values override:**

```yaml
pix:
  configmap:
    # Antifraud foundation (required when using antifraud)
    ANTIFRAUD_SECRETS_BACKEND: "aws"
    ANTIFRAUD_PARTNER_HOSTS: "antifraud.example.com"
    ANTIFRAUD_PARTNER_TOKEN_URLS: "https://auth.example.com/token"
    
    # Optional: private host allowlist
    ANTIFRAUD_ALLOWED_PRIVATE_HOSTS: ""
