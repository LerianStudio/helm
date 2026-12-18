# Br-sta Changelog

## [1.3.0](https://github.com/LerianStudio/helm/releases/tag/br-sta-v1.3.0)

✨ Features:
- br-sta now accepts `aws-kms` as a master key provider. (#3592, @fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/br-sta-v1.2.2...br-sta-v1.3.0)

---

## [1.2.2](https://github.com/LerianStudio/helm/releases/tag/br-sta-v1.2.2)

🧰 Maintenance:
- Automated update of the four Helm chart components of br-sta to `1.6.1`. (#3464, @lerian-studio-midaz-push-bot)

[Compare changes](https://github.com/LerianStudio/helm/compare/br-sta-v1.2.1...br-sta-v1.2.2)

---

## [1.2.1](https://github.com/LerianStudio/helm/releases/tag/br-sta-v1.2.1)

🧰 Maintenance:
- Updated the br-sta Helm chart components `br-sta-manager`, `mock-sta-server`, `br-sta-worker` and `br-sta-migrations` to version `1.6.0`, as an automated update. (#3454, @lerian-studio-midaz-push-bot)

[Compare changes](https://github.com/LerianStudio/helm/compare/br-sta-v1.2.0...br-sta-v1.2.1)

---

## [1.2.0](https://github.com/LerianStudio/helm/releases/tag/br-sta-v1.2.0)

✨ Features:
- br-sta can now read the reporter artifact bucket. (#3448, @fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/br-sta-v1.1.2...br-sta-v1.2.0)

---

## [1.1.2](https://github.com/LerianStudio/helm/releases/tag/br-sta-v1.1.2)

⚠️ Breaking changes / action required:
- br-sta now refuses loose boolean values it previously accepted. Before upgrading, check that every client sends strict boolean values, or its requests may be rejected. (#3401, @fredcamaral)

✨ Features:
- br-sta no longer applies its retired-key filter, so keys that were previously filtered out are now let through. (#3401, @fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/br-sta-v1.1.1...br-sta-v1.1.2)

---

## [1.1.1](https://github.com/LerianStudio/helm/releases/tag/br-sta-v1.1.1)

🛠️ Fixes:
- Boolean settings that come from the shared common configuration are now read using br-sta's own set of values that count as true, so these settings are interpreted consistently with br-sta's other boolean settings. (#3397, @fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/br-sta-v1.1.0...br-sta-v1.1.1)

---

## [1.1.0](https://github.com/LerianStudio/helm/releases/tag/br-sta-v1.1.0)

✨ Features:
- br-sta `1.5.0` can now be installed in both tenancy modes. (#3393, @fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/br-sta-v1.0.12...br-sta-v1.1.0)

---

## [1.0.12](https://github.com/LerianStudio/helm/releases/tag/br-sta-v1.0.12)

🛠️ Fixes:
- Settings that the settings app `1.2.0` no longer reads have been dropped from br-sta. (#3012, @bedatty)

[Compare changes](https://github.com/LerianStudio/helm/compare/br-sta-v1.0.11...br-sta-v1.0.12)

---

## [1.0.11](https://github.com/LerianStudio/helm/releases/tag/br-sta-v1.0.11)

Features:
- Add documentation for `ALLOW_INSECURE_OTEL` in `values.yaml` and show `allowInsecureOtel` in the `global.observability` example. (@guimoreirar)

Fixes:
- Ensure the modeled `ALLOW_INSECURE_OTEL` setting takes precedence over the chart Secret. (@guimoreirar)
- Maintain a chart-Secret `ALLOW_INSECURE_OTEL` and document the setting. (@guimoreirar)
- Preserve a worker or common `ALLOW_INSECURE_OTEL` refusal. (@guimoreirar)
- Use the modeled setting for `ALLOW_INSECURE_OTEL`. (@guimoreirar)
- Count only a non-empty `ALLOW_INSECURE_OTEL` where the chart drops empty ones. (@guimoreirar)
- Ensure `ALLOW_INSECURE_OTEL` is set in `worker.configmap`. (@guimoreirar)
- Retain `ALLOW_INSECURE_OTEL` from secrets or set it empty. (@guimoreirar)
- Allow the node-local OTEL hop to boot in production. (@guimoreirar)

Improvements:
- Apply review fixes to chart documentation and upgrade guides. (@victorlazari, @gandalf-at-lerian)
- List worker environment override in documentation. (@victorlazari)
- Add Helm upgrade guide for `br-sta` `v1.0.10`. (@victorlazari)
- Clarify upgrade safety in documentation. (@victorlazari)
- Isolate historical license guidance in documentation. (@victorlazari)
- Qualify secret checksums in documentation. (@victorlazari)

[Compare changes](https://github.com/LerianStudio/helm/compare/br-sta-v1.0.10...br-sta-v1.0.11)

---

## [1.0.10](https://github.com/LerianStudio/helm/releases/tag/br-sta-v1.0.10)

Fixes:
- Update `br-sta-manager@1.4.2`, `br-sta-worker@1.4.2`, `br-sta-migrations@1.4.2`, and `mock-sta-server@1.4.2`. (@lerian-studio)

Improvements:
- Add Helm upgrade guide for `br-sta` `v1.0.9`. (@victorlazari)
- Add Helm upgrade guide for `br-sta` `v1.0.8`. (@victorlazari)
- Clarify upgrade safety. (@victorlazari)

[Compare changes](https://github.com/LerianStudio/helm/compare/br-sta-v1.0.9...br-sta-v1.0.10)

---

## [1.0.9](https://github.com/LerianStudio/helm/releases/tag/br-sta-v1.0.9)

Fixes:
- Update `br-sta-manager` to `1.4.1`. (@lerian-studio)
- Update `br-sta-worker` to `1.4.1`. (@lerian-studio)
- Update `br-sta-migrations` to `1.4.1`. (@lerian-studio)
- Update `mock-sta-server` to `1.4.1`. (@lerian-studio)

[Compare changes](https://github.com/LerianStudio/helm/compare/br-sta-v1.0.8...br-sta-v1.0.9)

---

## [1.0.8](https://github.com/LerianStudio/helm/releases/tag/br-sta-v1.0.8)

Fixes:
- Update `br-sta-manager@1.4.0`, `br-sta-worker@1.4.0`, `br-sta-migrations@1.4.0`, and `mock-sta-server@1.4.0` to ensure compatibility and resolve existing issues. (@lerian-studio)

Improvements:
- Correct the upgrade guide to provide clearer instructions and prevent potential user errors. (@victorlazari)

[Compare changes](https://github.com/LerianStudio/helm/compare/br-sta-v1.0.7...br-sta-v1.0.8)

---

## [1.0.7](https://github.com/LerianStudio/helm/releases/tag/br-sta-v1.0.7)

Features:
- Update `br-sta` to `1.3.0`. (@gandalf-at-lerian)

Fixes:
- Remove the organization ID from the development bundle note. (@bedatty)
- Maintain retired knobs as set-only for images below `1.3.0`. (@gandalf-at-lerian)
- Preserve `ORGANIZATION_IDS` for images pinned below `1.3.0`. (@gandalf-at-lerian)

Improvements:
- Wait for the old pods to stop before performing the `1.0.6` check. (@fredcamaral)
- Stop the `audit_outbox` writers before the `1.0.6` check. (@fredcamaral)
- Add the reviewed `1.0.6` upgrade guide. (@fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/br-sta-v1.0.6...br-sta-v1.0.7)

---

## [1.0.6](https://github.com/LerianStudio/helm/releases/tag/br-sta-v1.0.6)

Features:
- Update `br-sta` to `1.2.0`. (@bedatty, @gandalf-at-lerian)

Improvements:
- Add the verified `1.0.5` upgrade guide. (@fredcamaral)
- Point the mock pull secret step at the Kubernetes guide. (@fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/br-sta-v1.0.5...br-sta-v1.0.6)

---

## [1.0.5](https://github.com/LerianStudio/helm/releases/tag/br-sta-v1.0.5)

Features:

- Added verified upgrade guides for transitioning from version `1.0.3` to `1.0.4`. (@fredcamaral)

Improvements:

- Updated documentation to indicate that a pull credential is required for the mock STA image. (@fredcamaral)
- Corrected chart documentation to align with templates and application code. (@fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/br-sta-v1.0.4...br-sta-v1.0.5)

---

## [1.0.4](https://github.com/LerianStudio/helm/releases/tag/br-sta-v1.0.4)

Fixes:

- Stop rendering `IS_DEVELOPMENT` in the `br-sta` component. (@fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/br-sta-v1.0.3...br-sta-v1.0.4)

---

## [1.0.3](https://github.com/LerianStudio/helm/releases/tag/br-sta-v1.0.3)

Features:
- Add Helm upgrade guide for `br-sta` `v1.0.2`. (@guimoreirar)

Improvements:
- Relicense under Elastic License 2.0. (@fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/br-sta-v1.0.2...br-sta-v1.0.3)

---

## [1.0.2](https://github.com/LerianStudio/helm/releases/tag/br-sta-v1.0.2)

Features:
- Add a Helm upgrade guide for `br-sta` `v1.0.0`. (@guimoreirar)

Fixes:
- Correct factual errors in the README and the `1.0` upgrade guides for `br-sta`. (@gandalf-at-lerian)

[Compare changes](https://github.com/LerianStudio/helm/compare/br-sta-v1.0.1...br-sta-v1.0.2)

---

## [1.0.0](https://github.com/LerianStudio/helm/releases/tag/br-sta-v1.0.0)

Features:
- Drop the default image pull secret for `br-sta` as images are now public. (@guimoreirar)
- Add secretRefs to the `br-sta` chart. (@brunobls)
- Expose multi-tenant client tuning for `br-sta` as grouped values. (@guimoreirar)
- Track the first stable STA release (`app 1.0.0`) in `br-sta`. (@guimoreirar)
- Name the `br-sta` ingress after the manager Service and add deployment annotations. (@guimoreirar)
- Allow `br-sta` to keep an existing manager Service address. (@guimoreirar)
- Add a self-contained `br-sta` development bundle. (@guimoreirar)
- Add the `br-sta` chart (manager + worker) on lerian-common for `app 1.2.0-beta.16`. (@guimoreirar)
- Add extra volumes and mounts to the `br-sta` manager and worker. (@guimoreirar)

Fixes:
- Require the `br-sta` license in every environment. (@guimoreirar)
- Default `br-sta` streaming on again. (@brunobls)
- Keep `br-sta` streaming off by default like the other charts. (@brunobls)
- Keep `br-sta` streaming off by default in the template. (@brunobls)
- Enable streaming in the `br-sta` values template. (@brunobls)
- Run the `br-sta` migrations as Helm pre-install/pre-upgrade hooks against external Postgres. (@guimoreirar)
- Derive the `br-sta` RabbitMQ health check and fix the topics Job readiness. (@guimoreirar)
- Tighten `br-sta` extraEnvVars and CORS gates, and fix the README table. (@guimoreirar)
- Count `br-sta` extraEnvVars only when every app pod gets them, and emit `ACCESS_CONTROL_*` CORS keys. (@guimoreirar)

Improvements:
- Keep the `br-sta` license key out of Helm arguments. (@guimoreirar)
- Trim validation narrative and version history from the `br-sta` docs. (@guimoreirar)
- Flag the `br-sta` S3 endpoint and streaming coupling. (@brunobls)
- Describe the `br-sta` migrations as a hook Job. (@brunobls)
- Fold the `br-sta` production-mode validation into the runbook. (@guimoreirar)
- Add `br-sta` rollback, pull secret, and owners to the runbook. (@guimoreirar)
- State that the `br-sta` bundled infrastructure is for development and quickstart only. (@guimoreirar)
- Add the `br-sta` getting-started runbook. (@guimoreirar)
- Document the `br-sta` chart. (@guimoreirar)

[View all changes](https://github.com/LerianStudio/helm/commits/br-sta-v1.0.0)

