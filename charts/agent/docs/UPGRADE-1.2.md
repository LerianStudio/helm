# Helm Upgrade from v1.1.1 to v1.2.0

This guide helps operators upgrade the **Lerian BYOC agent** chart from version **1.1.1** to **1.2.0**. This is a minor release that introduces authentication mode selection, clarifies documentation for token rotation, and updates image tag references.

## Topics

- **[Overview](#overview)**
- **[Changes in v1.2.0](#changes-in-v120)**
  - [1. New Authentication Mode Configuration](#1-new-authentication-mode-configuration)
  - [2. Documentation Updates for Token Rotation](#2-documentation-updates-for-token-rotation)
  - [3. Image Repository Documentation](#3-image-repository-documentation)
  - [4. Application Version Update](#4-application-version-update)
- **[Configuration Reference](#configuration-reference)**
- **[Migration Steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

Version **1.2.0** is a minor release that adds a new authentication mode preference setting and clarifies how the agent handles token rotation and self-updates. There are **no breaking changes** and **no required operator actions** beyond running `helm upgrade`.

**What changed:**

- New `AGENT_AUTH_PREFER` environment variable to control authentication behavior
- Enhanced documentation for token rotation and the `-identity` Secret
- Clarified image registry restrictions for self-updates
- Agent application version bumped to `3.36.0`
- Agent container image tag updated to `3.36.0`

**What stayed the same:**

- All existing configuration options remain unchanged
- All default values remain unchanged (except image tag and new optional field)
- All RBAC, networking, and security settings remain unchanged
- Existing authentication behavior is preserved when `AGENT_AUTH_PREFER` is empty (default)

## Changes in v1.2.0

### 1. New Authentication Mode Configuration

A new environment variable `AGENT_AUTH_PREFER` has been added to control how the agent authenticates with the control plane.

| Setting | v1.1.1 | v1.2.0 |
|---------|--------|--------|
| `agent.env.AGENT_AUTH_PREFER` | *(not present)* | `""` (empty, defaults to jwt) |

**After (v1.2.0):**

```yaml
agent:
  env:
    AGENT_AUTH_PREFER: ""
```

**What it does:**

This setting controls the agent's authentication strategy:

- **`"jwt"`** (or empty): The agent trades its secret for short-lived access tokens when the control plane issues them, and falls back to the secret when the control plane indicates it does not support token issuance
- **`"token"`**: The agent always sends the secret directly and never attempts token rotation

| Flag | Default | Description |
|------|---------|-------------|
| `AGENT_AUTH_PREFER` | `""` (empty, behaves as `"jwt"`) | Authentication mode: `"jwt"` for token rotation with fallback, `"token"` for static secret authentication |

**Operational impact:**

The default value (empty string) preserves existing behavior: the agent will attempt JWT-based authentication with automatic fallback. This setting is **optional** and only needs to be changed if you want to force static token authentication.

**When to set this:**

- Leave empty (default) for normal operation with modern control planes that support token rotation
- Set to `"token"` if your control plane does not support JWT token issuance and you want to avoid the initial negotiation attempt
- Set to `"jwt"` explicitly if you want to document that token rotation is expected

**Example: Force static token authentication**

```yaml
agent:
  env:
    AGENT_AUTH_PREFER: "token"
```

> **Note:** Changing this value will restart the agent pod, but will not affect the agent's stored identity or enrollment status.

### 2. Documentation Updates for Token Rotation

The documentation for `agent.secrets.AGENT_TOKEN` and the `-identity` Secret has been enhanced to clarify how token rotation works.

**Before (v1.1.1):**

```yaml
agent:
  secrets:
    # -- A PER-AGENT token from POST /api/tenants/:id/agents, or a single-use
    # ENROLLMENT token (lerian_enroll_...) from
    # POST /api/tenants/:id/agents/enrollments
    AGENT_TOKEN: ""
```

**After (v1.2.0):**

```yaml
agent:
  secrets:
    # -- A PER-AGENT token from POST /api/tenants/:id/agents, or a single-use
    # ENROLLMENT token (lerian_enroll_...) from
    # POST /api/tenants/:id/agents/enrollments. Only an enrolled agent rotates
    # its secret, inside <fullname>-identity: this Secret is never rewritten.
    AGENT_TOKEN: ""
```

**What changed:**

The documentation now explicitly states that:

1. Only enrolled agents rotate their secrets
2. Rotated secrets are stored in the `<fullname>-identity` Secret (e.g., `lerian-agent-identity`)
3. The original `AGENT_TOKEN` Secret created by Helm is **never rewritten** by the agent
4. During rotation, the new secret is temporarily stored as `token-next` in the `-identity` Secret until promoted or discarded

**Template changes:**

The `deployment.yaml` and `identity-secret.yaml` templates now include updated comments explaining the rotation process:

**deployment.yaml:**

```yaml
# Writable state for the read-only root filesystem, and Helm's own
# cache/config/data homes and temp dir inside it. Both are emptyDir
# volumes below, which is why an enrolled identity, and a renewal
# secret a rotation has not settled yet, is kept in the
# <fullname>-identity Secret as well. The state dir mirrors both for
# a container restart, which reads it before the Secret.
```

**identity-secret.yaml:**

```yaml
# Where an enrolled agent keeps the identity the control plane issued it, so a
# replacement pod reuses it instead of presenting a spent enrollment token. The
# agent finds it as <its own Deployment>-identity, and the RBAC grant is pinned
# to that one name. A rotation of the agent's renewal secret parks the new one
# here as token-next until the agent promotes or discards it.
```

**rbac.yaml:**

The RBAC Role comments now document that `get` and `update` permissions on the `-identity` Secret are used for token rotation:

```yaml
# The same two verbs carry a rotation of the agent's renewal secret: the agent
# parks the new one as token-next and later promotes or discards it, each a
# read then a full update of this Secret. No patch, no delete.
```

**Operational impact:**

These are documentation-only changes. No configuration changes are required. The agent's behavior remains unchanged.

> **Important:** If you are troubleshooting authentication issues, check the `<fullname>-identity` Secret (e.g., `lerian-agent-identity`) for the current active token, not the original Helm-managed Secret.

### 3. Image Repository Documentation

The documentation for `agent.image.repository` and `AGENT_ALLOWED_IMAGE_REGISTRIES` has been clarified.

**Before (v1.1.1):**

```yaml
agent:
  image:
    # -- Repository for the agent container image. The host is written out:
    # a host-less name means Docker Hub, and the agent refuses a self-update
    # from a registry outside AGENT_ALLOWED_IMAGE_REGISTRIES.
    repository: ghcr.io/lerianstudio/agent
    # -- Image tag used for deployment. Kept equal to appVersion; the release
    # dispatch from LerianStudio/agent updates it.
    tag: "3.36.0"
```

**After (v1.2.0):**

```yaml
agent:
  image:
    # -- Repository for the agent container image, built from
    # LerianStudio/tenant-manager (components/agent). The host is written out:
    # a host-less name means Docker Hub, and the agent refuses a self-update
    # from a registry outside AGENT_ALLOWED_IMAGE_REGISTRIES.
    repository: ghcr.io/lerianstudio/agent
    # -- Image tag used for deployment. Kept equal to appVersion; a stable
    # LerianStudio/tenant-manager release updates it (dispatch_agent_helm).
    tag: "3.36.0"
```

**AGENT_ALLOWED_IMAGE_REGISTRIES documentation:**

**Before (v1.1.1):**

```yaml
agent:
  env:
    # -- Registries the agent may pull its OWN image from. Default:
    # ghcr.io/lerianstudio.
    AGENT_ALLOWED_IMAGE_REGISTRIES: ""
```

**After (v1.2.0):**

```yaml
agent:
  env:
    # -- Registries the agent may pull its OWN image from. Default:
    # ghcr.io/lerianstudio, which holds agent.image.repository. A list that
    # does not cover the repository refuses every self-update.
    AGENT_ALLOWED_IMAGE_REGISTRIES: ""
```

**What changed:**

The documentation now clarifies:

1. The agent image is built from the `LerianStudio/tenant-manager` repository (components/agent)
2. The image tag is updated by the `dispatch_agent_helm` workflow from `LerianStudio/tenant-manager`
3. If `AGENT_ALLOWED_IMAGE_REGISTRIES` does not include the registry specified in `agent.image.repository`, the agent will refuse all self-update requests

**Operational impact:**

These are documentation-only changes. No configuration changes are required.

> **Warning:** If you have customized `agent.image.repository` to use a private registry, ensure that registry is included in `AGENT_ALLOWED_IMAGE_REGISTRIES`. Otherwise, the agent will refuse self-update commands from the control plane.

**Example: Custom registry configuration**

```yaml
agent:
  image:
    repository: my-registry.example.com/lerian/agent
  env:
    AGENT_ALLOWED_IMAGE_REGISTRIES: "my-registry.example.com"
```

### 4. Application Version Update

The agent application and container image have been updated to version `3.36.0`.

| Setting | v1.1.1 | v1.2.0 |
|---------|--------|--------|
| `appVersion` | `3.36.0` | `3.36.0` |
| `agent.image.tag` | `3.36.0` | `3.36.0` |

> **Note:** The application version remains `3.36.0` in both v1.1.1 and v1.2.0. This chart release adds configuration options and documentation without changing the agent binary.

**Operational impact:**

Because the image tag has not changed, upgrading from v1.1.1 to v1.2.0 will **not** restart the agent pod unless you have modified other settings that affect the pod spec (such as adding `AGENT_AUTH_PREFER`).

> **Note:** If you have pinned the agent image using `agent.image.digest`, the digest value will take precedence over the tag. Review your values file and update the digest if needed, or remove it to use the tag-based version.

## Configuration Reference

### New Environment Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `AGENT_AUTH_PREFER` | `""` (empty, behaves as `"jwt"`) | Authentication mode: `"jwt"` trades the secret for short-lived tokens with fallback; `"token"` always sends the secret |

### Updated Documentation

The following fields have enhanced documentation but unchanged defaults:

| Field | Description |
|-------|-------------|
| `agent.secrets.AGENT_TOKEN` | Now documents that only enrolled agents rotate secrets, and the original Secret is never rewritten |
| `agent.image.repository` | Now documents the source repository (LerianStudio/tenant-manager) and update workflow |
| `agent.env.AGENT_ALLOWED_IMAGE_REGISTRIES` | Now warns that a list not covering the repository refuses all self-updates |

## Migration Steps

This upgrade requires no manual migration steps. The new `AGENT_AUTH_PREFER` setting is optional and defaults to the existing behavior.

**To upgrade:**

1. Review your current values file (if you have one):

```bash
helm get values lerian-agent -n lerian-system > current-values.yaml
```

2. **(Optional)** If you want to explicitly control authentication mode, add `AGENT_AUTH_PREFER` to your values file:

```yaml
agent:
  env:
    AGENT_AUTH_PREFER: ""  # or "jwt" or "token"
```

3. **(Optional)** If you have customized `agent.image.repository` to use a private registry, verify that `AGENT_ALLOWED_IMAGE_REGISTRIES` includes that registry:

```bash
grep -A 5 "image:" current-values.yaml
grep "AGENT_ALLOWED_IMAGE_REGISTRIES" current-values.yaml
```

4. Run the upgrade command (see below)

5. Verify the agent is running and check the logs for authentication mode:

```bash
kubectl -n lerian-system get pods -l app.kubernetes.io/name=agent
kubectl -n lerian-system logs deploy/lerian-agent | grep -i "auth\|heartbeat"
```

> **Note:** If you do not set `AGENT_AUTH_PREFER`, the agent will use the default JWT-based authentication with automatic fallback, which is the recommended mode for all deployments.

## Preview changes before upgrading

```bash
helm diff upgrade lerian-agent oci://ghcr.io/lerianstudio/agent-helm --namespace lerian-system --version 1.2.0
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade lerian-agent oci://ghcr.io/lerianstudio/agent-helm --namespace lerian-system --version 1.2.0
```
