# Helm Upgrade from v11.4.0 to v11.4.1

# Topics

- **[Fixes](#fixes)**
  - [1. Caradhras Service Image Update](#1-caradhras-service-image-update)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

# Fixes

### 1. Caradhras Service Image Update

The Caradhras service container image has been updated from version 2.6.1 to 2.7.0.

**What changed:**

| Setting | v11.4.0 | v11.4.1 |
|---------|---------|---------|
| `caradhras.image.tag` | `"2.6.1"` | `"2.7.0"` |

**Before (v11.4.0):**

```yaml
caradhras:
  image:
    repository: ghcr.io/lerianstudio/caradhras
    pullPolicy: Always
    tag: "2.6.1"
```

**After (v11.4.1):**

```yaml
caradhras:
  image:
    repository: ghcr.io/lerianstudio/caradhras
    pullPolicy: Always
    tag: "2.7.0"
```

**Why this matters:**

This is a minor version update of the Caradhras service that includes bug fixes and improvements. The update is part of routine maintenance to keep the service current with upstream releases.

**Operational impact:**

This is a **non-breaking update** that requires no configuration changes. The Caradhras deployment will be updated with the new image version during the Helm upgrade, triggering a rolling restart of the Caradhras pods.

**What you should verify after upgrading:**

Monitor the Caradhras pods to ensure they start successfully with the new image:

```bash
kubectl get pods -n midaz-plugins -l app.kubernetes.io/name=caradhras
```

Check the Caradhras logs for any startup issues:

```bash
kubectl logs -n midaz-plugins -l app.kubernetes.io/name=caradhras --tail=50
```

> **Note:** If you have pinned the Caradhras image tag in your `values.yaml` to `"2.6.1"`, you can either remove the override to use the new default or explicitly update it to `"2.7.0"`.

# Preview changes before upgrading

```bash
helm diff upgrade plugin-access-manager oci://registry-1.docker.io/lerianstudio/plugin-access-manager -n midaz-plugins --version 11.4.1
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

# Command to upgrade

```bash
helm upgrade plugin-access-manager oci://registry-1.docker.io/lerianstudio/plugin-access-manager -n midaz-plugins --version 11.4.1
```
