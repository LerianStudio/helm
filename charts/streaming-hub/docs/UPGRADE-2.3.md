# Helm Upgrade from v2.2.15 to v2.3.0

## Topics

- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

---

## Preview changes before upgrading

```bash
helm diff upgrade streaming-hub oci://ghcr.io/lerianstudio/streaming-hub-helm -n streaming-hub --version 2.3.0
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

---

## Command to upgrade

```bash
helm upgrade streaming-hub oci://ghcr.io/lerianstudio/streaming-hub-helm -n streaming-hub --version 2.3.0
```

---

**Impact:** This is a minor version bump with no functional changes, configuration updates, or template modifications. The chart version increments from `2.2.15` to `2.3.0` following semantic versioning conventions, but the application version remains unchanged at `3.11.1`.

| Setting | v2.2.15 | v2.3.0 |
|---------|---------|--------|
| Chart version | `2.2.15` | `2.3.0` |
| App version | `3.11.1` | `3.11.1` |

**Migration required:** None. No values.yaml changes, no new configuration flags, and no template updates are included in this release. Existing configurations remain fully compatible.

> **Note:** The version bump from patch (`2.2.x`) to minor (`2.3.0`) indicates this release follows the chart's semantic versioning policy, but does not introduce breaking changes or new features. This upgrade can be applied without modification to existing values files.
