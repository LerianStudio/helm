# Plugin-br-payments Changelog

## [3.4.0](https://github.com/LerianStudio/helm/releases/tag/plugin-br-payments-v3.4.0)

✨ Features:
- The plugin now accepts receiver and payer keys for payments. (#3584, @arthurkz)

[Compare changes](https://github.com/LerianStudio/helm/compare/plugin-br-payments-v3.3.0...plugin-br-payments-v3.4.0)

---

## [3.3.0](https://github.com/LerianStudio/helm/releases/tag/plugin-br-payments-v3.3.0)

✨ Features:
- The plugin now accepts the provider and PCR rail bundle keys that version `1.9.0` reads. (#3561, @arthurkz)

[Compare changes](https://github.com/LerianStudio/helm/compare/plugin-br-payments-v3.2.0...plugin-br-payments-v3.3.0)

---

## [3.2.0](https://github.com/LerianStudio/helm/releases/tag/plugin-br-payments-v3.2.0)

✨ Features:
- The plugin now accepts an additional set of webhook ingress route keys in its configuration, so setups that use those keys are no longer rejected. (#3548, @arthurkz)

[Compare changes](https://github.com/LerianStudio/helm/compare/plugin-br-payments-v3.1.0...plugin-br-payments-v3.2.0)

---

## [3.1.0](https://github.com/LerianStudio/helm/releases/tag/plugin-br-payments-v3.1.0)

✨ Features:
- The plugin now accepts the Streaming Hub keys, so they can be used with plugin-br-payments. (#3488, @arthurkz)

[Compare changes](https://github.com/LerianStudio/helm/compare/plugin-br-payments-v3.0.0...plugin-br-payments-v3.1.0)

---

## [3.0.0](https://github.com/LerianStudio/helm/releases/tag/plugin-br-payments-v3.0.0)

⚠️ Breaking changes / action required:
- The bundled Valkey is now on by default, and in production the chart will not render on `helm upgrade` until a Valkey password is defined. Before upgrading, set `valkey.auth.existingSecret` (the key defaults to `valkey-password` and is set with `valkey.auth.existingSecretPasswordKey`). Alternatively, set `valkey.enabled=false` while your pinned app image does not use Valkey yet. This applies to every environment rendered by Argo CD, not only production, and the default adds the Valkey workloads to every existing release. The README section "Upgrading to the Valkey rate limiter (breaking change)" explains the pre-upgrade step and how to leave the deferral. (#3447, @Carlao-LERIAN)
- The plugin-br-payments components are updated to `1.8.0`, which introduces new environment variables that may require configuration. Review your values for the new variables before upgrading. (#3433, @lerian-studio-midaz-push-bot)

✨ Features:
- The rate limiter now counts its limits in a Valkey instance, so the limit holds across replicas instead of multiplying by the pod count. The app logs in as the `default` user with a password and no custom ACL, and `REDIS_USER` is not rendered by default, so only the password is sent. (#3447, @Carlao-LERIAN)

🧰 Maintenance:
- Added Helm upgrade guides to the documentation for plugin-br-payments `v2.8.0` and `v2.9.0`. (#3362, #3367, @lerian-studio-midaz-push-bot)

[Compare changes](https://github.com/LerianStudio/helm/compare/plugin-br-payments-v2.9.0...plugin-br-payments-v3.0.0)

---

## [2.9.0](https://github.com/LerianStudio/helm/releases/tag/plugin-br-payments-v2.9.0)

⚠️ Breaking changes / action required:
- plugin-br-payments is updated to `1.7.0` and introduces new environment variables that may require configuration. Before upgrading, review your deployment configuration and set any new variables your environment needs. (#3364, @lerian-studio-midaz-push-bot)

[Compare changes](https://github.com/LerianStudio/helm/compare/plugin-br-payments-v2.8.0...plugin-br-payments-v2.9.0)

---

## [2.8.0](https://github.com/LerianStudio/helm/releases/tag/plugin-br-payments-v2.8.0)

✨ Features:
- The plugin now renders the source keys of its accounting routes. (#3337, @arthurkz)

[Compare changes](https://github.com/LerianStudio/helm/compare/plugin-br-payments-v2.7.2...plugin-br-payments-v2.8.0)

---

## [2.7.2](https://github.com/LerianStudio/helm/releases/tag/plugin-br-payments-v2.7.2)

Fixes:
- Update `plugin-br-payments` to `@1.6.0`. (@lerian-studio)

[Compare changes](https://github.com/LerianStudio/helm/compare/plugin-br-payments-v2.7.1...plugin-br-payments-v2.7.2)

---

## [2.7.1](https://github.com/LerianStudio/helm/releases/tag/plugin-br-payments-v2.7.1)

Fixes:
- Update `plugin-br-payments` to `@1.5.1`. (@lerian-studio)

Improvements:
- Add Helm upgrade guide for `plugin-br-payments` `v2.3.0`. (@victorlazari)
- Document sandbox simulation under `ENV_NAME=production` in `plugin-br-payments`. (@arthurkz)

[Compare changes](https://github.com/LerianStudio/helm/compare/plugin-br-payments-v2.7.0...plugin-br-payments-v2.7.1)

---

## [2.7.0](https://github.com/LerianStudio/helm/releases/tag/plugin-br-payments-v2.7.0)

Features:

- Wire the `plugin-br-payments` `1.5.0` environment variables into the chart. (@guimoreirar)
- Update `plugin-br-payments` to `1.5.0` with new environment variables. (@lerian-studio)

[Compare changes](https://github.com/LerianStudio/helm/compare/plugin-br-payments-v2.6.0...plugin-br-payments-v2.7.0)

---

## [2.6.0](https://github.com/LerianStudio/helm/releases/tag/plugin-br-payments-v2.6.0)

Features:
- Accept the sandbox `fakebtg` admin key in `plugin-br-payments`. (@arthurkz)

Improvements:
- Add a Helm upgrade guide for `plugin-br-payments` `v2.5.1`. (@victorlazari)
- Clarify the upgrade process for `plugin-br-payments` `2.5.1`. (@victorlazari)
- Add a Helm upgrade guide for `plugin-br-payments` `v2.5.0`. (@victorlazari)
- Add a Helm upgrade guide for `plugin-br-payments` `v2.3.1`. (@victorlazari)
- Add TLS cutover recovery steps. (@victorlazari)
- Clarify the TLS contract for `plugin-br-payments`. (@victorlazari)

Fixes:
- Correct the payments upgrade guidance. (@victorlazari)

[Compare changes](https://github.com/LerianStudio/helm/compare/plugin-br-payments-v2.5.1...plugin-br-payments-v2.6.0)

---

## [2.5.1](https://github.com/LerianStudio/helm/releases/tag/plugin-br-payments-v2.5.1)

Features:
- Updated `plugin-br-payments` to `@1.4.0`. (@bedatty, @lerian-studio)

Improvements:
- Added a Helm upgrade guide for `plugin-br-payments` `v2.4.0`. (@victorlazari)

[Compare changes](https://github.com/LerianStudio/helm/compare/plugin-br-payments-v2.5.0...plugin-br-payments-v2.5.1)

---

## [2.5.0](https://github.com/LerianStudio/helm/releases/tag/plugin-br-payments-v2.5.0)

Features:
- Accept sandbox simulation keys in `plugin-br-payments`. (@arthurkz)

Fixes:
- Render `TRUSTED_PROXIES` and HTTP timeouts for `plugin-br-payments`. (@MarcoBuarque)

[Compare changes](https://github.com/LerianStudio/helm/compare/plugin-br-payments-v2.4.0...plugin-br-payments-v2.5.0)

---

## [2.4.0](https://github.com/LerianStudio/helm/releases/tag/plugin-br-payments-v2.4.0)

Features:

- Update `plugin-br-payments` to `1.3.0`, introducing new environment variables. (@lerian-studio)

[Compare changes](https://github.com/LerianStudio/helm/compare/plugin-br-payments-v2.3.1...plugin-br-payments-v2.4.0)

---

## [2.3.1](https://github.com/LerianStudio/helm/releases/tag/plugin-br-payments-v2.3.1)

Fixes:
- Removed the main-listener native TLS keys from `plugin-br-payments`. (@fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/plugin-br-payments-v2.3.0...plugin-br-payments-v2.3.1)

---

## [2.3.0](https://github.com/LerianStudio/helm/releases/tag/plugin-br-payments-v2.3.0)

Features:
- Added a license file mount and migrator key to `plugin-br-payments`. (@fredcamaral)

Fixes:
- Projected only the license key in the license file volume for `plugin-br-payments`. (@fredcamaral)

Improvements:
- Added the `plugin-br-payments` `2.2.2` upgrade guide. (@fredcamaral)
- Marked the release and namespace as examples in the `2.2.2` guide for `plugin-br-payments`. (@fredcamaral)
- Stated the `REQUEST_TIMEOUT_SEC` floor in the `2.2.2` guide for `plugin-br-payments`. (@fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/plugin-br-payments-v2.2.2...plugin-br-payments-v2.3.0)

---

## [2.2.2](https://github.com/LerianStudio/helm/releases/tag/plugin-br-payments-v2.2.2)

Fixes:

- Keep control-plane guard on API pods and trim comments to ensure proper functionality. (@fredcamaral)
- Align starter overlay, schema, and pod labels for consistency. (@fredcamaral)

Improvements:

- Fix secret commands in the `plugin-br-payments` `1.1.2` documentation to ensure accuracy. (@fredcamaral)
- Correct the upgrade guide for `plugin-br-payments` `1.1.2` to provide clear instructions. (@fredcamaral)
- Add verified upgrade guides for versions `1.1.3` to `2.2.1` to assist users in transitioning between versions. (@fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/plugin-br-payments-v2.2.1...plugin-br-payments-v2.2.2)

---

## [2.2.1](https://github.com/LerianStudio/helm/releases/tag/plugin-br-payments-v2.2.1)

Fixes:
- Updated charts to use stable payments `1.2.0`. (@fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/plugin-br-payments-v2.2.0...plugin-br-payments-v2.2.1)

---

## [1.0.0-beta.2] — Unreleased

### Changed

- **BREAKING:** Renamed provider integration value keys from `PROVIDER_*` to `BTG_*`
  to align with the names the `plugin-br-payments` binary actually reads
  (`internal/bootstrap/config.go`). Affected keys:
  - `app.configmap.PROVIDER_API_BASE_URL` → `app.configmap.BTG_API_BASE_URL`
  - `app.configmap.PROVIDER_AUTH_URL` → `app.configmap.BTG_AUTH_URL`
  - `app.configmap.PROVIDER_TOKEN_REFRESH_INTERVAL` → `app.configmap.BTG_TOKEN_REFRESH_INTERVAL`
  - `app.secrets.PROVIDER_CLIENT_ID` → `app.secrets.BTG_CLIENT_ID`
  - `app.secrets.PROVIDER_CLIENT_SECRET` → `app.secrets.BTG_CLIENT_SECRET`
  - `app.secrets.PROVIDER_WEBHOOK_SECRET` → `app.secrets.BTG_WEBHOOK_SECRET`

  Existing deployments must rename these keys in their values overlays in the
  same change set that pins to chart version `1.0.0-beta.2` or later. The
  previous `PROVIDER_*` keys were never consumed by the running binary, so the
  token reconciliation worker remained idle in any environment that relied on
  them.

## [0.1.0] — Unreleased

### Added

- Initial Helm chart for the `plugin-br-payments` service.
- Single Deployment running the `/app` binary with `SERVICE_TYPE=both` —
  HTTP API, reconciliation worker, outbox dispatcher, and webhook delivery
  all run as goroutines in one process.
- PostgreSQL 17 subchart dependency (Bitnami `bitnamisecure/postgresql:latest`,
  Bitnami's free repo after the August 2025 image migration) with replication
  enabled by default.
- Optional `bootstrap-postgres` Job for externally managed PostgreSQL deployments
  (creates database, role, and grants idempotently).
- Canonical Lerian readiness contract (matches `docs/readyz-guide.md` in the plugin):
  - `livenessProbe` -> `/health`
  - `readinessProbe` -> `/readyz`
  - `terminationGracePeriodSeconds: 60`
- Multi-tenancy support: when `MULTI_TENANCY_ENABLED=true`, the chart enforces
  `MULTI_TENANT_MANAGER_URL` and `MULTI_TENANT_SERVICE_API_KEY`.
- Worker secrets validation: when `SERVICE_TYPE` includes the worker
  (`both` or `worker`), the chart enforces `INTERNAL_API_KEY` (>=32 chars)
  and `CREDENTIAL_ENCRYPTION_KEY` (base64 AES-256). When `SERVICE_TYPE=api`,
  it enforces `INTERNAL_WORKER_URL` and `INTERNAL_API_KEY`.
- Validation helpers fail-fast on missing `OUTBOX_ENABLED`, provider, Midaz, and
  PostgreSQL configuration.
- Optional integration with `otel-collector-lerian` for host-level OTLP injection.
- HPA + PDB.
- Ingress template (disabled by default).
- `SERVER_ADDRESS` defaults to `0.0.0.0:8080` so the in-pod bind reaches all
  interfaces. The plugin's `ServerAddress()` rewrites empty-host values to
  `localhost`, which would break kubelet probes if left as `:8080`.

### Verified

Tested in a live K3s cluster with `appVersion 1.0.0-beta.9`:
helm lint passes; helm install succeeds end-to-end; deployment reaches
`2/2 Ready`; `/health`, `/readyz`, and `/version` all return 200 via the
generated Service; the readyz response reports `postgres`, `midaz`, and
`provider` checks all `up`.

