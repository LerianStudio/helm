# Helm Upgrade from v11.5.5 to v11.5.6

# Topics

- **[Application Version Upgrade](#application-version-upgrade)**
  - [1. Auth Service Image Update](#1-auth-service-image-update)
  - [2. Identity Service Image Update](#2-identity-service-image-update)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

# Application Version Upgrade

This release upgrades the plugin-access-manager application from version 3.26.0 to 3.27.0. Both auth and identity services receive new image tags.

## 1. Auth Service Image Update

**What changed:**

The auth service image tag has been updated from `3.26.0` to `3.27.0`.

| Setting | v11.5.5 | v11.5.6 |
|---------|---------|---------|
| `auth.image.tag` | `"3.26.0"` | `"3.27.0"` |
| Chart `appVersion` | `"3.26.0"` | `"3.27.0"` |

**Why this matters:**

This is an application version upgrade, not just a chart change. The new image may include bug fixes, security patches, or feature enhancements from the upstream plugin-auth repository. Review the application's release notes for version 3.27.0 to understand what changed in the auth service behavior.

**Migration steps:**

No configuration changes are required for the image tag update itself. The chart automatically sets the new tag.

> **Important:** If you have explicitly pinned `auth.image.tag` in your values, you must update it to `"3.27.0"` or remove the override to use the chart default.

**Example override (if needed):**

```yaml
auth:
  image:
    repository: ghcr.io/lerianstudio/plugin-auth
    tag: "3.27.0"
```

> **Note:** The chart default `auth.image.pullPolicy` is `Always`. Verify that your cluster can pull the new image from the configured registry before upgrading.

## 2. Identity Service Image Update

**What changed:**

The identity service image tag has been updated from `3.26.0` to `3.27.0`.

| Setting | v11.5.5 | v11.5.6 |
|---------|---------|---------|
| `identity.image.tag` | `"3.26.0"` | `"3.27.0"` |

**Why this matters:**

The identity service receives the same application version upgrade as auth. Both services must run compatible versions to maintain correct authentication and authorization flows.

**Migration steps:**

No configuration changes are required for the image tag update itself. The chart automatically sets the new tag.

> **Important:** If you have explicitly pinned `identity.image.tag` in your values, you must update it to `"3.27.0"` or remove the override to use the chart default.

**Example override (if needed):**

```yaml
identity:
  image:
    repository: ghcr.io/lerianstudio/plugin-identity
    tag: "3.27.0"
```

> **Note:** The chart default `identity.image.pullPolicy` is `Always`. Verify that your cluster can pull the new image from the configured registry before upgrading.

**Coordinated upgrade:**

Auth and identity are upgraded together in this release. Do not pin one service to `3.26.0` and the other to `3.27.0`. Mismatched versions may cause token validation failures, M2M authorization errors, or unexpected behavior in the authentication flow.

**Acceptance testing:**

After the upgrade completes, verify:

- Both auth and identity pods are Running and Ready without restart loops
- Existing users can sign in successfully
- M2M token issuance and validation work correctly
- SSO flows (if configured) complete end-to-end
- MFA challenges (if enabled) are presented and accepted

Check the pods' actual image digests to confirm the new version deployed:

```bash
kubectl get pods -n midaz-plugins -l app.kubernetes.io/name=plugin-access-manager -o jsonpath='{range .items[*]}{.metadata.name}{"\t"}{.spec.containers[0].image}{"\n"}{end}'
```

## Preview changes before upgrading

```bash
helm diff upgrade plugin-access-manager oci://registry-1.docker.io/lerianstudio/plugin-access-manager -n midaz-plugins --version 11.5.6
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade plugin-access-manager oci://registry-1.docker.io/lerianstudio/plugin-access-manager -n midaz-plugins --version 11.5.6
```
