# Helm Upgrade from v1.2.1 to v1.2.2

## Topics

- **[Release scope](#release-scope)**
- **[Image tag changes](#image-tag-changes)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Release scope

Chart 1.2.2 updates `appVersion` from `1.6.0` to `1.6.1` and explicitly sets default image tags for all four components (manager, worker, migrations, and mock STA server) to `1.6.1`. Previously, these tags defaulted to empty strings, causing the chart to fall back to `appVersion`. This release makes the defaults explicit in `values.yaml` while maintaining the same effective behavior for installations that did not override image tags.

The chart's configuration schema, workload templates, and resource definitions remain unchanged. This is a patch release that only updates application image versions.

## Image tag changes

All four component image tags have been changed from empty string (implicit `appVersion` fallback) to explicit `1.6.1`:

| Component | Setting | v1.2.1 | v1.2.2 |
|-----------|---------|--------|--------|
| Manager | `manager.image.tag` | `""` (falls back to `1.6.0`) | `"1.6.1"` |
| Worker | `worker.image.tag` | `""` (falls back to `1.6.0`) | `"1.6.1"` |
| Migrations | `migrations.image.tag` | `""` (falls back to `1.6.0`) | `"1.6.1"` |
| Mock STA | `mockSta.image.tag` | `""` (falls back to `1.6.0`) | `"1.6.1"` |

### Operational impact

If you have **not** overridden any component image tags in your values, all enabled components will be updated to version `1.6.1` during the upgrade. This will trigger:

- Manager Deployment rollout (default strategy: `RollingUpdate`)
- Worker Deployment recreation (default strategy: `Recreate` with one replica)
- Migrations Job re-execution (if enabled and applicable to your deployment mode)
- Mock STA server rollout (if enabled)

If you **have** explicitly set component image tags in your values file, those custom tags will be preserved and no image changes will occur for those components.

> **Important:** Verify that your deployment environment has access to the `1.6.1` images for all enabled components before upgrading:
> - `ghcr.io/lerianstudio/br-sta-manager:1.6.1`
> - `ghcr.io/lerianstudio/br-sta-worker:1.6.1`
> - `ghcr.io/lerianstudio/br-sta-migrations:1.6.1`
> - `ghcr.io/lerianstudio/mock-sta-server:1.6.1` (if mock is enabled)

### Migration considerations

1. **Schedule the upgrade window**: The worker uses `Recreate` strategy with one replica, causing a brief service interruption during the upgrade.

2. **Backup before upgrading**: Take consistent backups of your PostgreSQL database, release configuration, licence state, encryption keys, and credential material.

3. **Review migration execution**: Depending on your deployment mode (single-tenant with external PostgreSQL, bundled PostgreSQL, or multi-tenant), the migrations Job may execute as a pre-upgrade hook, a regular Job, or may be suppressed entirely. Verify the applicable migration behavior for your configuration.

4. **Preserve custom configurations**: If you are using custom image tags for specific components, ensure they remain in your values file. The upgrade will respect existing overrides.

Example values to preserve custom tags:

```yaml
manager:
  image:
    tag: "1.6.0-custom"

worker:
  image:
    tag: "1.6.0-custom"
```

## Preview changes before upgrading

```bash
helm diff upgrade br-sta oci://ghcr.io/lerianstudio/br-sta-helm -n br-sta --version 1.2.2
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade br-sta oci://ghcr.io/lerianstudio/br-sta-helm -n br-sta --version 1.2.2
```
