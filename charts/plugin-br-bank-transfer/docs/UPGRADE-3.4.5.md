# Helm Upgrade from v3.4.4 to v3.4.5

## Topics

- **[Overview](#overview)**
- **[What Changed](#what-changed)**
  - [Application Version Update](#application-version-update)
- **[Operational Impact](#operational-impact)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

Version 3.4.5 is a **patch release** that updates the application version from 3.11.2 to 3.11.3. This release updates the container image tag to match the new application version. No configuration changes, template modifications, or schema updates are included in this release.

**Version changes:**

| Component | v3.4.4 | v3.4.5 |
|-----------|--------|--------|
| Chart version | `3.4.4` | `3.4.5` |
| App version | `3.11.2` | `3.11.3` |
| Image tag | `3.11.2` | `3.11.3` |

**Breaking changes:** None. Existing deployments will continue to work without configuration changes.

## What Changed

### Application Version Update

**What changed:**  
The chart now deploys application version 3.11.3 (previously 3.11.2). The container image tag has been updated accordingly.

**Values changes:**

| Setting | v3.4.4 | v3.4.5 |
|---------|--------|--------|
| `bankTransfer.image.tag` | `"3.11.2"` | `"3.11.3"` |

**Why it matters:**  
This update brings the latest patch version of the bank-transfer application, which may include bug fixes, security patches, or minor improvements. Refer to the application's release notes for details on what changed between versions 3.11.2 and 3.11.3.

**Operational impact:**  
When you upgrade to chart version 3.4.5, Kubernetes will perform a rolling update to deploy pods running the new image tag `3.11.3`. The rollout follows your existing deployment strategy settings (default: `maxSurge: 25%`, `maxUnavailable: 0`).

> **Note:** If you have overridden `bankTransfer.image.tag` in your values file to pin to a specific version, your override will take precedence. Remove or update your override if you want to use the new default tag.

## Operational Impact

**On upgrade to 3.4.5:**  
- The chart updates the Deployment to use image tag `3.11.3`
- Kubernetes triggers a rolling restart to deploy the new image
- The restart follows your existing rollout strategy and grace period settings
- No configuration changes are required

**After upgrade:**  
- All pods will be running application version 3.11.3
- Existing configuration, secrets, and environment variables remain unchanged
- No database migrations or manual intervention are required (unless specified in the application's release notes)

> **Important:** Monitor the rollout to ensure pods start successfully with the new image version. Check application logs for any unexpected behavior after the upgrade.

## Preview changes before upgrading

```bash
helm diff upgrade plugin-br-bank-transfer oci://registry-1.docker.io/lerianstudio/plugin-br-bank-transfer-helm -n midaz-plugins --version 3.4.5
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade plugin-br-bank-transfer oci://registry-1.docker.io/lerianstudio/plugin-br-bank-transfer-helm -n midaz-plugins --version 3.4.5
```
