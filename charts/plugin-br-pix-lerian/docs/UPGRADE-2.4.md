# Helm Upgrade from v2.3.0 to v2.4.0

## Topics

- **[Features](#features)**
  - [1. Application Version Update to 1.7.0](#1-application-version-update-to-170)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Features

### 1. Application Version Update to 1.7.0

**What changed:**

The chart has been updated from `appVersion: "1.6.0"` to `appVersion: "1.7.0"`, and all component container images have been updated to tag `1.7.0`. This is a coordinated update across all 16 components in the plugin-br-pix-lerian suite.

| Setting | v2.3.0 | v2.4.0 |
|---------|--------|--------|
| `Chart.appVersion` | `1.6.0` | `1.7.0` |
| `spi.image.tag` | `1.6.0` | `1.7.0` |
| `spiSystemplane.image.tag` | `1.6.0` | `1.7.0` |
| `adapterProviderMock.image.tag` | `1.6.0` | `1.7.0` |
| `dictHub.image.tag` | `1.6.0` | `1.7.0` |
| `dictHubVsync.image.tag` | `1.6.0` | `1.7.0` |
| `dictProxy.image.tag` | `1.6.0` | `1.7.0` |
| `dictSystemplane.image.tag` | `1.6.0` | `1.7.0` |
| `cobHub.image.tag` | `1.6.0` | `1.7.0` |
| `cobProxy.image.tag` | `1.6.0` | `1.7.0` |
| `cobSystemplane.image.tag` | `1.6.0` | `1.7.0` |
| `adapterLerian.image.tag` | `1.6.0` | `1.7.0` |
| `adapterLerianSystemplane.image.tag` | `1.6.0` | `1.7.0` |
| `pixauto.image.tag` | `1.6.0` | `1.7.0` |
| `pixautoSystemplane.image.tag` | `1.6.0` | `1.7.0` |

**Why it matters:**

This is a minor version bump of the application suite. All components will be redeployed with the new `1.7.0` image tag during the upgrade. The update includes bug fixes, performance improvements, and feature enhancements across the plugin-br-pix-lerian application stack.

**How to handle it:**

No action is required. The upgrade will automatically pull and deploy the `1.7.0` images for all enabled components. Kubernetes will perform a rolling update for each Deployment, ensuring zero-downtime deployment.

**After (v2.4.0) values.yaml:**

```yaml
spi:
  image:
    repository: "ghcr.io/lerianstudio/plugin-br-pix-lerian-spi-api"
    pullPolicy: ""
    tag: "1.7.0"

spiSystemplane:
  image:
    repository: "ghcr.io/lerianstudio/plugin-br-pix-lerian-spi-systemplane-api"
    pullPolicy: ""
    tag: "1.7.0"

adapterProviderMock:
  image:
    repository: "ghcr.io/lerianstudio/plugin-br-pix-lerian-adapter-provider-mock-api"
    pullPolicy: ""
    tag: "1.7.0"

dictHub:
  image:
    repository: "ghcr.io/lerianstudio/plugin-br-pix-lerian-dict-hub-api"
    pullPolicy: ""
    tag: "1.7.0"

dictHubVsync:
  image:
    repository: "ghcr.io/lerianstudio/plugin-br-pix-lerian-dict-hub-vsync"
    pullPolicy: ""
    tag: "1.7.0"

dictProxy:
  image:
    repository: "ghcr.io/lerianstudio/plugin-br-pix-lerian-dict-proxy-api"
    pullPolicy: ""
    tag: "1.7.0"

dictSystemplane:
  image:
    repository: "ghcr.io/lerianstudio/plugin-br-pix-lerian-dict-systemplane-api"
    pullPolicy: ""
    tag: "1.7.0"

cobHub:
  image:
    repository: "ghcr.io/lerianstudio/plugin-br-pix-lerian-cob-hub-api"
    pullPolicy: ""
    tag: "1.7.0"

cobProxy:
  image:
    repository: "ghcr.io/lerianstudio/plugin-br-pix-lerian-cob-proxy-api"
    pullPolicy: ""
    tag: "1.7.0"

cobSystemplane:
  image:
    repository: "ghcr.io/lerianstudio/plugin-br-pix-lerian-cob-systemplane-api"
    pullPolicy: ""
    tag: "1.7.0"

adapterLerian:
  image:
    repository: "ghcr.io/lerianstudio/plugin-br-pix-lerian-adapter-lerian-api"
    pullPolicy: ""
    tag: "1.7.0"

adapterLerianSystemplane:
  image:
    repository: "ghcr.io/lerianstudio/plugin-br-pix-lerian-adapter-lerian-systemplane-api"
    pullPolicy: ""
    tag: "1.7.0"

pixauto:
  image:
    repository: "ghcr.io/lerianstudio/plugin-br-pix-lerian-pixauto-api"
    pullPolicy: ""
    tag: "1.7.0"

pixautoSystemplane:
  image:
    repository: "ghcr.io/lerianstudio/plugin-br-pix-lerian-pixauto-systemplane-api"
    pullPolicy: ""
    tag: "1.7.0"
```

> **Note:** If you have pinned specific image tags in your values overrides (e.g., `spi.image.tag: "1.6.0"`), those overrides will take precedence over the chart defaults. Remove or update your pinned tags to adopt the new `1.7.0` version.

**Affected components:**

All 16 components in the plugin-br-pix-lerian suite:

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

## Preview changes before upgrading

```bash
helm diff upgrade <release-name> oci://ghcr.io/lerianstudio/plugin-br-pix-lerian-helm --namespace <namespace> --version 2.4.0
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade <release-name> oci://ghcr.io/lerianstudio/plugin-br-pix-lerian-helm --namespace <namespace> --version 2.4.0
```
