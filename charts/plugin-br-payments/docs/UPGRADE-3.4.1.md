# Helm Upgrade from v3.4.0 to v3.4.1

## Topics

- **[Overview](#overview)**
- **[Fixes](#fixes)**
  - [1. PostgreSQL bootstrap job reliability](#1-postgresql-bootstrap-job-reliability)
- **[Migration Steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This guide covers the `plugin-br-payments` chart upgrade from `3.4.0` to `3.4.1`. This is a **patch release** that fixes a reliability issue in the PostgreSQL bootstrap job. The application version remains `1.8.0`; no application code changes are included in this chart release.

**Key changes:**

- **PostgreSQL bootstrap job** now correctly handles connection failures during database and role existence checks
- No configuration changes required; existing deployments upgrade without modification
- No pod restarts triggered (bootstrap job only runs on install or when explicitly enabled)

## Fixes

### 1. PostgreSQL bootstrap job reliability

The PostgreSQL bootstrap job (`templates/bootstrap-postgres.yaml`) previously used `psql -c` with variable interpolation for database and role existence checks. The `-c` flag does not support `:'var'` interpolation, causing the checks to fail silently and misinterpret connection errors as "object does not exist."

**What changed:**

The job now feeds SQL queries via stdin (using `printf | psql`) instead of `-c`, enabling proper variable interpolation and preserving `psql`'s exit status. Connection or authentication failures now abort the job immediately rather than being misread as missing objects.

**Template changes:**

**Before (v3.4.0):**

```yaml
DB_EXISTS=0
ROLE_EXISTS=0

if PGPASSWORD="$DB_ADMIN_PASSWORD" psql -At -v ON_ERROR_STOP=1 -v db="$APP_DB" -h "$DB_HOST" -p "$DB_PORT" -U "$DB_USER_ADMIN" -d "$DB_DATABASE" -c "SELECT 1 FROM pg_database WHERE datname=:'db'" | grep -q 1; then
  DB_EXISTS=1
fi
if PGPASSWORD="$DB_ADMIN_PASSWORD" psql -At -v ON_ERROR_STOP=1 -v role="$APP_ROLE" -h "$DB_HOST" -p "$DB_PORT" -U "$DB_USER_ADMIN" -d "$DB_DATABASE" -c "SELECT 1 FROM pg_roles WHERE rolname=:'role'" | grep -q 1; then
  ROLE_EXISTS=1
fi
```

**After (v3.4.1):**

```yaml
DB_EXISTS=0
ROLE_EXISTS=0

# psql interpolates :'var' only for stdin/-f input, NOT for -c, so
# the lookups are fed on stdin. Capturing the output (instead of
# piping into grep) keeps psql's exit status: a connection or auth
# failure aborts the job here rather than being misread as
# "object does not exist".
DB_LOOKUP=$(printf '%s\n' "SELECT 1 FROM pg_database WHERE datname=:'db'" | PGPASSWORD="$DB_ADMIN_PASSWORD" psql -At -v ON_ERROR_STOP=1 -v db="$APP_DB" -h "$DB_HOST" -p "$DB_PORT" -U "$DB_USER_ADMIN" -d "$DB_DATABASE")
if [ "$DB_LOOKUP" = "1" ]; then
  DB_EXISTS=1
fi
ROLE_LOOKUP=$(printf '%s\n' "SELECT 1 FROM pg_roles WHERE rolname=:'role'" | PGPASSWORD="$DB_ADMIN_PASSWORD" psql -At -v ON_ERROR_STOP=1 -v role="$APP_ROLE" -h "$DB_HOST" -p "$DB_PORT" -U "$DB_USER_ADMIN" -d "$DB_DATABASE")
if [ "$ROLE_LOOKUP" = "1" ]; then
  ROLE_EXISTS=1
fi
```

**Operational impact:**

- **Existing deployments:** No impact. The bootstrap job only runs on fresh installs or when `app.bootstrapPostgres.enabled` is explicitly set to `true` after the initial install.
- **New deployments:** The job now fails fast with a clear error message if PostgreSQL is unreachable or credentials are invalid, instead of silently proceeding and potentially creating duplicate objects.
- **Re-running the job:** If you manually trigger the bootstrap job (by deleting it and setting `app.bootstrapPostgres.enabled=true`), it will now correctly detect existing databases and roles even if the previous run failed mid-execution.

**Why this matters:**

In v3.4.0, if the PostgreSQL connection failed during the existence checks (e.g., due to network issues, incorrect credentials, or the database server being temporarily unavailable), the job would interpret the failure as "database does not exist" and attempt to create it. This could lead to:

- Duplicate creation attempts that fail with "already exists" errors
- Misleading job logs that suggest the database is missing when the real issue is connectivity
- Silent failures where the job completes but the database is not properly initialized

In v3.4.1, connection failures abort the job immediately with `psql`'s exit code, making the root cause visible in the job logs.

> **Note:** This fix only affects the bootstrap job. The application's own database connection logic is unchanged.

## Migration Steps

This upgrade requires no action from operators. The bootstrap job fix is transparent to existing deployments.

**Steps:**

1. **Upgrade the chart:**

```bash
helm upgrade my-payments oci://ghcr.io/lerianstudio/plugin-br-payments-helm --version 3.4.1 -n midaz-plugins -f your-values.yaml
```

2. **Verify the upgrade completed successfully:**

```bash
kubectl get pods -n midaz-plugins -l app.kubernetes.io/name=plugin-br-payments
```

3. **(Optional) If you need to re-run the bootstrap job** (e.g., to initialize a new database after a migration), delete the existing job and enable it in your values:

```bash
kubectl delete job -n midaz-plugins <release>-plugin-br-payments-bootstrap-postgres
```

```yaml
app:
  bootstrapPostgres:
    enabled: true
```

Then upgrade again:

```bash
helm upgrade my-payments oci://ghcr.io/lerianstudio/plugin-br-payments-helm --version 3.4.1 -n midaz-plugins -f your-values.yaml
```

The job will now correctly detect existing databases and roles, and fail fast if PostgreSQL is unreachable.

> **Important:** The bootstrap job is disabled by default after the initial install (`app.bootstrapPostgres.enabled` defaults to `true` on first install, then `false` on subsequent upgrades). Only re-enable it if you need to initialize a new database or repair a failed bootstrap.

## Preview changes before upgrading

```bash
helm diff upgrade my-payments oci://ghcr.io/lerianstudio/plugin-br-payments-helm --namespace midaz-plugins --version 3.4.1 -f your-values.yaml
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade my-payments oci://ghcr.io/lerianstudio/plugin-br-payments-helm --namespace midaz-plugins --version 3.4.1 -f your-values.yaml
```
