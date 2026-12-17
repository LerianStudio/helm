# Helm Upgrade from v2.3.4 to v2.4.0

## Topics

- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

---

## Preview changes before upgrading

```bash
helm diff upgrade streaming-hub oci://ghcr.io/lerianstudio/streaming-hub-helm -n streaming-hub --version 2.4.0
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

---

## Command to upgrade

```bash
helm upgrade streaming-hub oci://ghcr.io/lerianstudio/streaming-hub-helm -n streaming-hub --version 2.4.0
```

---

**Impact:** This is a minor version bump with no functional changes, configuration updates, or template modifications. The chart version increments from `2.3.4` to `2.4.0` while the application version remains at `3.14.0`.

| Setting | v2.3.4 | v2.4.0 |
|---------|--------|--------|
| Chart version | `2.3.4` | `2.4.0` |
| App version | `3.14.0` | `3.14.0` |

**Migration required:** None. No values.yaml changes, no template updates, and no new configuration fields. The upgrade is a no-op from an operational perspective.

> **Note:** If you have explicitly pinned the chart version in your deployment automation (e.g., ArgoCD, Flux, CI/CD pipelines), update the version reference from `2.3.4` to `2.4.0`. No other changes are required.
