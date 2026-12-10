# Helm Upgrade from v2.2.3 to v2.2.4

## Topics

- **[Application Version Update](#application-version-update)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

---

## Application Version Update

The chart now ships with a newer application version.

| Setting | v2.2.3 | v2.2.4 |
|---------|--------|--------|
| Chart version | `2.2.3` | `2.2.4` |
| App version | `3.5.1` | `3.6.0` |
| Default image tag | `3.5.1` | `3.6.0` |

**Impact:** This is a patch-level chart update that bumps the default application image tag from `3.5.1` to `3.6.0`. This is a minor version bump at the application level, indicating new features or enhancements may be included alongside bug fixes.

**Configuration:**

If you have explicitly pinned the image tag in your values, no action is required:

```yaml
streamingHub:
  image:
    tag: "3.5.1"  # Your explicit override remains active
```

If you rely on the chart's default `appVersion` (i.e., `streamingHub.image.tag` is empty or unset), the upgrade will automatically pull the new `3.6.0` image.

**Migration required:** Review the application release notes for `3.6.0` to understand any behavioral changes, new features, bug fixes, or performance improvements introduced between `3.5.1` and `3.6.0`. No chart-level configuration changes are required for this version bump.

> **Note:** The application image repository remains unchanged (`ghcr.io/lerianstudio/streaming-hub`). Only the default tag is updated.

> **Important:** If you are running in split mode (`streamingHub.mode: split`), both the ingest and delivery deployments will be updated to use the new `3.6.0` image. Ensure you have reviewed the application changelog for any role-specific behavioral changes before upgrading production environments.

---

## Preview changes before upgrading

```bash
helm diff upgrade streaming-hub oci://ghcr.io/lerianstudio/streaming-hub-helm -n streaming-hub --version 2.2.4
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

---

## Command to upgrade

```bash
helm upgrade streaming-hub oci://ghcr.io/lerianstudio/streaming-hub-helm -n streaming-hub --version 2.2.4
```
