<!-- {% raw %} -->
# Helm Upgrade from v11.4.1 to v11.4.2

# Topics

- **[Application Version Update](#application-version-update)**
  - [1. Auth and Identity Image Tags](#1-auth-and-identity-image-tags)
- **[Template Changes](#template-changes)**
  - [1. Database Secret Reference Formatting](#1-database-secret-reference-formatting)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

# Application Version Update

### 1. Auth and Identity Image Tags

This release updates the default application version from **3.22.1** to **3.23.0** for both auth and identity services.

**What changed:**

| Component | v11.4.1 | v11.4.2 |
|-----------|---------|---------|
| Chart version | 11.4.1 | 11.4.2 |
| Application version (`appVersion`) | 3.22.1 | 3.23.0 |
| `auth.image.tag` | 3.22.1 | 3.23.0 |
| `identity.image.tag` | 3.22.1 | 3.23.0 |

**Why this matters:**

This is an application version bump. While the chart bump type is `patch`, the application moves from 3.22.1 to 3.23.0, which is a minor version increment in the application's own versioning. Operators should review the application's release notes for 3.23.0 to understand behavioral changes, new features, or bug fixes included in this version.

**Who is affected:**

- Installations that rely on the chart's default image tags (no explicit `auth.image.tag` or `identity.image.tag` override)
- Installations that pin to `appVersion` through automation or policy

**Migration steps:**

1. **Review application release notes:** Check the plugin-access-manager application repository for changes between 3.22.1 and 3.23.0. Look for:
   - New environment variables or configuration requirements
   - Behavioral changes in authentication, authorization, or MFA flows
   - Database migration requirements
   - Breaking changes in API contracts or token validation

2. **Verify image availability:** Confirm that your cluster can pull the new images:

```bash
kubectl run --rm -it --restart=Never --image=ghcr.io/lerianstudio/plugin-auth:3.23.0 test-auth -- /bin/sh -c "exit"
kubectl run --rm -it --restart=Never --image=ghcr.io/lerianstudio/plugin-identity:3.23.0 test-identity -- /bin/sh -c "exit"
```

3. **Preserve explicit image overrides:** If you have pinned image tags in your values, they remain effective:

```yaml
# Your existing override remains active
auth:
  image:
    tag: "3.22.1"

identity:
  image:
    tag: "3.22.1"
```

To adopt the new default, remove the override or update it explicitly:

```yaml
# Option 1: Remove override to use chart default (3.23.0)
auth:
  image:
    repository: ghcr.io/lerianstudio/plugin-auth
    pullPolicy: Always
    # tag removed - chart default applies

identity:
  image:
    repository: ghcr.io/lerianstudio/plugin-identity
    pullPolicy: Always
    # tag removed - chart default applies

# Option 2: Explicitly set to 3.23.0
auth:
  image:
    tag: "3.23.0"

identity:
  image:
    tag: "3.23.0"
```

4. **Test in a non-production environment:** Deploy the new version to a staging or development environment first. Verify:
   - Pods start successfully without crash-loops
   - Authentication and authorization flows work as expected
   - MFA enrollment and challenges complete successfully
   - SSO integrations (if configured) continue to function
   - M2M token issuance and validation work correctly
   - Database migrations (if any) complete without errors

5. **Back up before production upgrade:** Take a tested database backup before upgrading production. The application's migration init container runs automatically in the Caradhras deployment.

> **Important:** Application version 3.23.0 may include database migrations. Review the Caradhras deployment's `migrate` init container logs after upgrade to confirm successful migration completion.

# Template Changes

### 1. Database Secret Reference Formatting

**What changed:**

The `auth-database.auth.existingSecret` value template was reformatted for readability. The logic and rendered output are identical.

**Before (v11.4.1):**

```yaml
auth-database:
  auth:
    existingSecret: '{{ if eq .Chart.Name "auth-database" }}{{ include "common.names.fullname"
      . }}{{ end }}'
```

**After (v11.4.2):**

```yaml
auth-database:
  auth:
    existingSecret: '{{ if eq .Chart.Name "auth-database" }}{{ include "common.names.fullname" . }}{{ end }}'
```

**Why this matters:**

This is a cosmetic change only. The template expression was split across two lines in v11.4.1 and is now on a single line in v11.4.2. The rendered Secret name and the database password resolution logic are unchanged.

**Who is affected:**

No one. This change does not affect:
- The Secret name used by the bundled PostgreSQL subchart
- The database password resolution for auth and identity services
- Existing overrides of `auth-database.auth.existingSecret`

**Migration steps:**

No action required. If you have an explicit override of `auth-database.auth.existingSecret`, it continues to work as before.

## Preview changes before upgrading

```bash
helm diff upgrade plugin-access-manager oci://registry-1.docker.io/lerianstudio/plugin-access-manager -n midaz-plugins --version 11.4.2
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade plugin-access-manager oci://registry-1.docker.io/lerianstudio/plugin-access-manager -n midaz-plugins --version 11.4.2
```
<!-- {% endraw %} -->
