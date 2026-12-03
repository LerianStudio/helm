# Helm Upgrade from v1.1.0 to v1.1.1

This guide helps operators upgrade the **Lerian BYOC agent** chart from version **1.1.0** to **1.1.1**. This is a patch release that updates the agent application to a significantly newer version.

## Topics

- **[Overview](#overview)**
- **[Changes in v1.1.1](#changes-in-v111)**
  - [Application Version Update](#application-version-update)
- **[Migration Steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

Version **1.1.1** is a patch release that updates the agent application from `1.0.2` to `3.36.0`. This is a **major version jump** in the agent application itself, though the chart version bump is only a patch increment. There are **no breaking changes to chart configuration**, **no new configuration options**, and **no required operator actions** beyond running `helm upgrade`.

**What changed:**

- Agent application version bumped from `1.0.2` to `3.36.0`
- Agent container image tag updated from `1.0.2` to `3.36.0`

**What stayed the same:**

- All configuration options remain unchanged
- All default values remain unchanged (except image tag)
- All RBAC, networking, and security settings remain unchanged
- All template files remain unchanged

## Changes in v1.1.1

### Application Version Update

The agent application and container image have been updated from version `1.0.2` to `3.36.0`. This represents a significant version jump in the agent application, indicating substantial feature additions and improvements in the agent binary itself.

| Setting | v1.1.0 | v1.1.1 |
|---------|--------|--------|
| `appVersion` | `1.0.2` | `3.36.0` |
| `agent.image.tag` | `1.0.2` | `3.36.0` |

**Before (v1.1.0):**

```yaml
agent:
  image:
    repository: ghcr.io/lerianstudio/agent
    tag: "1.0.2"
```

**After (v1.1.1):**

```yaml
agent:
  image:
    repository: ghcr.io/lerianstudio/agent
    tag: "3.36.0"
```

**Operational impact:**

When you run `helm upgrade`, the agent pod will be recreated with the new image tag. Because the deployment strategy is `Recreate` (not `RollingUpdate`), the existing pod will terminate before the new one starts. This ensures only one agent instance runs at a time.

> **Important:** The application version jump from `1.0.2` to `3.36.0` is significant. While the chart configuration remains unchanged, the agent binary itself has undergone major version updates. Consult the agent application release notes for details on new features and improvements in the agent itself.

> **Note:** If you have pinned the agent image using `agent.image.digest`, the digest value will take precedence over the tag. Review your values file and update the digest if needed, or remove it to use the tag-based version.

## Migration Steps

This upgrade requires no manual migration steps. The only change that affects deployed resources is the agent container image tag.

**To upgrade:**

1. Review your current values file (if you have one):

```bash
helm get values lerian-agent -n lerian-system > current-values.yaml
```

2. **(Optional)** If you have pinned the agent image using `agent.image.digest`, decide whether to keep the digest or switch to tag-based versioning:

   - **Keep digest:** Update your values file with the new digest for v3.36.0 (obtain from your control plane or registry)
   - **Switch to tag:** Remove the `agent.image.digest` field from your values file

3. Run the upgrade command (see below)

4. Verify the new pod is running:

```bash
kubectl -n lerian-system get pods -l app.kubernetes.io/name=agent
kubectl -n lerian-system logs deploy/lerian-agent | grep -i "version\|heartbeat"
```

> **Note:** The agent pod will restart during the upgrade. Any in-progress Helm operations will be interrupted. The agent will resume work after reconnecting to the control plane.

## Preview changes before upgrading

```bash
helm diff upgrade lerian-agent oci://ghcr.io/lerianstudio/agent-helm --namespace lerian-system --version 1.1.1
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade lerian-agent oci://ghcr.io/lerianstudio/agent-helm --namespace lerian-system --version 1.1.1
```
