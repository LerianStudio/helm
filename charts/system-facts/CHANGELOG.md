# System-facts Changelog

## [1.5.0](https://github.com/LerianStudio/helm/releases/tag/system-facts-v1.5.0)

⚠️ Breaking changes / action required:
- Background processing now reads the new environment variables `MULTI_TENANT_URL` and `MULTI_TENANT_SERVICE_API_KEY`. Set `MULTI_TENANT_URL` in your deployment; `MULTI_TENANT_SERVICE_API_KEY` is optional. (#3588, @lerian-studio-midaz-push-bot)

✨ Features:
- Background processing now emits OpenTelemetry telemetry, so you can observe it in your existing monitoring tools. (#3588, @lerian-studio-midaz-push-bot)

🔄 Behavior changes:
- Background processing now skips tenants that are not linked to System Facts instead of handling them. (#3588, @lerian-studio-midaz-push-bot)

🧰 Maintenance:
- Updated the system-facts release to version `1.3.0`. (#3588, @lerian-studio-midaz-push-bot)

[Compare changes](https://github.com/LerianStudio/helm/compare/system-facts-v1.4.0...system-facts-v1.5.0)

---

## [1.4.0](https://github.com/LerianStudio/helm/releases/tag/system-facts-v1.4.0)

✨ Features:
- Added support for AWS IAM Roles Anywhere, so the deployment can authenticate to AWS through IAM Roles Anywhere. (#3458, @lerian-studio-midaz-push-bot)

🧰 Maintenance:
- Automated Helm chart update that moves the system-facts component to version `1.2.0`.

[Compare changes](https://github.com/LerianStudio/helm/compare/system-facts-v1.3.3...system-facts-v1.4.0)

---

## [1.3.3](https://github.com/LerianStudio/helm/releases/tag/system-facts-v1.3.3)

🛠️ Fixes:
- The database migrations job of system-facts is now run as a Helm hook, so migrations are handled as part of the Helm release lifecycle. (#3485, @bedatty)

[Compare changes](https://github.com/LerianStudio/helm/compare/system-facts-v1.3.2...system-facts-v1.3.3)

---

## [1.3.2](https://github.com/LerianStudio/helm/releases/tag/system-facts-v1.3.2)

Fixes:
- Allow the modeled `ALLOW_INSECURE_OTEL` setting to override the chart Secret configuration. (@guimoreirar)
- Ensure the chart-Secret `ALLOW_INSECURE_OTEL` is maintained and rendered with the collector off. (@guimoreirar)
- Source `ALLOW_INSECURE_OTEL` from the modeled setting. (@guimoreirar)
- Check `system-facts.secrets` instead of the unrendered configmap key. (@guimoreirar)

Improvements:
- Document `ALLOW_INSECURE_OTEL` in `values.yaml`. (@guimoreirar)
- Include `allowInsecureOtel` in the `global.observability` example. (@guimoreirar)
- Correct the system-facts ingress default. (@victorlazari)
- Correct system facts upgrade safety. (@victorlazari)

[Compare changes](https://github.com/LerianStudio/helm/compare/system-facts-v1.3.1...system-facts-v1.3.2)

---

## [1.3.1](https://github.com/LerianStudio/helm/releases/tag/system-facts-v1.3.1)

Fixes:
- Ensure the migrations pod is excluded from the API service. (@fredcamaral)
- Ensure the migrations pod is excluded from the API disruption budget. (@fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/system-facts-v1.3.0...system-facts-v1.3.1)

---

## [1.3.0](https://github.com/LerianStudio/helm/releases/tag/system-facts-v1.3.0)

Features:
- Serve system-facts probes on the health port `8099`. (@fredcamaral)

Improvements:
- Assert the system-facts ingress routes to the main port. (@fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/system-facts-v1.2.0...system-facts-v1.3.0)

---

## [1.2.0](https://github.com/LerianStudio/helm/releases/tag/system-facts-v1.2.0)

Features:
- Add an optional license file mount to system-facts. (@fredcamaral)

Fixes:
- Use a placeholder ingress host for system-facts and remove the chart label from pods. (@fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/system-facts-v1.1.3...system-facts-v1.2.0)

---

## [1.1.3](https://github.com/LerianStudio/helm/releases/tag/system-facts-v1.1.3)

Fixes:
- Ensure the system-facts values template boots correctly. (@fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/system-facts-v1.1.2...system-facts-v1.1.3)

---

## [1.1.2](https://github.com/LerianStudio/helm/releases/tag/system-facts-v1.1.2)

Fixes:
- Adjusted the API grace period to accommodate a `15s` drain delay. (@fredcamaral)
- Set the API pod shutdown grace period to `52s`. (@fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/system-facts-v1.1.1...system-facts-v1.1.2)

---

## [1.1.1](https://github.com/LerianStudio/helm/releases/tag/system-facts-v1.1.1)

Fixes:
- Removed the `LICENSE_ENABLED` switch from system-facts. (@fredcamaral)

Improvements:
- Added a Helm upgrade guide for system-facts `v1.0.2`. (@victorlazari)
- Reviewed and updated the system-facts `v1.1.0` upgrade guide. (@victorlazari, @gandalf-at-lerian)
- Corrected values reuse and migration hook in the system-facts `v1.0.2` upgrade guide. (@gandalf-at-lerian)

[Compare changes](https://github.com/LerianStudio/helm/compare/system-facts-v1.1.0...system-facts-v1.1.1)

---

## [1.1.0](https://github.com/LerianStudio/helm/releases/tag/system-facts-v1.1.0)

Features:
- Render the system-facts RI declaration environment through `lerian-common.idp`. (@qnen)

Improvements:
- Expect the worker image at `appVersion` `1.1.0` in system-facts tests. (@qnen)

[Compare changes](https://github.com/LerianStudio/helm/compare/system-facts-v1.0.2...system-facts-v1.1.0)

---

## [1.0.2](https://github.com/LerianStudio/helm/releases/tag/system-facts-v1.0.2)

Fixes:
- Update `system-facts` to `1.1.0`. (@guimoreirar, @lerian-studio)

Improvements:
- Add Helm upgrade guide for `system-facts` `v1.0.1`. (@guimoreirar)

[Compare changes](https://github.com/LerianStudio/helm/compare/system-facts-v1.0.1...system-facts-v1.0.2)

---

## [1.0.1](https://github.com/LerianStudio/helm/releases/tag/system-facts-v1.0.1)

Features:

- Documented the Access Manager prerequisite for system-facts. (@gandalf-at-lerian)
- Added a Helm upgrade guide for `system-facts` `v1.0.0`. (@guimoreirar)

[Compare changes](https://github.com/LerianStudio/helm/compare/system-facts-v1.0.0...system-facts-v1.0.1)

---

## [1.0.0](https://github.com/LerianStudio/helm/releases/tag/system-facts-v1.0.0)

Features:
- Introduced the system-facts chart for app `1.0.0-beta.29`. (@gandalf-at-lerian)

Fixes:
- Implemented a guard for the Postgres bootstrap and corrected the migrations tag example. (@guimoreirar)
- Addressed findings from the CodeRabbit review. (@guimoreirar)

[View all changes](https://github.com/LerianStudio/helm/commits/system-facts-v1.0.0)

