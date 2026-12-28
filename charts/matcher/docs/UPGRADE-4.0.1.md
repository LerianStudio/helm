# Helm Upgrade from v4.0.0 to v4.0.1

## Topics

- **[Fixes](#fixes)**
  - [ArgoCD sync-wave annotation correction](#argocd-sync-wave-annotation-correction)
  - [Migration hook cleanup policy](#migration-hook-cleanup-policy)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Fixes

### ArgoCD sync-wave annotation correction

**What changed:**

Chart v4.0.1 corrects the ArgoCD annotations on the migration Job and PreSync Secrets. The templates were using `argocd.argoproj.io/hook-weight`, which ArgoCD ignores when `argocd.argoproj.io/hook` is set. ArgoCD reads `argocd.argoproj.io/sync-wave` to order resources within a hook phase.

**Before (v4.0.0):**

```yaml
# templates/migrations/job.yaml
metadata:
  annotations:
    argocd.argoproj.io/hook: PreSync
    argocd.argoproj.io/hook-weight: "-1"
    argocd.argoproj.io/hook-delete-policy: BeforeHookCreation,HookSucceeded
```

```yaml
# templates/migrations/secrets.yaml
metadata:
  annotations:
    argocd.argoproj.io/hook: PreSync
    argocd.argoproj.io/hook-weight: "-2"
    argocd.argoproj.io/hook-delete-policy: BeforeHookCreation
```

```yaml
# templates/migrations/license-secret.yaml
metadata:
  annotations:
    argocd.argoproj.io/hook: PreSync
    argocd.argoproj.io/hook-weight: "-2"
    argocd.argoproj.io/hook-delete-policy: BeforeHookCreation
```

**After (v4.0.1):**

```yaml
# templates/migrations/job.yaml
metadata:
  annotations:
    argocd.argoproj.io/hook: PreSync
    argocd.argoproj.io/sync-wave: "-1"
    argocd.argoproj.io/hook-delete-policy: BeforeHookCreation,HookSucceeded
```

```yaml
# templates/migrations/secrets.yaml
metadata:
  annotations:
    argocd.argoproj.io/hook: PreSync
    argocd.argoproj.io/sync-wave: "-2"
    argocd.argoproj.io/hook-delete-policy: BeforeHookCreation,HookSucceeded,HookFailed
```

```yaml
# templates/migrations/license-secret.yaml
metadata:
  annotations:
    argocd.argoproj.io/hook: PreSync
    argocd.argoproj.io/sync-wave: "-2"
    argocd.argoproj.io/hook-delete-policy: BeforeHookCreation,HookSucceeded,HookFailed
```

| Resource | Annotation | v4.0.0 | v4.0.1 |
|----------|------------|--------|--------|
| Migration Job | Ordering | `argocd.argoproj.io/hook-weight: "-1"` | `argocd.argoproj.io/sync-wave: "-1"` |
| Migration Secrets | Ordering | `argocd.argoproj.io/hook-weight: "-2"` | `argocd.argoproj.io/sync-wave: "-2"` |
| License Secret | Ordering | `argocd.argoproj.io/hook-weight: "-2"` | `argocd.argoproj.io/sync-wave: "-2"` |

**Why it matters:**

In v4.0.0, ArgoCD ignored `hook-weight` and applied the PreSync resources in arbitrary order. This could cause the migration Job to start before the Secrets were created, leading to Job failures with missing credentials. Chart v4.0.1 uses the correct `sync-wave` annotation, ensuring the Secrets (wave -2) are created before the Job (wave -1).

**Migration:**

No operator action required. The corrected annotations take effect on the next `helm upgrade`. If you are using ArgoCD and have experienced migration Job failures due to missing Secrets, this fix resolves the race condition.

> **Note:** This fix only applies when `migrations.enabled=true` and you are deploying via ArgoCD. Helm-only deployments are unaffected because Helm applies resources in dependency order regardless of annotations.

### Migration hook cleanup policy

**What changed:**

Chart v4.0.1 adds `HookSucceeded` and `HookFailed` to the `argocd.argoproj.io/hook-delete-policy` annotation on the migration Secrets. This ensures ArgoCD deletes the Secrets when the PreSync operation completes, instead of leaving them until the next sync.

**Before (v4.0.0):**

```yaml
# templates/migrations/secrets.yaml
metadata:
  annotations:
    argocd.argoproj.io/hook-delete-policy: BeforeHookCreation
```

```yaml
# templates/migrations/license-secret.yaml
metadata:
  annotations:
    argocd.argoproj.io/hook-delete-policy: BeforeHookCreation
```

**After (v4.0.1):**

```yaml
# templates/migrations/secrets.yaml
metadata:
  annotations:
    argocd.argoproj.io/hook-delete-policy: BeforeHookCreation,HookSucceeded,HookFailed
```

```yaml
# templates/migrations/license-secret.yaml
metadata:
  annotations:
    argocd.argoproj.io/hook-delete-policy: BeforeHookCreation,HookSucceeded,HookFailed
```

| Resource | Annotation | v4.0.0 | v4.0.1 |
|----------|------------|--------|--------|
| Migration Secrets | Delete policy | `BeforeHookCreation` | `BeforeHookCreation,HookSucceeded,HookFailed` |
| License Secret | Delete policy | `BeforeHookCreation` | `BeforeHookCreation,HookSucceeded,HookFailed` |

**Why it matters:**

In v4.0.0, the PreSync Secrets persisted after the migration Job completed, exposing the PostgreSQL password until the next sync. Chart v4.0.1 deletes the Secrets immediately when the PreSync phase ends (success or failure), reducing the credential exposure window.

The updated template comments clarify that ArgoCD never deletes hooks between sync waves within the same operation, so the Job can still read the Secrets during wave -1 even though the Secrets are marked for deletion on success/failure.

**Migration:**

No operator action required. The updated delete policy takes effect on the next `helm upgrade`. Existing PreSync Secrets from v4.0.0 will be cleaned up according to the new policy on the next ArgoCD sync.

> **Note:** This change only affects ArgoCD deployments with `migrations.enabled=true`. The Secrets are not created when migrations are disabled or when deploying with Helm alone.

## Preview changes before upgrading

```bash
helm diff upgrade matcher oci://registry-1.docker.io/lerianstudio/matcher-helm --version 4.0.1 -n matcher
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade matcher oci://registry-1.docker.io/lerianstudio/matcher-helm --version 4.0.1 -n matcher
```
