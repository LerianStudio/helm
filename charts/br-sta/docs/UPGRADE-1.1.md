<!-- {% raw %} -->
# Helm Upgrade from v1.0.x to v1.1.0

Chart 1.1.0 moves to app `1.5.0`, which serves both tenancy modes. Review your values overlay against this list before `helm upgrade`.

## Values the chart now refuses

| Key | Action |
|---|---|
| `rabbitmq` (the whole block) | Delete. The schema refuses it; the app has no RabbitMQ. |
| `manager.livenessProbe`, `manager.readinessProbe`, `worker.livenessProbe`, `worker.readinessProbe` (and `startupProbe`) | Delete. The health preset owns the probes; the render fails if one is set. |
| `manager.terminationGracePeriodSeconds`, `worker.terminationGracePeriodSeconds` | Delete. Tune `manager.health.drainSeconds` / `shutdownSeconds` (manager) and `worker.health.shutdownSeconds` (worker) instead. |
| `manager.image.tag`, `worker.image.tag`, `migrations.image.tag` below `1.5.0-rc.6` (the old default pinned `1.4.2`) | Delete the pin, or raise it to `1.5.0` or later. The render fails on an older tag, and on a `migrations.image.tag` below the higher of the manager's and the enabled worker's tag. |
| `MULTI_TENANT_ENABLED`, `STREAMING_TLS_ENABLED`, `STREAMING_SASL_ALLOW_PLAINTEXT`, `MULTI_TENANT_ALLOW_INSECURE_HTTP`, `MULTI_TENANT_REDIS_TLS`, `IDP_DECLARATION_ENABLED`, `STREAMING_TOPIC_AUTO_PROVISION`, `ENABLE_TELEMETRY` set to anything but `true` or `false` (`1`, `TRUE`, ...) | Write exactly `true` or `false`. The image refuses `1`, `t` and uppercase spellings at boot; the chart also refuses padded values, so its own checks read what the pod reads. |

## Settings now ignored without a warning

The chart no longer reads these; delete them, they have no effect:

- `global.datastores.redis.tls` and `.caCert` (`REDIS_TLS`, `REDIS_CA_CERT`): the app dials TLS unless `ALLOW_INSECURE_REDIS` is true (a `tls` set to false is refused while `ALLOW_INSECURE_REDIS` is false). A Valkey CA goes in `common.redis.caSecret`.
- `global.datastores.broker.*` and `common.datastores.broker.*` (RabbitMQ host, port, scheme, user).
- `common.rateLimit.*`.
- `common.app.deploymentMode` (`DEPLOYMENT_MODE`).
- `common.rabbitmq.*`, `common.businessEvents.*` and `common.reporterEvents.*`.
- `common.redis.*` tuning (`db`, `poolSize`, timeouts, retries, `masterName`, `protocol`).
- `global.kms` and `common.kms`: they render nothing (the image accepts only the envvar master-key provider).
- `common.aws.region`, `common.license.organizationIds`, `common.transfer.inboundLockClassId`.

## External Valkey without TLS

`ALLOW_INSECURE_REDIS` now defaults to `"false"` for an external Valkey (it stays `"true"` only with the bundled Valkey). The image dials TLS, so a plaintext Valkey connects to nothing: the scheduler leases and the pacing stop while the pods stay Ready.

- Valkey with TLS: nothing to do.
- Valkey without TLS: set `common.security.allowInsecureRedis: "true"` (a multi-tenant install refuses it in any environment that is not development-class).

## Command to upgrade

```bash
helm upgrade br-sta oci://ghcr.io/lerianstudio/br-sta-helm --version 1.1.0 -n br-sta -f my-values.yaml
```
<!-- {% endraw %} -->
