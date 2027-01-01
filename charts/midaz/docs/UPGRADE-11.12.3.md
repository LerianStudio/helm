# Helm Upgrade from v11.12.2 to v11.12.3

## Topics

- **[Application Version Update](#application-version-update)**
  - [1. Midaz Application Version 4.9.0 to 4.10.0](#1-midaz-application-version-490-to-4100)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Application Version Update

### 1. Midaz Application Version 4.9.0 to 4.10.0

This chart version updates the Midaz application from v4.9.0 to v4.10.0. The upgrade affects the ledger service, tracer service, and their respective migration runners.

#### Image Tag Changes

| Component | v11.12.2 | v11.12.3 |
|-----------|----------|----------|
| `ledger.image.tag` | `4.9.0` | `4.10.0` |
| `tracer.image.tag` | `4.9.0` | `4.10.0` |
| `midaz-ledger-migrations.image.tag` | `4.9.0` | `4.10.0` |
| `midaz-tracer-migrations.image.tag` | `4.9.0` | `4.10.0` |

**Why this matters:**

This is a patch-level application version bump that updates all Midaz components to v4.10.0. The upgrade includes the ledger service, tracer service, and their dedicated migration runners. The migration Jobs will run as Helm `pre-upgrade` hooks (or Argo CD `Sync` hooks) before the Deployments roll out, ensuring the database schema is compatible with the new application version.

**Operational impact:**

- The upgrade will trigger a rolling update of the ledger and tracer Deployments
- Migration Jobs (`midaz-ledger-migrations` and `midaz-tracer-migrations`) will execute before the application pods start
- If migrations are disabled (`ledger.migrations.enabled: false` or `tracer.migrations.enabled: false`), you must apply the migration sets manually before upgrading
- The rollout follows standard Kubernetes rolling update behavior with the configured surge and unavailability settings

> **Note:** This is a standard application version update with no configuration changes or breaking changes. The upgrade process follows the normal Helm upgrade flow with pre-upgrade migration hooks.

> **Important:** If you have disabled automatic migrations, ensure you apply the v4.10.0 migration sets for both the ledger (onboarding and transaction sets) and tracer before running the upgrade.

#### Configuration Example

The default values already point to the new version. No changes to your `values.yaml` are required unless you have explicitly pinned the image tags:

```yaml
ledger:
  image:
    tag: "4.10.0"
  migrations:
    enabled: true  # Ensure migrations run automatically

tracer:
  image:
    tag: "4.10.0"
  migrations:
    enabled: true  # Ensure migrations run automatically

midaz-ledger-migrations:
  image:
    tag: 4.10.0

midaz-tracer-migrations:
  image:
    tag: 4.10.0
```

#### Action required

No action is required for most operators. The upgrade will proceed automatically with the new application version.

**If you have pinned image tags in your values:**

Remove or update any explicit image tag overrides in your `values.yaml` to allow the chart defaults to take effect:

```yaml
# Remove or update these if present in your values
ledger:
  image:
    tag: "4.10.0"  # Update from "4.9.0"

tracer:
  image:
    tag: "4.10.0"  # Update from "4.9.0"
```

**If you have disabled migrations:**

Apply the v4.10.0 migration sets manually before upgrading:

1. Apply the ledger onboarding and transaction migration sets
2. Apply the tracer migration set
3. Proceed with the Helm upgrade

## Preview changes before upgrading

```bash
helm diff upgrade midaz oci://registry-1.docker.io/lerianstudio/midaz-helm -n midaz --version 11.12.3
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade midaz oci://registry-1.docker.io/lerianstudio/midaz-helm -n midaz --version 11.12.3
```
