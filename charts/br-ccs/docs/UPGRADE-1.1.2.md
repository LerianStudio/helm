# Helm Upgrade from v1.1.1 to v1.1.2

## Topics

- **[Overview](#overview)**
- **[Application version update](#application-version-update)**
- **[Image registry and pull credential](#image-registry-and-pull-credential)**
- **[Values formatting changes](#values-formatting-changes)**
  - [1. Comment indentation normalization](#1-comment-indentation-normalization)
  - [2. Whitespace cleanup](#2-whitespace-cleanup)
- **[Migration scenarios](#migration-scenarios)**
  - [Scenario 1: Default configuration (no overrides)](#scenario-1-default-configuration-no-overrides)
  - [Scenario 2: Custom image tag pinned to 1.2.0](#scenario-2-custom-image-tag-pinned-to-120)
  - [Scenario 3: Explicit global datastore or multi-tenant configuration](#scenario-3-explicit-global-datastore-or-multi-tenant-configuration)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

Chart version 1.1.2 is a **patch release** that updates the application version from 1.2.0 to 1.3.1 and normalizes YAML formatting in the values file. This release contains no breaking changes, no new configuration fields, and no template logic modifications.

**No action required for most installations.** The application image tag is automatically updated to match the new appVersion. Installations with custom image tag overrides should evaluate whether to adopt the new version.

| Aspect | v1.1.1 | v1.1.2 |
|--------|--------|--------|
| Chart version | 1.1.1 | 1.1.2 |
| App version | 1.2.0 | 1.3.1 |
| Default image tag | 1.2.0 | 1.3.1 |
| Breaking changes | N/A | None |
| New configuration fields | N/A | None |
| Template changes | N/A | None |

## Application version update

The chart's `appVersion` field and the default `brCcs.image.tag` value have been updated to reflect a new application release:

| Setting | v1.1.1 | v1.1.2 |
|---------|--------|--------|
| `appVersion` (Chart.yaml) | 1.2.0 | 1.3.1 |
| `brCcs.image.tag` (values.yaml default) | 1.2.0 | 1.3.1 |

**Before (v1.1.1):**

```yaml
# Chart.yaml
appVersion: "1.2.0"

# values.yaml
brCcs:
  image:
    tag: "1.2.0"
```

**After (v1.1.2):**

```yaml
# Chart.yaml
appVersion: "1.3.1"

# values.yaml
brCcs:
  image:
    tag: "1.3.1"
```

**Operational impact:**

- Installations using the default `brCcs.image.tag` (or omitting it entirely) will automatically pull the `1.3.1` application image after upgrade
- Installations with an explicit `brCcs.image.tag` override in their values file will continue using the pinned version until manually updated
- The new application version may include bug fixes, security patches, or feature enhancements — consult the application's release notes for details on changes between 1.2.0 and 1.3.1

> **Note:** The chart does not enforce a minimum or maximum application version. Operators may continue running application version 1.2.0 (or earlier) by explicitly setting `brCcs.image.tag` in their values file, but this is not recommended for production environments.

## Image registry and pull credential

The chart pulls the application image from GitHub Container Registry. The default repository is `ghcr.io/lerianstudio/br-ccs`, and tags 1.2.0 and 1.3.1 are both published there.

This is unchanged from 1.1.1: if the 1.1.1 pods already pull the image, no new secret is needed.

The image is not public: ask Lerian for read access, then create a ghcr.io pull secret in the namespace the pods run in (the release namespace, or `namespaceOverride` when set; replace `br-ccs` in the example with that namespace) and name it in `brCcs.imagePullSecrets`. Read the credential from an environment variable and do not paste it inline. `GHCR_USERNAME` is the GitHub account Lerian granted read access to, and `GHCR_READ_TOKEN` is a personal access token (classic) of that account with the `read:packages` scope:

```bash
kubectl -n br-ccs create secret docker-registry ghcr-pull \
  --docker-server=ghcr.io \
  --docker-username="$GHCR_USERNAME" \
  --docker-password="$GHCR_READ_TOKEN"
```

```yaml
brCcs:
  imagePullSecrets:
    - name: ghcr-pull
```

Put that block in the values file you pass to `helm install` or `helm upgrade` with `-f`. The Deployment and the migrations Job both read `brCcs.imagePullSecrets`.

If you set `brCcs.image.repository` to `lerianstudio/br-ccs` (as earlier versions of this guide showed), remove that override or set it to `ghcr.io/lerianstudio/br-ccs`, because Docker Hub does not carry 1.2.0 or 1.3.1.

## Values formatting changes

### 1. Comment indentation normalization

The `global.datastores`, `global.multiTenant`, `global.streaming`, and `global.auth` configuration blocks have had their commented example keys reformatted for consistency. The comment markers (`#`) have been moved from inside the block to outside, converting the examples from "commented-out keys within an empty map" to "commented-out block examples."

**Before (v1.1.1):**

```yaml
global:
  datastores: {}
    # postgres:
    #   host: ""
    #   port: "5432"
    # redis:
    #   host: ""
```

**After (v1.1.2):**

```yaml
global:
  datastores: {}
  # postgres:
  #   host: ""
  #   port: "5432"
  # redis:
  #   host: ""
```

**Operational impact:** None. This is a documentation-only change. The YAML structure is functionally identical — both versions render `datastores: {}` when parsed. Operators who uncomment these examples to configure external datastores will see no difference in behavior.

### 2. Whitespace cleanup

Several trailing blank lines have been removed from the `brCcs.secrets` section:

**Before (v1.1.1):**

```yaml
brCcs:
  secrets:
    REDIS_PASSWORD: ""

    # Multi-tenant secrets
    CCS_CRYPTO_MASTER_KEY: ""

    # Object storage
    OBJECT_STORAGE_STA_SECRET_KEY: ""

    # M2M OAuth2 credentials
    CCS_REPORTER_M2M_CLIENT_SECRET: ""

    # IdP M2M client
    # IDP_M2M_CLIENT_SECRET: ""

```

**After (v1.1.2):**

```yaml
brCcs:
  secrets:
    REDIS_PASSWORD: ""
    # Multi-tenant secrets
    CCS_CRYPTO_MASTER_KEY: ""
    # Object storage
    OBJECT_STORAGE_STA_SECRET_KEY: ""
    # M2M OAuth2 credentials
    CCS_REPORTER_M2M_CLIENT_SECRET: ""
    # IdP M2M client
    # IDP_M2M_CLIENT_SECRET: ""
```

**Operational impact:** None. Blank lines in YAML have no semantic meaning. This change improves values file readability but does not affect rendered templates or application configuration.

## Migration scenarios

### Scenario 1: Default configuration (no overrides)

**Current configuration (v1.1.1):**

```yaml
# Using chart defaults; brCcs.image.tag not set in values file
brCcs:
  image:
    repository: "ghcr.io/lerianstudio/br-ccs"
    pullPolicy: IfNotPresent
    # tag: "1.2.0" (inherited from chart default)
```

**Action required:** None. The chart will automatically use the new default image tag.

**Result after upgrade:**

```yaml
# Rendered Deployment uses image: ghcr.io/lerianstudio/br-ccs:1.3.1
```

**Verification:**

```bash
kubectl -n br-ccs get deployment br-ccs -o jsonpath='{.spec.template.spec.containers[0].image}'
```

Expected output: `ghcr.io/lerianstudio/br-ccs:1.3.1`

---

### Scenario 2: Custom image tag pinned to 1.2.0

**Current configuration (v1.1.1):**

```yaml
brCcs:
  image:
    tag: "1.2.0"
```

**Action required:** Decide whether to adopt the new application version or continue using the pinned version.

#### Option 1: Adopt the new application version (recommended)

Remove the explicit `brCcs.image.tag` override from your values file to inherit the chart default:

```yaml
brCcs:
  image:
    repository: "ghcr.io/lerianstudio/br-ccs"
    pullPolicy: IfNotPresent
    # tag removed; inherits chart default 1.3.1
```

**Result after upgrade:** Application pods restart with image `ghcr.io/lerianstudio/br-ccs:1.3.1`.

#### Option 2: Continue using application version 1.2.0

Keep the explicit `brCcs.image.tag: "1.2.0"` override in your values file:

```yaml
brCcs:
  image:
    tag: "1.2.0"
```

**Result after upgrade:** Application continues running version 1.2.0. Chart version updates to 1.1.2 but application image remains unchanged.

> **Warning:** Pinning an older application version may prevent you from receiving bug fixes, security patches, or compatibility improvements included in version 1.3.1. Review the application's release notes before choosing this option.

---

### Scenario 3: Explicit global datastore or multi-tenant configuration

**Current configuration (v1.1.1):**

```yaml
global:
  datastores:
    postgres:
      host: "postgres.example.com"
      port: "5432"
      user: "br-ccs"
      name: "br-ccs"
      ssl: "require"
    redis:
      host: "redis.example.com:6379"
  multiTenant:
    url: "http://tenant-manager:4000"
    redisHost: "redis-mt.example.com"
    redisPort: "6379"
```

**Action required:** None. The formatting changes in the commented examples do not affect active configuration blocks.

**Result after upgrade:** All datastore and multi-tenant settings remain unchanged. Application continues connecting to the same external services.

**Verification:**

```bash
kubectl -n br-ccs get configmap br-ccs -o jsonpath='{.data.POSTGRES_HOST}'
kubectl -n br-ccs get configmap br-ccs -o jsonpath='{.data.REDIS_HOST}'
```

Expected output: Your configured hostnames (unchanged from v1.1.1).

## Preview changes before upgrading

```bash
helm diff upgrade br-ccs oci://registry-1.docker.io/lerianstudio/br-ccs-helm --version 1.1.2 -n br-ccs
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade br-ccs oci://registry-1.docker.io/lerianstudio/br-ccs-helm --version 1.1.2 -n br-ccs
```
