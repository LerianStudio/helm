# Helm Upgrade from v1.0.3 to v1.1.0

Chart 1.1.0 ships the br-ccs 1.2.0 image, which runs in single-tenant or multi-tenant mode (see the README). The render now refuses values the image no longer reads, and values the new image requires. Each line below is one refusal on an upgrade from 1.0.3, and what to do.

## Settings the render refuses

Delete these from `brCcs.configmap` (the allow-list rejects them); the image no longer reads them.

- `OUTBOX_ENABLED`: delete. The outbox is always on.
- `ORGANIZATION_IDS`: delete.
- `CRM_ORGANIZATION_ID`: delete. `CRM_URL` is the only CRM setting.
- `FETCHER_ENABLED`, `OBJECT_STORAGE_FETCHER_*`: delete. Also delete `FETCHER_CRYPTO_KEY` and `OBJECT_STORAGE_FETCHER_*_KEY` from `brCcs.secrets` (ignored, not refused).
- `DEPLOYMENT_MODE`, `DEFAULT_TENANT_ID`: delete. The mode is `brCcs.multiTenant.enabled`.
- `OBJECT_STORAGE_*_SSE_ALGORITHM: "aws:kms"` and `OBJECT_STORAGE_*_SSE_KMS_KEY_ID`: the image supports only `AES256` (or `none` in development). Set `AES256`, delete the key id.

## Values the chart refuses

- `brCcs.pdb`: delete. The health preset owns the PodDisruptionBudget (maxUnavailable 1).
- `brCcs.deploymentUpdate`: delete. The preset owns the rollout (maxSurge 25%, maxUnavailable 0).
- A non-empty `brCcs.readinessProbe`, `brCcs.livenessProbe` or `brCcs.terminationGracePeriodSeconds`: delete. Tune `brCcs.health.drainSeconds` and `brCcs.health.shutdownSeconds` instead.
- `brCcs.image.tag` below `1.2.0-beta.122`: remove the pin (the chart defaults to 1.2.0) or pin 1.2.0 or later. Older images do not serve the health port.

## Values the image now requires

- `STREAMING_BROKERS` (or `global.streaming.brokers`) in single-tenant mode: the image has no streaming off switch. `brCcs.streaming.enabled` and `brCcs.serviceDiscovery.enabled` are ignored; delete them.
- In multi-tenant mode (`brCcs.multiTenant.enabled: true`), set `brCcs.configmap.AWS_REGION` and use an external Valkey with TLS outside a development `ENV_NAME`; the bundled Valkey is refused. Use `REPORTER_TEMPLATE_NAME_*`, never `REPORTER_TEMPLATE_ID_*`.

## Preview and upgrade

```bash
helm diff upgrade br-ccs oci://registry-1.docker.io/lerianstudio/br-ccs-helm --version 1.1.0 -n br-ccs
helm upgrade br-ccs oci://registry-1.docker.io/lerianstudio/br-ccs-helm --version 1.1.0 -n br-ccs
```
