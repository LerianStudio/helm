# Helm Upgrade from v2.5.0 to v2.5.1

## Topics

- **[Features](#features)**
  - [1. Application Version Update to 1.9.0](#1-application-version-update-to-190)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Features

### 1. Application Version Update to 1.9.0

**What changed:**

The chart's `appVersion` has been updated from `1.7.0` to `1.9.0`, and all component container image tags have been updated to match. This is a minor version bump that includes new features, improvements, and bug fixes in the application layer.

| Setting | v2.5.0 | v2.5.1 |
|---------|--------|--------|
| `appVersion` | `1.7.0` | `1.9.0` |
| `spi.image.tag` | `1.7.0` | `1.9.0` |
| `spiSystemplane.image.tag` | `1.7.0` | `1.9.0` |
| `adapterProviderMock.image.tag` | `1.7.0` | `1.9.0` |
| `dictHub.image.tag` | `1.7.0` | `1.9.0` |
| `dictHubVsync.image.tag` | `1.7.0` | `1.9.0` |
| `dictProxy.image.tag` | `1.7.0` | `1.9.0` |
| `dictSystemplane.image.tag` | `1.7.0` | `1.9.0` |
| `cobHub.image.tag` | `1.7.0` | `1.9.0` |
| `cobProxy.image.tag` | `1.7.0` | `1.9.0` |
| `cobSystemplane.image.tag` | `1.7.0` | `1.9.0` |
| `adapterLerian.image.tag` | `1.7.0` | `1.9.0` |
| `adapterLerianSystemplane.image.tag` | `1.7.0` | `1.9.0` |
| `pixauto.image.tag` | `1.7.0` | `1.9.0` |
| `pixautoSystemplane.image.tag` | `1.7.0` | `1.9.0` |

**Why it matters:**

This upgrade brings all components to application version `1.9.0`, which includes improvements and fixes accumulated since `1.7.0`. All 15 component images will be updated during the upgrade, triggering rolling updates for their respective Deployments.

**How to handle it:**

No action is required. The upgrade will automatically pull the new image tags and perform rolling updates for all enabled components. Kubernetes will ensure zero-downtime deployment according to each component's configured `rollingUpdate` strategy.

**After (v2.5.1) Chart.yaml:**

```yaml
# This is the chart version. This version number should be incremented each time you make changes
# to the chart and its templates, including the app version.
version: 2.5.1
# This is the version number of the application being deployed.
appVersion: "1.9.0"
```

**After (v2.5.1) values.yaml (example for spi component):**

```yaml
spi:
  image:
    # Override only when pinning to a different registry or fork.
    repository: "ghcr.io/lerianstudio/plugin-br-pix-lerian-spi-api"
    pullPolicy: ""
    tag: "1.9.0"
```

> **Note:** If you have explicitly pinned any component's `image.tag` in your values overrides, that pin will take precedence over the chart default. Review your values file and remove any explicit `1.7.0` pins if you want to adopt the new `1.9.0` default.

**Affected components:**

All 15 application components in the chart:

- `spi` — SPI API
- `spiSystemplane` — SPI systemplane API
- `adapterProviderMock` — Mock provider adapter
- `dictHub` — DICT hub API
- `dictHubVsync` — DICT hub vsync worker
- `dictProxy` — DICT proxy to BCB
- `dictSystemplane` — DICT systemplane API
- `cobHub` — COB hub API
- `cobProxy` — COB proxy to BCB
- `cobSystemplane` — COB systemplane API
- `adapterLerian` — Lerian adapter API
- `adapterLerianSystemplane` — Lerian adapter systemplane API
- `pixauto` — Pix Automático payer API
- `pixautoSystemplane` — Pix Automático systemplane API

**Expected behavior during upgrade:**

Each enabled component will undergo a rolling update. Kubernetes will:

1. Create new Pods with the `1.9.0` image
2. Wait for new Pods to pass readiness probes
3. Terminate old Pods with the `1.7.0` image
4. Respect each component's `maxSurge` and `maxUnavailable` settings

The upgrade should complete with zero downtime for components with multiple replicas and properly configured health checks.

> **Important:** If any component is running with `replicas: 1`, expect brief downtime during the Pod replacement. Consider scaling to `replicas: 2` or higher before upgrading to ensure high availability.

## Preview changes before upgrading

```bash
helm diff upgrade <release-name> oci://ghcr.io/lerianstudio/plugin-br-pix-lerian-helm --namespace <namespace> --version 2.5.1
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade <release-name> oci://ghcr.io/lerianstudio/plugin-br-pix-lerian-helm --namespace <namespace> --version 2.5.1
```
