# Helm Upgrade from v1.3.2 to v1.3.3

This guide covers the upgrade of the `system-facts` Helm chart from version **1.3.2** to **1.3.3**. This is a patch release that adds Helm hook annotations to the migrations Job to fix immutability errors during plain Helm upgrades.

---

## Topics

- **[Overview](#overview)**
- **[Fixes](#fixes)**
  - [Migrations Job Immutability](#migrations-job-immutability)
- **[Migration Steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

---

## Overview

Version **1.3.3** adds `helm.sh/hook` and `helm.sh/hook-delete-policy` annotations to the migrations Job template. There are no changes to:

- Values schema or defaults
- Application version or image tags
- Dependencies or subcharts
- Any other template files (Deployments, Services, ConfigMaps, etc.)

This release fixes a plain Helm upgrade failure when the migrations Job is enabled (`migrations.enabled: true`). The upgrade rolls no pods and changes no runtime configuration. If you do not enable migrations (`migrations.enabled` defaults to `false`), this release has no operational impact.

---

## Fixes

### Migrations Job Immutability

**What changed:**

The migrations Job template now includes Helm hook annotations alongside the existing ArgoCD hook annotations:

**Before (v1.3.2):**

```yaml
metadata:
  annotations:
    argocd.argoproj.io/hook: Sync
    argocd.argoproj.io/hook-delete-policy: BeforeHookCreation,HookSucceeded
```

**After (v1.3.3):**

```yaml
metadata:
  annotations:
    argocd.argoproj.io/hook: Sync
    argocd.argoproj.io/hook-delete-policy: BeforeHookCreation,HookSucceeded
    helm.sh/hook: post-install,post-upgrade
    helm.sh/hook-delete-policy: before-hook-creation,hook-succeeded
```

**Why it matters:**

Without a `helm.sh/hook` annotation, a plain `helm upgrade` patches the Job in place. Any change to the Job's pod template (the `helm.sh/chart` label changes on every chart bump, the runner image tag changes on every app bump) is refused by Kubernetes: a Job's `spec.template` is immutable. The upgrade fails with:

```
Error: UPGRADE FAILED: cannot patch "system-facts-migrations" with kind Job: Job.batch "system-facts-migrations" is invalid: spec.template: Invalid value: core.PodTemplateSpec{...}: field is immutable
```

With the `helm.sh/hook` annotation, Helm recreates the Job instead of patching it, so the upgrade succeeds.

**Operational impact:**

- **ArgoCD users:** No change. ArgoCD ignores `helm.sh/hook` when its own hook annotation is present, so the Job continues to run as a Sync hook with the `BeforeHookCreation` delete policy.
- **Plain Helm users:** The Job now runs as a `post-install,post-upgrade` hook with the `before-hook-creation` delete policy. Helm deletes any previous Job before creating the new one, then runs it after the release's Secret is applied. This matches the ArgoCD Sync phase behavior.

**Hook timing:**

The hooks are `post-install` and `post-upgrade`, not `pre-*`, because the Job reads `POSTGRES_PASSWORD` from a Secret this chart renders. A `pre-*` hook would run before the new Secret is applied, so the README's password rotation workflow (ALTER ROLE, then set a new `system-facts.secrets.POSTGRES_PASSWORD` and `helm upgrade`) would fail: the hook would read the previous release's password, the database connection would fail, and the upgrade would abort before the new Secret lands.

> **Note:** If `migrations.enabled` is `false` (the default), the Job is not rendered, so this change has no effect.

---

## Migration Steps

No values changes are required. The upgrade can be applied directly.

### Step 1: Verify current deployment

Confirm your current chart version:

```bash
helm list -n system-facts
```

The `CHART` column should show `system-facts-helm-1.3.2`.

### Step 2: Apply the upgrade

Upgrade to version `1.3.3` using your existing values:

```bash
helm upgrade system-facts oci://ghcr.io/lerianstudio/system-facts-helm \
  --version 1.3.3 \
  --namespace system-facts \
  --reuse-values
```

> **Note:** The `--reuse-values` flag preserves your existing configuration. No values changes are required for this upgrade.

### Step 3: Verify the upgrade

Confirm the chart version was updated:

```bash
helm list -n system-facts
```

The `CHART` column should show `system-facts-helm-1.3.3`.

Verify that all pods remain healthy:

```bash
kubectl get pods -n system-facts
```

> **Note:** Since no Deployment or StatefulSet templates changed, Kubernetes will not recreate any pods. The upgrade completes immediately without rolling restarts.

If migrations are enabled, verify the Job completed successfully:

```bash
kubectl get jobs -n system-facts
kubectl logs -n system-facts job/system-facts-migrations
```

> **Note:** The Job is removed when it succeeds (`hook-succeeded` delete policy, and `ttlSecondsAfterFinished` defaults to `600`), so a missing Job after a successful upgrade is expected.

---

## Preview changes before upgrading

```bash
helm diff upgrade system-facts oci://ghcr.io/lerianstudio/system-facts-helm --namespace system-facts --version 1.3.3
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

---

## Command to upgrade

```bash
helm upgrade system-facts oci://ghcr.io/lerianstudio/system-facts-helm --namespace system-facts --version 1.3.3
```
