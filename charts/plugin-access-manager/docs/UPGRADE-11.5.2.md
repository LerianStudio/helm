# Helm Upgrade from v11.5.1 to v11.5.2

# Topics

- **[Before you upgrade](#before-you-upgrade)**
- **[Application Updates](#application-updates)**
  - [1. Identity Service Update (3.24.1 → 3.24.3)](#1-identity-service-update-3241--3243)
  - [2. Auth Service Update (3.24.1 → 3.24.3)](#2-auth-service-update-3241--3243)
  - [3. Caradhras Service Update (2.8.0 → 2.8.3)](#3-caradhras-service-update-280--283)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

# Before you upgrade

This release brings Caradhras from 2.8.0 to 2.8.3, and from 2.8.2 on e-mail is no longer a second factor: a person enrolls only the authenticator app or a passkey. The upgrade needs action first.

Follow the steps in [Caradhras 2.8.2](../README.md#caradhras-282) of the chart README, in the order they are written. They cover the clients that sign people in (Product Console `3.2.0` or later), the notice to the people who use e-mail codes, a second administrator, the stored MFA lists, the order of pinned image tags and the rollback. An upgrade without them can leave people unable to sign in or to enroll the app.

# Application Updates

This patch release updates the application versions for three components: identity, auth, and caradhras.

### 1. Identity Service Update (3.24.1 → 3.24.3)

The identity service image has been updated from version 3.24.1 to 3.24.3.

**What changed:**

| Setting | v11.5.1 | v11.5.2 |
|---------|---------|---------|
| `appVersion` (Chart.yaml) | 3.24.1 | 3.24.3 |
| `identity.image.tag` | 3.24.1 | 3.24.3 |

**Why this matters:**

- **Bug fixes**: Version 3.24.3 includes fixes from the upstream identity service
- **Automatic rollout**: The Deployment will perform a rolling update to the new image version
- **No configuration changes**: The image tag is the only change; all other identity settings remain unchanged

**Operational impact:**

The identity Deployment will perform a rolling update when you upgrade the chart. The rollout strategy is controlled by your existing `identity.deploymentStrategy` setting (or `auth.deploymentStrategy` if `identity.deploymentStrategy` is not set). Pods will be replaced one at a time according to your configured strategy.

> **Note:** Complete the steps in [Before you upgrade](#before-you-upgrade) first. The upgrade then pulls and deploys the new image version.

### 2. Auth Service Update (3.24.1 → 3.24.3)

The auth service image has been updated from version 3.24.1 to 3.24.3, matching the identity service version.

**What changed:**

| Setting | v11.5.1 | v11.5.2 |
|---------|---------|---------|
| `auth.image.tag` | 3.24.1 | 3.24.3 |

**Why this matters:**

- **Bug fixes**: Version 3.24.3 includes fixes from the upstream auth service
- **Version alignment**: Auth and identity services are now on the same patch version
- **Automatic rollout**: The Deployment will perform a rolling update to the new image version

**Operational impact:**

The auth Deployment will perform a rolling update when you upgrade the chart. The rollout strategy is controlled by your `auth.deploymentStrategy` setting. Pods will be replaced according to your configured strategy.

> **Note:** Complete the steps in [Before you upgrade](#before-you-upgrade) first. The upgrade then pulls and deploys the new image version.

### 3. Caradhras Service Update (2.8.0 → 2.8.3)

The caradhras service image has been updated from version 2.8.0 to 2.8.3.

**What changed:**

| Setting | v11.5.1 | v11.5.2 |
|---------|---------|---------|
| `caradhras.image.tag` | 2.8.0 | 2.8.3 |

**Why this matters:**

- **Bug fixes**: Version 2.8.3 includes three patch releases worth of fixes from the upstream caradhras service
- **Second factor (2.8.2)**: E-mail is no longer a second factor; see [Before you upgrade](#before-you-upgrade)
- **Refused sign-in address (2.8.3)**: A sign-in refused by an entry-IP list answers `CRDH-2017` instead of `CRDH-0003`. Only a client that calls Caradhras directly and matches that code needs a change
- **Automatic rollout**: The Deployment will perform a rolling update to the new image version
- **Migration compatibility**: The caradhras-migrations image version is independent and does not change in this release

**Operational impact:**

The caradhras Deployment will perform a rolling update when you upgrade the chart. If your chart version includes the migrate init container (introduced in v9.5.4), each new pod will run migrations before starting the caradhras container. The migration is typically a quick no-op when the schema is already current.

> **Note:** Complete the steps in [Before you upgrade](#before-you-upgrade) first. The upgrade then pulls and deploys the new image version. The caradhras-migrations image tag (controlled by `caradhras.migrations.image.tag`) is not changed by this release.

**Image pull considerations:**

All three services use `pullPolicy: Always` by default. The upgrade will pull the new image tags from the configured registries:

- Identity: `ghcr.io/lerianstudio/plugin-identity:3.24.3`
- Auth: `ghcr.io/lerianstudio/plugin-auth:3.24.3`
- Caradhras: `ghcr.io/lerianstudio/caradhras:2.8.3`

Ensure your cluster has network access to `ghcr.io` or that these images are available in your configured image registry mirror.

## Preview changes before upgrading

```bash
helm diff upgrade plugin-access-manager oci://registry-1.docker.io/lerianstudio/plugin-access-manager -n midaz-plugins --version 11.5.2
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade plugin-access-manager oci://registry-1.docker.io/lerianstudio/plugin-access-manager -n midaz-plugins --version 11.5.2
```
