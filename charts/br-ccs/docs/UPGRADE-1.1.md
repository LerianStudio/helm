# Helm Upgrade from v1.0.3 to v1.1.0

Chart 1.1.0 ships the br-ccs 1.2.0 image, which runs in single-tenant or multi-tenant mode (see the README). The render now refuses values the image no longer reads, and values the new image requires. The lines below are the refusals that have a replacement or a reason worth knowing; any other `brCcs.configmap` key the render refuses: delete it, the image does not read it.

## Settings the render refuses

Delete these from `brCcs.configmap` (the allow-list rejects them); the image no longer reads them.

- `OUTBOX_ENABLED`: delete. The outbox is always on.
- `ORGANIZATION_IDS`: delete.
- `CRM_ORGANIZATION_ID`: delete.
- `FETCHER_ENABLED`, `OBJECT_STORAGE_FETCHER_*`: delete. Also delete `FETCHER_CRYPTO_KEY` and `OBJECT_STORAGE_FETCHER_*_KEY` from `brCcs.secrets` (ignored, not refused).
- `DEPLOYMENT_MODE`, `DEFAULT_TENANT_ID`: delete. The image does not read them.
- `REDIS_TLS`: delete. TLS is on unless `ALLOW_INSECURE_REDIS` is set.
- `SHUTDOWN_DRAIN_GRACE_PERIOD_SEC`, `SHUTDOWN_TOTAL_TIMEOUT_SEC`: delete. Set `brCcs.health.drainSeconds` and `brCcs.health.shutdownSeconds`.
- Secret-named keys the old allow-list let into the configmap (`LICENSE_KEY`, `POSTGRES_PASSWORD`, `STA_CLIENT_SECRET` and the like): move them to `brCcs.secrets`.
- `OBJECT_STORAGE_*_SSE_ALGORITHM: "aws:kms"` and `OBJECT_STORAGE_*_SSE_KMS_KEY_ID`: the image supports only `AES256` (or `none` in development). Set `AES256`, delete the key id.

## Values the chart refuses

- `brCcs.pdb`: delete. The health preset owns the PodDisruptionBudget (maxUnavailable 1).
- `brCcs.deploymentUpdate`: delete. The preset owns the rollout (maxSurge 25%, maxUnavailable 0).
- `brCcs.secrets.REDIS_CA_CERT`: delete. The image reads the Valkey CA only from a file; put the PEM in a Secret under the key `valkey-ca.pem` and name it in `brCcs.valkeyCaSecret`.
- A non-empty `brCcs.readinessProbe`, `brCcs.livenessProbe` or `brCcs.terminationGracePeriodSeconds`: delete. Tune `brCcs.health.drainSeconds` and `brCcs.health.shutdownSeconds` instead.
- `brCcs.image.tag` below `1.2.0-beta.122`: remove the pin (the chart defaults to 1.2.0) or pin 1.2.0 or later. Older images do not serve the health port.

## Values the image now requires

- `STREAMING_BROKERS` (or `global.streaming.brokers`) in single-tenant mode: the image has no streaming off switch. Outside a development `ENV_NAME` it also requires TLS and SASL on that broker leg: `STREAMING_TLS_ENABLED=true`, `STREAMING_SASL_MECHANISM`, `STREAMING_SASL_USERNAME` and `brCcs.secrets.STREAMING_SASL_PASSWORD`. `brCcs.streaming.enabled` and `brCcs.serviceDiscovery.enabled` are ignored; delete them.
- In multi-tenant mode (`brCcs.multiTenant.enabled: true`), set `brCcs.configmap.AWS_REGION` and use an external Valkey with TLS outside a development `ENV_NAME`; the bundled Valkey is refused. There the buckets default to `OBJECT_STORAGE_*_DISABLE_SSL=false` and the tenant-event Redis to `MULTI_TENANT_REDIS_TLS=true`; the render refuses the plaintext values. Use `REPORTER_TEMPLATE_NAME_*`, never `REPORTER_TEMPLATE_ID_*`.

## Preview and upgrade

Without `-f`, `helm upgrade` reuses the values of the old release, so edit them first: export, fix the keys above, pass the file.

```bash
helm get values br-ccs -n br-ccs -o yaml > values-br-ccs.yaml
# edit values-br-ccs.yaml
helm diff upgrade br-ccs oci://registry-1.docker.io/lerianstudio/br-ccs-helm --version 1.1.0 -n br-ccs -f values-br-ccs.yaml
helm upgrade br-ccs oci://registry-1.docker.io/lerianstudio/br-ccs-helm --version 1.1.0 -n br-ccs -f values-br-ccs.yaml
```
