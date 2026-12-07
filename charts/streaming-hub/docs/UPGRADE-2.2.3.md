# Helm Upgrade from v2.2.2 to v2.2.3

## Topics

- **[Application Version Update](#application-version-update)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

---

## Application Version Update

The chart now ships with a newer application version.

| Setting | v2.2.2 | v2.2.3 |
|---------|--------|--------|
| Chart version | `2.2.2` | `2.2.3` |
| App version | `3.5.0` | `3.5.1` |

**Impact:** This is a patch-level chart update that bumps the default application image tag from `3.5.0` to `3.5.1`. This is a maintenance release that includes bug fixes and stability improvements.

**Configuration:**

If you have explicitly pinned the image tag in your values, no action is required:

```yaml
streamingHub:
  image:
    tag: "3.5.0"  # Your explicit override remains active
```

If you rely on the chart's default `appVersion` (i.e., `streamingHub.image.tag` is empty or unset), the upgrade will automatically pull the new `3.5.1` image.

**Migration required:** Review the application release notes for `3.5.1` to understand any behavioral changes, bug fixes, or performance improvements introduced between `3.5.0` and `3.5.1`. No chart-level configuration changes are required for this version bump.

> **Note:** The application image repository remains unchanged (`ghcr.io/lerianstudio/streaming-hub`). Only the default tag is updated.

---

## Preview changes before upgrading

```bash
helm diff upgrade streaming-hub oci://ghcr.io/lerianstudio/streaming-hub-helm -n streaming-hub --version 2.2.3
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

---

## Command to upgrade

```bash
helm upgrade streaming-hub oci://ghcr.io/lerianstudio/streaming-hub-helm -n streaming-hub --version 2.2.3
```
