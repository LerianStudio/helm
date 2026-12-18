# Helm Upgrade from v2.2.15 to v2.3.0

## Topics

- **[Features](#features)**
  - [1. GCP federation keys accepted in streamingHub.configmap](#1-gcp-federation-keys-accepted-in-streaminghubconfigmap)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

---

## Features

The default application version stays at `3.11.1`. With the same values the rendered manifests are identical to 2.2.15 apart from the `helm.sh/chart` labels, so the upgrade does not restart any pod.

### 1. GCP federation keys accepted in streamingHub.configmap

| Setting | v2.2.15 | v2.3.0 |
|---------|---------|--------|
| `streamingHub.configmap.STREAMING_HUB_GCP_WIF_AUDIENCE` | Rejected by the schema | Accepted; rendered only when set |
| `streamingHub.configmap.STREAMING_HUB_GCP_FEDERATION_ROLE_ARN` | Rejected by the schema | Accepted; rendered only when set |

Chart 2.2.15 rejected both keys under `streamingHub.configmap`. Neither has a chart default: the ConfigMap carries a key only when you set it. Both configure the hub's GCP Pub/Sub federated mode, and neither is a secret:

- `STREAMING_HUB_GCP_WIF_AUDIENCE`: the workload identity pool provider the hub exchanges its AWS identity at, in the form `//iam.googleapis.com/projects/<NUM>/locations/global/workloadIdentityPools/<POOL>/providers/<PROVIDER>`.
- `STREAMING_HUB_GCP_FEDERATION_ROLE_ARN`: the AWS role the hub assumes to form the Google subject that the tenant who owns the Pub/Sub sink grants `roles/pubsub.publisher` to. The role name must be 51 characters or fewer.

Federated mode is not configured while either key is empty: the setup-artifacts route answers `501 setup_artifacts_not_configured` for a `gcp_pubsub` sink.

The default image of chart 2.3.0 (application `3.11.1`) has no GCP Pub/Sub support and ignores these keys. Support starts in application `3.12.0`, so set `streamingHub.image.tag` to `3.12.0` or later, or move to chart 2.3.2 or later, the first to default to an image that has it (`3.12.1`).

**Configuration:**

```yaml
streamingHub:
  configmap:
    STREAMING_HUB_GCP_WIF_AUDIENCE: "//iam.googleapis.com/projects/<NUM>/locations/global/workloadIdentityPools/<POOL>/providers/<PROVIDER>"
    STREAMING_HUB_GCP_FEDERATION_ROLE_ARN: "arn:aws:iam::<ACCOUNT>:role/<ROLE>"
```

**Migration required:** None for the chart upgrade itself. With neither key set, nothing changes. Setting either key changes the ConfigMap, so every Deployment rolls.

**Moving the image to 3.12.0 or later needs that image's database migrations.** Application `3.12.0` requires database schema 54 (`3.11.1` required 53), and a pod turns ready only once the schema is at or above the version its image requires. The chart default `streamingHub.migrations.enabled=false` applies no migrations, so new pods stay not ready until you apply them: enable the migrations Job (`streamingHub.migrations.enabled=true`; its image tag follows `streamingHub.image.tag`) or run the migrations yourself before the rollout (see the Migrations entry in the README's [Chart Contract](../README.md#chart-contract) for the Job's DSN source). Upgrading to chart 2.3.2 or later is an image change too (2.3.2 defaults to `3.12.1`, later charts to newer images) and needs the same step for the image it ships.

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
