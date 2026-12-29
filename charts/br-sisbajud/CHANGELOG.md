# Br-sisbajud Changelog

## [1.8.3](https://github.com/LerianStudio/helm/releases/tag/br-sisbajud-v1.8.3)

🧰 Maintenance:
- Documentation for br-sisbajud now states that the chart and images require a pull secret. (#3821, @bedatty)

[Compare changes](https://github.com/LerianStudio/helm/compare/br-sisbajud-v1.8.2...br-sisbajud-v1.8.3)

---

## [1.8.2](https://github.com/LerianStudio/helm/releases/tag/br-sisbajud-v1.8.2)

🔄 Behavior changes:
- br-sisbajud no longer sets its own page size for return files, so the app default now applies. (#3752, @fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/br-sisbajud-v1.8.1...br-sisbajud-v1.8.2)

---

## [1.8.1](https://github.com/LerianStudio/helm/releases/tag/br-sisbajud-v1.8.1)

🧰 Maintenance:
- Automated update of the Helm chart components, bringing `br-sisbajud` to `br-sisbajud@1.5.1`, with no user-facing changes described. (#3455, @lerian-studio-midaz-push-bot)

[Compare changes](https://github.com/LerianStudio/helm/compare/br-sisbajud-v1.8.0...br-sisbajud-v1.8.1)

---

## [1.8.0](https://github.com/LerianStudio/helm/releases/tag/br-sisbajud-v1.8.0)

✨ Features:
- br-sisbajud can now mount a credential sidecar for IAM Roles Anywhere. (#3407, @fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/br-sisbajud-v1.7.1...br-sisbajud-v1.8.0)

---

## [1.7.1](https://github.com/LerianStudio/helm/releases/tag/br-sisbajud-v1.7.1)

🛠️ Fixes:
- Configuration values that the image already refuses at boot are now also refused at render time. Invalid settings are caught before deployment instead of when the image starts. (#3402, @fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/br-sisbajud-v1.7.0...br-sisbajud-v1.7.1)

---

## [1.7.0](https://github.com/LerianStudio/helm/releases/tag/br-sisbajud-v1.7.0)

✨ Features:
- br-sisbajud `1.5.0` can now be installed in both tenancy modes. (#3395, @fredcamaral)

🛠️ Fixes:
- The multi-tenant image and environment name are now gated, so they apply only where multi-tenant mode calls for them. (#3398, @fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/br-sisbajud-v1.6.0...br-sisbajud-v1.7.0)

---

## [1.6.0](https://github.com/LerianStudio/helm/releases/tag/br-sisbajud-v1.6.0)

Features:
- Serve the probes on the health port behind a switch, allowing for more flexible configuration. (@fredcamaral)

Improvements:
- Document when the main port serves the `/readyz` endpoint to provide better clarity on service readiness. (@fredcamaral)

Fixes:
- Remove the redundant assertion that the environment variable at index 0 repeats, streamlining the test process. (@fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/br-sisbajud-v1.5.1...br-sisbajud-v1.6.0)

---

## [1.5.1](https://github.com/LerianStudio/helm/releases/tag/br-sisbajud-v1.5.1)

Features:

- Documented the `ALLOW_INSECURE_OTEL` setting in `values.yaml` and included it in the `global.observability` example. (@guimoreirar)

Fixes:

- Allowed the modeled `ALLOW_INSECURE_OTEL` setting to override the chart Secret. (@guimoreirar)
- Ensured that a null `configmap ALLOW_INSECURE_OTEL` falls through to the appropriate configuration knob. (@guimoreirar)
- Modified the system to take `ALLOW_INSECURE_OTEL` from the modeled setting. (@guimoreirar)
- Adjusted the logic to count only a non-empty `ALLOW_INSECURE_OTEL` where the chart drops empty ones. (@guimoreirar)
- Maintained an `ALLOW_INSECURE_OTEL` from secrets or set it to empty when necessary. (@guimoreirar)
- Enabled the node-local OTEL hop to boot in production environments. (@guimoreirar)

Improvements:

- Bounded upgrade claims in the documentation. (@victorlazari)

[Compare changes](https://github.com/LerianStudio/helm/compare/br-sisbajud-v1.5.0...br-sisbajud-v1.5.1)

---

## [1.5.0](https://github.com/LerianStudio/helm/releases/tag/br-sisbajud-v1.5.0)

Features:
- Render the `ajud302b` STA document type. (@fredcamaral)

Improvements:
- Apply review fixes to chart documentation and upgrade guides. (@dy-shimizu, @gandalf-at-lerian)
- Cover `configmap` `LICENSE_KEY` and the app `1.1.0` license contract. (@gandalf-at-lerian)
- Migrate `IS_DEVELOPMENT` and `LICENSE_KEY` at their effective source. (@gandalf-at-lerian)
- List every `IS_DEVELOPMENT` path and qualify checksum/secret. (@gandalf-at-lerian)
- Add the verified `1.4.4` upgrade guide. (@fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/br-sisbajud-v1.4.4...br-sisbajud-v1.5.0)

---

## [1.4.4](https://github.com/LerianStudio/helm/releases/tag/br-sisbajud-v1.4.4)

Fixes:
- Require `LICENSE_KEY` in every environment to ensure proper configuration. (@fredcamaral)
- Render an explicit zero grace period to handle specific cases correctly. (@fredcamaral)

Improvements:
- Add verified upgrade guides for transitioning from `1.4.1` to `1.4.3`, providing clear instructions for users. (@fredcamaral)
- Correct chart documentation to align with templates and application code, ensuring accuracy and consistency. (@fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/br-sisbajud-v1.4.3...br-sisbajud-v1.4.4)

---

## [1.4.3](https://github.com/LerianStudio/helm/releases/tag/br-sisbajud-v1.4.3)

Fixes:

- Stopped rendering `IS_DEVELOPMENT` in the `br-sisbajud` component. (@fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/br-sisbajud-v1.4.2...br-sisbajud-v1.4.3)

---

## [1.4.2](https://github.com/LerianStudio/helm/releases/tag/br-sisbajud-v1.4.2)

Fixes:
- Set shutdown drain delay and increase pod grace period to 55 seconds. (@fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/br-sisbajud-v1.4.1...br-sisbajud-v1.4.2)

---

## [1.4.1](https://github.com/LerianStudio/helm/releases/tag/br-sisbajud-v1.4.1)

Features:

- Relicense the charts under Elastic License 2.0. (@fredcamaral)

Improvements:

- Add a Helm upgrade guide for `br-sisbajud` `v1.4.0`. (@victorlazari)

[Compare changes](https://github.com/LerianStudio/helm/compare/br-sisbajud-v1.4.0...br-sisbajud-v1.4.1)

---

## [1.4.0](https://github.com/LerianStudio/helm/releases/tag/br-sisbajud-v1.4.0)

Features:
- Released app `1.1.0`. (@brunobls)
- Render and validate AWS KMS key modes. (@brunobls)

Fixes:
- Refuse leading zeros in canonical tags. (@brunobls)
- Verify only canonical image tags. (@brunobls)
- Refuse digest-pinned tags without acknowledgment. (@brunobls)

Improvements:
- Refined KMS notes in the getting started guide. (@brunobls)
- Added AWS KMS key modes to the getting started guide. (@brunobls)
- Noted that AWS KMS knobs render only with AWS. (@brunobls)
- Clarified KMS knob precedence and trimmed documentation. (@brunobls)
- Aligned tag gate notes with canonical rules. (@brunobls)
- Documented canonical tags and gate limits. (@brunobls)
- Documented the unverifiable image tag acknowledgment. (@brunobls)
- Documented AWS KMS key mode values. (@brunobls)

[Compare changes](https://github.com/LerianStudio/helm/compare/br-sisbajud-v1.3.0...br-sisbajud-v1.4.0)

---

## [1.3.0](https://github.com/LerianStudio/helm/releases/tag/br-sisbajud-v1.3.0)

Features:
- Deploy the sisbajud mensageria. (@guimoreirar)

Fixes:
- Check the effective execution address, including extra environment variables. (@guimoreirar)
- Align configuration coverage with `sisbajud-v1.0.0`. (@guimoreirar)
- Pin application to `1.0.0` and guard the execution address. (@guimoreirar)

[Compare changes](https://github.com/LerianStudio/helm/compare/br-sisbajud-v1.2.0...br-sisbajud-v1.3.0)

