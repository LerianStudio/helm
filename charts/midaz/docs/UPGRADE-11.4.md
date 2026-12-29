# Helm Upgrade from v11.3.0 to v11.4.0

## Topics

- **[Application version bump to 4.6.0](#application-version-bump-to-460)**
- **[New configuration flag](#new-configuration-flag)**
  - [1. TRANSACTION_FEE_ITEMS_ENABLED](#1-transaction_fee_items_enabled)
- **[Configuration reference](#configuration-reference)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Application version bump to 4.6.0

This release updates the Midaz application images from `4.5.1` to `4.6.0` for the `ledger`, `tracer`, and their migration runners. The chart version increments from `11.3.0` to `11.4.0`.

### What changed

| Setting | v11.3.0 | v11.4.0 |
|---------|---------|---------|
| `appVersion` | `4.5.1` | `4.6.0` |
| `ledger.image.tag` | `4.5.1` | `4.6.0` |
| `tracer.image.tag` | `4.5.1` | `4.6.0` |
| `midaz-ledger-migrations.image.tag` | `4.5.1` | `4.6.0` |
| `midaz-tracer-migrations.image.tag` | `4.5.1` | `4.6.0` |

The `crm` service image tag is not changed in this release.

The migration Jobs take their tag from `ledger.migrations.image.tag` (or `tracer.migrations.image.tag`), then `ledger.image.tag` (or `tracer.image.tag`), then `appVersion`. The templates do not read the top-level `midaz-ledger-migrations` and `midaz-tracer-migrations` keys.

> **Important:** If your values pin `ledger.image.tag` or `tracer.image.tag`, the pin wins over the new default, and the migration Jobs follow it. Set the pin to `4.6.0` or remove it.

### Operational impact

- **Pod restarts:** `midaz-ledger` and `midaz-tracer` roll once for the new image. `midaz-crm` also rolls with the same image: its ConfigMap and Secret carry the `helm.sh/chart` label, so the `checksum/config` and `checksum/secret` annotations change. The pod templates do not carry `helm.sh/chart`. The bundled Valkey, PostgreSQL, MongoDB and RabbitMQ pods do not roll.
- **Hooks on `helm upgrade`:** Helm runs these hooks before it applies the Deployments. A failed or timed-out hook stops the upgrade before the new pods start.
  1. Weight `-1`: RabbitMQ definitions ConfigMap.
  2. Weight `0`: RabbitMQ bootstrap Job, `midaz-ledger-migrations-4.6.0`, and `midaz-tracer-migrations-4.6.0-<hash>` when the tracer is on.
  3. Weight `5`: license hook Secret, only with `ledger.secrets.LICENSE_KEY`.
  4. Weight `10`: `midaz-ledger-partition-reconcile-4.6.0`, which runs `reconcile-indexes --tolerate-unavailable` with `activeDeadlineSeconds: 1800`.
- **Migrations:** Check the Midaz 4.6.0 release notes for any new migrations. The migration Jobs will apply them during the upgrade hook phase.
- **Reconcile Job:** the Job name carries the image tag, so it runs again on this upgrade. The build time grows with the `transaction` table, so keep `--timeout 35m` as in [Command to upgrade](#command-to-upgrade).
- **Schedule:** the `midaz-ledger-partition` CronJob uses the `4.6.0` image from its next run.
- **Rollback:** If 4.6.0 adds migrations, a Helm rollback to 11.3.0 may require a database restore. Verify the migration set before planning rollback procedures. Read [Going back below ledger 4.6.0](#going-back-below-ledger-460) first.

### Action required

No values change is required for the version bump itself. Check any image tag pin in your values and review the new configuration flag below.

### Verification after upgrade

Check that the new image tags are running:

```bash
kubectl get deployment -n midaz midaz-ledger -o jsonpath='{.spec.template.spec.containers[0].image}'
kubectl get deployment -n midaz midaz-tracer -o jsonpath='{.spec.template.spec.containers[0].image}'
```

Both commands should return images tagged with `4.6.0`.

Check the CronJob image:

```bash
kubectl get cronjob -n midaz midaz-ledger-partition -o jsonpath='{.spec.jobTemplate.spec.template.spec.containers[0].image}'
```

Check that the release is `deployed`:

```bash
helm status midaz -n midaz
```

The migration and reconcile Jobs are hooks with `hook-delete-policy: before-hook-creation,hook-succeeded`, so Helm deletes them when they succeed. After a successful upgrade, this command returns `No resources found`:

```bash
kubectl get job -n midaz -l 'app.kubernetes.io/name in (midaz-ledger-migrations,midaz-tracer-migrations,midaz-ledger-partition-reconcile)'
```

A Job that this command lists failed or still runs. Read its logs before you retry the upgrade.

## New configuration flag

### 1. TRANSACTION_FEE_ITEMS_ENABLED

Chart 11.4.0 adds `TRANSACTION_FEE_ITEMS_ENABLED` to the ledger ConfigMap, with a rendered default of `"false"`. This environment variable controls whether the ledger records the list of fees it evaluated for each `/v2` direct create and hold. It does not turn fee charging on or off.

#### What changed

**Before (v11.3.0):**

The ledger ConfigMap did not include `TRANSACTION_FEE_ITEMS_ENABLED`. Ledger 4.5.1 has no such setting and cannot record fee lists.

**After (v11.4.0):**

```yaml
data:
  TRANSACTION_FEE_ITEMS_ENABLED: "false"
```

The ledger ConfigMap now explicitly sets this flag. The default `"false"` preserves the existing behavior: the ledger charges the configured fees and records no fee list.

#### Configuration reference

| Flag | Default | Description |
|------|---------|-------------|
| `TRANSACTION_FEE_ITEMS_ENABLED` | `"false"` | When `"true"`, the ledger records one item per fee it evaluated, and the `/v2` create and read by ID return them in `fees`. When `"false"`, new transactions are charged the same fees and answer `fees.recorded: false`. Lists already recorded stay readable. An invalid value stops the boot. |

#### Operational impact

- **Default behavior:** With the default `"false"`, the ledger continues to operate as it did in 11.3.0. No client-facing behavior changes.
- **Pod restart:** Adding this ConfigMap key changes the `midaz-ledger` pod template checksum, triggering a rollout when you upgrade to 11.4.0.
- **Turning the flag on:** the ledger writes a fee list to the fees MongoDB for each new `/v2` direct create or hold that evaluated at least one fee. A create that evaluated none, or whose fees were skipped, records nothing and still answers `fees.recorded: false`. A transaction with more than 10,000 fee items is refused with `0515`, and the items count toward the size limits of an atomic batch or a cross-ledger request (`0516`).

#### Action required

No action is required to preserve existing behavior. The default `"false"` maintains compatibility with 11.3.0.

To record the fee lists, wait until every ledger pod of every role runs 4.6.0 or later. Then add this override to your values:

```yaml
ledger:
  configmap:
    TRANSACTION_FEE_ITEMS_ENABLED: "true"
```

> **Important:** Charts 11.4.0 to 11.12.0 do not accept this key in `ledger.configmap`: the render fails with `invalid propertyName 'TRANSACTION_FEE_ITEMS_ENABLED'`. Use a later chart release, which is a separate upgrade: see the note below. If you set the key in `ledger.extraEnvVars` instead, these charts render it twice in the same ConfigMap. Helm takes the last value, which is yours, but Kustomize refuses the duplicate, so a post-renderer or a Helmfile release with patches fails. Later charts render the key once and `ledger.extraEnvVars` takes precedence over `ledger.configmap`.

> **Note:** A chart after 11.12.0 also moves the ledger, the tracer and their migration Jobs to newer images, unless you pin the tags. Check the image tags of the target chart and read every upgrade guide in between, in particular [11.11.1](UPGRADE-11.11.1.md) for the PostgreSQL lock setting and [11.12](UPGRADE-11.12.md) for the auth host.

> **Warning:** Pods older than 4.6.0 refuse a transaction record that carries a fee list, on the Lua engine after the money moved. Do not turn the flag on while such pods still run.

#### Going back below ledger 4.6.0

To stop recording fee lists, turn the flag off and stay on 4.6.0 or later. That is always safe, and the lists already recorded stay readable.

Going back to 4.5.x is not a routine rollback. 4.6.0 stores data that 4.5.x misreads, whether or not the flag was ever on. Do not go back when any of these applies to any tenant:

- **`received` fees:** an account plan version, in effect or scheduled, has a fee with `trigger.direction` `received`. 4.5.x charges it to the sending account, or refuses the transaction with `0548`. Publish versions without `received` fees while every pod still runs 4.6.0 or later, and wait until they are in effect.
- **`rounding`:** an account plan version, in effect or scheduled, has a `rounding`. 4.5.x charges its fees unrounded, and the API cannot remove a stored `rounding`. Stay on 4.6.0 or later while an account uses that plan.
- **History archive:** `SELECT count(*) FROM partition_archive_unit WHERE format_version >= 6` does not answer 0. Suspend the archive CronJob and let an active run finish before you count, even if archiving is off now. 4.6.0 and later write every unit at format 6 or later. 4.5.x answers those transactions without their fee lists, and its runner stops on the unit or archives later days without the lists.

If none applies and `TRANSACTION_FEE_ITEMS_ENABLED` was ever on, turn it off on every pod. Then check every tenant, in this order:

1. **Lua engine, records in transit:** the recovery hashes `engine:{transactions}:recover` and `backup_queue:{transactions}` are empty, and no quarantine entry is unresolved. In multi-tenant mode both hash names carry the tenant prefix, `tenant:<tenant-id>:`, with a UUID in lowercase and without dashes. Without the prefix, `HLEN` reads a key that does not exist and answers 0.
2. **Both engines, holds:** every hold created since the flag was first turned on is committed or canceled, with or without a fee list.
3. **Lua engine, retained records:** after checks 1 and 2 both pass, wait the longest `X-TTL` in use (at most 604,800 seconds) plus 10 seconds for one cleanup pass. Then repeat check 1. Until then, a finished transaction keeps its record with the fee list, and an older pod can fail to commit, cancel, revert or read it.
4. **PostgreSQL engine, external work:** every `transaction_external_work` row of any kind created since the flag was first turned on is `PUBLISHED`. A `PENDING`, `PROCESSING`, `FAILED` or `INVALID` row blocks the rollback.

## Configuration reference

The following table lists all new configuration keys introduced in this release:

| Value path | Default | Description |
|------------|---------|-------------|
| `ledger.configmap.TRANSACTION_FEE_ITEMS_ENABLED` | `"false"` | Records the list of fees evaluated for each `/v2` direct create and hold. Settable in chart releases after 11.12.0. |

To override the default, include the key in your values file:

```yaml
ledger:
  configmap:
    TRANSACTION_FEE_ITEMS_ENABLED: "false"
```

## Preview changes before upgrading

```bash
helm diff upgrade midaz oci://registry-1.docker.io/lerianstudio/midaz-helm -n midaz --version 11.4.0
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade midaz oci://registry-1.docker.io/lerianstudio/midaz-helm -n midaz --version 11.4.0 --timeout 35m
```

With no `-f` and no `--set`, Helm reuses the values of the current release with the 11.4.0 chart defaults. `--timeout 35m` lets Helm wait for the reconcile hook up to its 1800 s deadline. Adjust it if you change `ledger.partition.reconcile.activeDeadlineSeconds`.

> **Warning:** Do not add `--reuse-values`. It renders with the 11.3.0 chart defaults, so `ledger.image.tag` and `tracer.image.tag` stay on `4.5.1`.
