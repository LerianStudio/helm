# Helm Upgrade from v11.9.0 to v11.9.1

## Topics

- **[Application version update](#application-version-update)**
  - [1. Midaz application upgraded to 4.7.0](#1-midaz-application-upgraded-to-470)
- **[Documentation updates](#documentation-updates)**
  - [1. Partition feature availability clarified](#1-partition-feature-availability-clarified)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Application version update

### 1. Midaz application upgraded to 4.7.0

The chart now deploys Midaz application version `4.7.0` (previously `4.6.0`). The `appVersion` in `Chart.yaml` and the default image tags for `ledger`, `tracer`, and both migration runners have been updated.

#### What changed

| Component | Setting | v11.9.0 default | v11.9.1 default |
|-----------|---------|-----------------|-----------------|
| Chart appVersion | `appVersion` | `4.6.0` | `4.7.0` |
| Ledger service | `ledger.image.tag` | `4.6.0` | `4.7.0` |
| Tracer service | `tracer.image.tag` | `4.6.0` | `4.7.0` |
| Ledger migrations | `midaz-ledger-migrations.image.tag` | `4.6.0` | `4.7.0` |
| Tracer migrations | `midaz-tracer-migrations.image.tag` | `4.6.0` | `4.7.0` |

#### Operational impact

- All Midaz pods (ledger, tracer) will roll once to pick up the new `4.7.0` image.
- The ledger migrations Job runs as a `pre-upgrade` hook and will use the `4.7.0` migration image.
- The tracer migrations Job runs as a `pre-upgrade` hook and will use the `4.7.0` migration image.
- The chart version label (`helm.sh/chart`) changes from `midaz-11.9.0` to `midaz-11.9.1`, which triggers a pod restart even if you override the image tags.

#### Action required

No action required if you use the default image tags. The upgrade automatically pulls the new `4.7.0` images.

If you explicitly set image tags in your values file, review whether you want to continue overriding them or adopt the new defaults:

```yaml
ledger:
  image:
    tag: "4.7.0"

tracer:
  image:
    tag: "4.7.0"

midaz-ledger-migrations:
  image:
    tag: 4.7.0

midaz-tracer-migrations:
  image:
    tag: 4.7.0
```

#### Verification after upgrade

Check the running image versions:

```bash
kubectl get deployment -n midaz -l app.kubernetes.io/name=midaz-ledger -o jsonpath='{.items[0].spec.template.spec.containers[0].image}'
kubectl get deployment -n midaz -l app.kubernetes.io/name=midaz-tracer -o jsonpath='{.items[0].spec.template.spec.containers[0].image}'
```

Both commands should return images tagged `4.7.0`.

## Documentation updates

### 1. Partition feature availability clarified

The inline documentation for the partition `convertIntention` and `archiveFloor` features has been updated to clarify that these commands are **not available** in the `4.7.0` release. They ship starting from the `4.8.0` line (`4.8.0-beta.1` and later).

#### What changed

The comments in `values.yaml` and the template helper logic in `_partition.tpl` previously indicated that `convert-intention` and `archive-floor` commands were available from certain `4.7.0-beta` tags, with exceptions for release candidates. The new documentation states that:

- The `4.7.0` release and all `4.7.0` release candidates do **not** include these commands.
- The `4.7.0` betas that had these commands are not supported.
- These commands are available starting from `4.8.0-0` (the `4.8.0` line).

**Before (v11.9.0):**

```yaml
ledger:
  partition:
    convertIntention:
      # ... (ledger tags >= 4.7.0-beta.97 except 4.7.0-rc.1 to 4.7.0-rc.3, which have no convert-intention command)
      enabled: false
    archiveFloor:
      # ... (ledger tags >= 4.7.0-beta.140 except 4.7.0-rc.1 to 4.7.0-rc.3, which have no archive-floor command)
      enabled: false
```

**After (v11.9.1):**

```yaml
ledger:
  partition:
    convertIntention:
      # ... (ledger tags >= 4.8.0-0; 4.7.0 and its release candidates have no convert-intention command)
      enabled: false
    archiveFloor:
      # ... (ledger tags >= 4.8.0-0; 4.7.0 and its release candidates have no archive-floor command)
      enabled: false
```

The template helpers `midaz.partitionConvertIntentionSupported` and `midaz.partitionArchiveFloorSupported` now check for `>=4.8.0-0` instead of the previous beta-specific logic.

#### Operational impact

- If you have `ledger.partition.convertIntention.enabled: true` or `ledger.partition.archiveFloor.enabled: true` in your values, the chart will **not** render the corresponding CronJobs when using the default `4.7.0` image tag.
- The template helpers prevent rendering these resources for unsupported versions, so no broken CronJobs are created.
- This is a documentation and validation change only. The actual partition runner and archive features remain unchanged from v11.9.0.

#### Action required

No action required. The partition conversion and archive floor features remain disabled by default (`enabled: false`).

> **Important:** Do not enable `ledger.partition.convertIntention.enabled` or `ledger.partition.archiveFloor.enabled` when using the `4.7.0` image. These features require a `4.8.0` or later image. If you need these features, wait for the `4.8.0` release and upgrade to a chart version that supports it.

## Preview changes before upgrading

```bash
helm diff upgrade midaz oci://registry-1.docker.io/lerianstudio/midaz-helm -n midaz --version 11.9.1
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade midaz oci://registry-1.docker.io/lerianstudio/midaz-helm -n midaz --version 11.9.1
```
