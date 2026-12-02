# Helm Upgrade from v2.2.1 to v2.2.2

## Topics

- **[Upgrade notes](#upgrade-notes)**
  - [No functional changes](#no-functional-changes)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

---

## Upgrade notes

### No functional changes

| Setting | v2.2.1 | v2.2.2 |
|---------|---------|---------|
| Chart version | `2.2.1` | `2.2.2` |
| `appVersion` | `1.2.1` | `1.2.1` (unchanged) |
| `values.yaml` | No changes | No changes |
| Templates | No changes | No changes |

**What changed:**

This is a patch release that bumps the chart version from `2.2.1` to `2.2.2` with no changes to `values.yaml`, templates, or the default application image. The `appVersion` remains `1.2.1`.

**Why it matters:**

The rendered Kubernetes manifests are identical to v2.2.1. Pods will not restart during the upgrade. The migration Job will still run if `migrations.enabled: true` (the default), but no new migration files are included.

**Migration action:**

None required. This upgrade can be applied without any configuration changes or operational impact.

> **Note:** With `migrations.enabled: true`, the `br-jd-courier-migrate` Job runs as a `pre-upgrade` hook. Since the default image remains `1.2.1`, the Job applies only migrations that were pending in the database (e.g., from a previous failed upgrade or an install with migrations disabled).

---

## Preview changes before upgrading

```bash
helm diff upgrade br-jd-courier oci://ghcr.io/lerianstudio/br-jd-courier-helm --namespace br-jd-courier --version 2.2.2 -f values.yaml
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

---

## Command to upgrade

```bash
helm upgrade br-jd-courier oci://ghcr.io/lerianstudio/br-jd-courier-helm --namespace br-jd-courier --version 2.2.2 -f values.yaml
```
