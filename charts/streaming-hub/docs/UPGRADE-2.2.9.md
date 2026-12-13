# Helm Upgrade from v2.2.8 to v2.2.9

## Topics

- **[Application Version Update](#application-version-update)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

---

## Application Version Update

The chart now ships with a newer application version.

| Setting | v2.2.8 | v2.2.9 |
|---------|--------|--------|
| Chart version | `2.2.8` | `2.2.9` |
| App version | `3.8.2` | `3.9.0` |

**Impact:** This is a patch-level chart update that bumps the default application image tag from `3.8.2` to `3.9.0`. This is a minor version bump at the application level, indicating new features or enhancements may be included alongside bug fixes.

**Configuration:**

If you have explicitly pinned the image tag in your values, no action is required:

```yaml
streamingHub:
  image:
    tag: "3.8.2"  # Your explicit override remains active
```

If you rely on the chart's default `appVersion` (i.e., `streamingHub.image.tag` is empty or unset), the upgrade will automatically pull the new `3.9.0` image.

**Migration required:** Review the application release notes for `3.9.0` to understand any behavioral changes, bug fixes, or new features introduced between `3.8.2` and `3.9.0`. No chart-level configuration changes are required for this version bump.

> **Note:** The application image repository remains unchanged (`ghcr.io/lerianstudio/streaming-hub`). Only the default tag is updated.

---

## Preview changes before upgrading

```bash
helm diff upgrade streaming-hub oci://ghcr.io/lerianstudio/streaming-hub-helm -n streaming-hub --version 2.2.9
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

---

## Command to upgrade

```bash
helm upgrade streaming-hub oci://ghcr.io/lerianstudio/streaming-hub-helm -n streaming-hub --version 2.2.9
```
