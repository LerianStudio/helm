# Helm Upgrade from v2.2.2 to v2.2.3

## Topics

- **[Overview](#overview)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

---

## Overview

This is a **patch version bump** with no functional changes. The chart version has been incremented from `2.2.2` to `2.2.3`, but no changes were made to:

- Application version (`appVersion` remains `1.2.1`)
- Default values (`values.yaml` is unchanged)
- Kubernetes manifests (no template changes)
- Configuration options or behavior

| Setting | v2.2.2 | v2.2.3 |
|---------|---------|---------|
| Chart version | `2.2.2` | `2.2.3` |
| `appVersion` | `1.2.1` | `1.2.1` |
| `jd-courier.image.tag` | `1.2.1` | `1.2.1` |

**What changed:**

Only the chart version metadata in `Chart.yaml` was updated. This is an administrative version bump with no operational impact.

**Why it matters:**

This upgrade has **no operational impact**. The rendered Kubernetes manifests are identical to v2.2.2. If you are using the default image tag (not overriding `jd-courier.image.tag`), your pods will continue running the same `1.2.1` application image.

**Migration action:**

None required. The upgrade is a no-op from a deployment perspective.

> **Note:** This type of version bump typically indicates a chart repository or CI/CD pipeline change that required a new chart version to be published, but no user-facing changes were made.

---

## Preview changes before upgrading

```bash
helm diff upgrade br-jd-courier oci://ghcr.io/lerianstudio/br-jd-courier-helm --namespace br-jd-courier --version 2.2.3
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

---

## Command to upgrade

```bash
helm upgrade br-jd-courier oci://ghcr.io/lerianstudio/br-jd-courier-helm --namespace br-jd-courier --version 2.2.3
```
