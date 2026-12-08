# Helm Upgrade from v11.7.1 to v11.8.0

## Topics

- **[Features](#features)**
  - [1. History maintenance credentials for partition jobs](#1-history-maintenance-credentials-for-partition-jobs)
- **[Configuration Reference](#configuration-reference)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Features

### 1. History maintenance credentials for partition jobs

This release adds optional maintenance credentials for the `ledger` and `tracer` partition jobs. These credentials allow the partition jobs to use a separate database user or service API key for history maintenance operations, isolating maintenance privileges from the application runtime.

#### What changed

The chart adds a new `maintenance` configuration block under `ledger.partition` and `tracer.partition`. The maintenance credentials are mounted only in the partition job pods, never in the application pods.

| Service | Setting | v11.7.1 | v11.8.0 |
|---------|---------|---------|---------|
| ledger | `ledger.partition.maintenance` | not present | added with 4 keys |
| tracer | `tracer.partition.maintenance` | not present | added with 4 keys |

The new configuration block for `ledger`:

```yaml
ledger:
  partition:
    maintenance:
      existingSecret: ""
      serviceApiKeyKey: MULTI_TENANT_MAINTENANCE_SERVICE_API_KEY
      userKey: DB_TRANSACTION_MAINTENANCE_USER
      passwordKey: DB_TRANSACTION_MAINTENANCE_PASSWORD
```

The new configuration block for `tracer`:

```yaml
tracer:
  partition:
    maintenance:
      existingSecret: ""
      serviceApiKeyKey: MULTI_TENANT_MAINTENANCE_SERVICE_API_KEY
      userKey: DB_MAINTENANCE_USER
      passwordKey: DB_MAINTENANCE_PASSWORD
```

#### How it works

The partition template (`_partition.tpl`) now calls a new helper `midaz.partitionMaintenanceEnv` that injects environment variables from the maintenance secret when `existingSecret` is set.

**Multi-tenant mode** (`MULTI_TENANT_ENABLED=true`):
- The partition job receives `MULTI_TENANT_MAINTENANCE_SERVICE_API_KEY` from the secret
- The key is the Tenant Manager API key for the `<APPLICATION_NAME>-maintenance` service

**Single-tenant mode** (`MULTI_TENANT_ENABLED=false`):
- The partition job receives database credentials:
  - For `ledger`: `DB_TRANSACTION_MAINTENANCE_USER` and `DB_TRANSACTION_MAINTENANCE_PASSWORD`
  - For `tracer`: `DB_MAINTENANCE_USER` and `DB_MAINTENANCE_PASSWORD`

When `existingSecret` is empty (the default), the partition jobs continue to use the application's own credentials.

#### New configuration fields

| Field | Default | Description |
|-------|---------|-------------|
| `ledger.partition.maintenance.existingSecret` | `""` | Name of the Secret containing maintenance credentials for ledger partition jobs |
| `ledger.partition.maintenance.serviceApiKeyKey` | `MULTI_TENANT_MAINTENANCE_SERVICE_API_KEY` | Secret key for the Tenant Manager API key (multi-tenant mode) |
| `ledger.partition.maintenance.userKey` | `DB_TRANSACTION_MAINTENANCE_USER` | Secret key for the maintenance database user (single-tenant mode) |
| `ledger.partition.maintenance.passwordKey` | `DB_TRANSACTION_MAINTENANCE_PASSWORD` | Secret key for the maintenance database password (single-tenant mode) |
| `tracer.partition.maintenance.existingSecret` | `""` | Name of the Secret containing maintenance credentials for tracer partition jobs |
| `tracer.partition.maintenance.serviceApiKeyKey` | `MULTI_TENANT_MAINTENANCE_SERVICE_API_KEY` | Secret key for the Tenant Manager API key (multi-tenant mode) |
| `tracer.partition.maintenance.userKey` | `DB_MAINTENANCE_USER` | Secret key for the maintenance database user (single-tenant mode) |
| `tracer.partition.maintenance.passwordKey` | `DB_MAINTENANCE_PASSWORD` | Secret key for the maintenance database password (single-tenant mode) |

#### Operational impact

- Application pods (`ledger`, `tracer` Deployments) do not receive the maintenance credentials. Only partition jobs receive them.
- The default behavior is unchanged. When `existingSecret` is empty, partition jobs use the same credentials as the application.
- Pods do not roll unless you change other values. The maintenance configuration only affects partition jobs, which run on-demand or on schedule.
- The ledger migrations Job runs as a `pre-upgrade` hook on every upgrade, including this one.

#### Action required

##### Scenario 1: You do not use separate maintenance credentials

No action required. The default `existingSecret: ""` keeps the current behavior.

##### Scenario 2: You want to use separate maintenance credentials

###### Step 1: Create the maintenance secret

**Multi-tenant mode:**

Create a secret with the Tenant Manager API key for the maintenance service:

```bash
kubectl create secret generic midaz-ledger-maintenance \
  --from-literal=MULTI_TENANT_MAINTENANCE_SERVICE_API_KEY=your-api-key-here \
  -n midaz
```

```bash
kubectl create secret generic midaz-tracer-maintenance \
  --from-literal=MULTI_TENANT_MAINTENANCE_SERVICE_API_KEY=your-api-key-here \
  -n midaz
```

**Single-tenant mode:**

Create a secret with the maintenance database credentials:

```bash
kubectl create secret generic midaz-ledger-maintenance \
  --from-literal=DB_TRANSACTION_MAINTENANCE_USER=maintenance_user \
  --from-literal=DB_TRANSACTION_MAINTENANCE_PASSWORD=maintenance_password \
  -n midaz
```

```bash
kubectl create secret generic midaz-tracer-maintenance \
  --from-literal=DB_MAINTENANCE_USER=maintenance_user \
  --from-literal=DB_MAINTENANCE_PASSWORD=maintenance_password \
  -n midaz
```

###### Step 2: Update your values file

Add the maintenance configuration to your values:

```yaml
ledger:
  partition:
    maintenance:
      existingSecret: midaz-ledger-maintenance

tracer:
  partition:
    maintenance:
      existingSecret: midaz-tracer-maintenance
```

If your secret uses different key names, override the key fields:

```yaml
ledger:
  partition:
    maintenance:
      existingSecret: my-custom-secret
      userKey: CUSTOM_USER_KEY
      passwordKey: CUSTOM_PASSWORD_KEY
```

###### Step 3: Upgrade the chart

Follow the [Command to upgrade](#command-to-upgrade) section below.

#### Verification after upgrade

Check that the next partition job receives the maintenance credentials. Trigger an on-demand partition job or wait for the scheduled run, then inspect the job's environment:

```bash
kubectl get job -n midaz -l app.kubernetes.io/component=partition-ledger --sort-by=.metadata.creationTimestamp | tail -1
```

```bash
kubectl describe job -n midaz <job-name> | grep -A 20 "Environment:"
```

For multi-tenant mode, verify `MULTI_TENANT_MAINTENANCE_SERVICE_API_KEY` is present. For single-tenant mode, verify `DB_TRANSACTION_MAINTENANCE_USER` and `DB_TRANSACTION_MAINTENANCE_PASSWORD` (ledger) or `DB_MAINTENANCE_USER` and `DB_MAINTENANCE_PASSWORD` (tracer) are present.

## Configuration Reference

The new `maintenance` block is available under `ledger.partition` and `tracer.partition`:

```yaml
ledger:
  partition:
    maintenance:
      # -- Existing Secret with the history maintenance credential, mounted in the partition
      # jobs only (never in the application pods). Empty renders nothing: the jobs keep the application login.
      existingSecret: ""
      # -- Key of the Tenant Manager API key of the `<APPLICATION_NAME>-maintenance` service
      # (multi-tenant mode: MULTI_TENANT_ENABLED=true)
      serviceApiKeyKey: MULTI_TENANT_MAINTENANCE_SERVICE_API_KEY
      # -- Key of the maintenance database user (single-tenant mode), mounted as DB_TRANSACTION_MAINTENANCE_USER
      userKey: DB_TRANSACTION_MAINTENANCE_USER
      # -- Key of the maintenance database password (single-tenant mode), mounted as DB_TRANSACTION_MAINTENANCE_PASSWORD
      passwordKey: DB_TRANSACTION_MAINTENANCE_PASSWORD

tracer:
  partition:
    maintenance:
      # -- Existing Secret with the history maintenance credential, mounted in the partition
      # jobs only (never in the application pods). Empty renders nothing: the jobs keep the application login.
      existingSecret: ""
      # -- Key of the Tenant Manager API key of the `<APPLICATION_NAME>-maintenance` service
      # (multi-tenant mode: MULTI_TENANT_ENABLED=true)
      serviceApiKeyKey: MULTI_TENANT_MAINTENANCE_SERVICE_API_KEY
      # -- Key of the maintenance database user (single-tenant mode), mounted as DB_MAINTENANCE_USER
      userKey: DB_MAINTENANCE_USER
      # -- Key of the maintenance database password (single-tenant mode), mounted as DB_MAINTENANCE_PASSWORD
      passwordKey: DB_MAINTENANCE_PASSWORD
```

## Preview changes before upgrading

```bash
helm diff upgrade midaz oci://registry-1.docker.io/lerianstudio/midaz-helm -n midaz --version 11.8.0
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade midaz oci://registry-1.docker.io/lerianstudio/midaz-helm -n midaz --version 11.8.0
```
