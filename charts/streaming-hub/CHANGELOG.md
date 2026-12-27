# Streaming-hub Changelog

## [2.4.1](https://github.com/LerianStudio/helm/releases/tag/streaming-hub-v2.4.1)

🧰 Maintenance:
- Updated the Helm chart components to `streaming-hub@3.14.1` through an automated update, and documented the `TRUSTED_PROXIES` and `AUTH_CACHE_TTL` settings. (#3814, @lerian-studio-midaz-push-bot; #3623, @bedatty)

[Compare changes](https://github.com/LerianStudio/helm/compare/streaming-hub-v2.4.0...streaming-hub-v2.4.1)

---

## [2.4.0](https://github.com/LerianStudio/helm/releases/tag/streaming-hub-v2.4.0)

⚠️ Breaking changes / action required:
- This release brings new environment variables that may need configuration in your deployment. Review the configuration for this version and set any that apply to your setup before upgrading. The changes do not name the variables. (#3603, @lerian-studio-midaz-push-bot)

🧰 Maintenance:
- Updated streaming-hub to `3.14.0` through an automated Helm chart update. (#3603, @lerian-studio-midaz-push-bot)

[Compare changes](https://github.com/LerianStudio/helm/compare/streaming-hub-v2.3.4...streaming-hub-v2.4.0)

---

## [2.3.4](https://github.com/LerianStudio/helm/releases/tag/streaming-hub-v2.3.4)

🧰 Maintenance:
- Updated the streaming-hub Helm chart components through automated updates, first to `streaming-hub@3.13.1` and then to `streaming-hub@3.14.0`. (#3600, #3601, @lerian-studio-midaz-push-bot)

[Compare changes](https://github.com/LerianStudio/helm/compare/streaming-hub-v2.3.3...streaming-hub-v2.3.4)

---

## [2.3.3](https://github.com/LerianStudio/helm/releases/tag/streaming-hub-v2.3.3)

🧰 Maintenance:
- Automated update of the streaming-hub Helm chart components to `streaming-hub@3.13.0`. (#3598, @lerian-studio-midaz-push-bot)

[Compare changes](https://github.com/LerianStudio/helm/compare/streaming-hub-v2.3.2...streaming-hub-v2.3.3)

---

## [2.3.2](https://github.com/LerianStudio/helm/releases/tag/streaming-hub-v2.3.2)

🧰 Maintenance:
- Updated the Helm chart components to `streaming-hub@3.12.1` through an automated dependency update. (#3593, @lerian-studio-midaz-push-bot)

[Compare changes](https://github.com/LerianStudio/helm/compare/streaming-hub-v2.3.1...streaming-hub-v2.3.2)

---

## [2.3.1](https://github.com/LerianStudio/helm/releases/tag/streaming-hub-v2.3.1)

🛠️ Fixes:
- A lost DNS packet now delays a lookup by at most 1 second, because streaming-hub's pods set this limit through their `dnsConfig`. This avoids long stalls when a DNS packet is dropped. (#3589, @fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/streaming-hub-v2.3.0...streaming-hub-v2.3.1)

---

## [2.3.0](https://github.com/LerianStudio/helm/releases/tag/streaming-hub-v2.3.0)

✨ Features:
- The streaming-hub configmap now accepts GCP federation keys. (#3573, @fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/streaming-hub-v2.2.15...streaming-hub-v2.3.0)

---

## [2.2.15](https://github.com/LerianStudio/helm/releases/tag/streaming-hub-v2.2.15)

🧰 Maintenance:
- Updated the streaming-hub Helm chart components to version `3.11.1` through an automated update. (#3568, @lerian-studio-midaz-push-bot)

[Compare changes](https://github.com/LerianStudio/helm/compare/streaming-hub-v2.2.14...streaming-hub-v2.2.15)

---

## [2.2.14](https://github.com/LerianStudio/helm/releases/tag/streaming-hub-v2.2.14)

🧰 Maintenance:
- Automated update of the streaming-hub Helm chart components to `streaming-hub@3.11.0`. (#3563, @lerian-studio-midaz-push-bot)

[Compare changes](https://github.com/LerianStudio/helm/compare/streaming-hub-v2.2.13...streaming-hub-v2.2.14)

---

## [2.2.13](https://github.com/LerianStudio/helm/releases/tag/streaming-hub-v2.2.13)

🧰 Maintenance:
- Automated update of the Helm chart components to streaming-hub `3.10.3`, with no other user-facing changes described. (#3559, @lerian-studio-midaz-push-bot)

[Compare changes](https://github.com/LerianStudio/helm/compare/streaming-hub-v2.2.12...streaming-hub-v2.2.13)

---

## [2.2.12](https://github.com/LerianStudio/helm/releases/tag/streaming-hub-v2.2.12)

🧰 Maintenance:
- Updated the streaming-hub Helm chart components to `streaming-hub@3.10.2` through an automated update. (#3544, @lerian-studio-midaz-push-bot)

[Compare changes](https://github.com/LerianStudio/helm/compare/streaming-hub-v2.2.11...streaming-hub-v2.2.12)

---

## [2.2.11](https://github.com/LerianStudio/helm/releases/tag/streaming-hub-v2.2.11)

🧰 Maintenance:
- Updated the streaming-hub Helm chart components to `3.10.1` through an automated update. (#3538, @lerian-studio-midaz-push-bot)

[Compare changes](https://github.com/LerianStudio/helm/compare/streaming-hub-v2.2.10...streaming-hub-v2.2.11)

---

## [2.2.10](https://github.com/LerianStudio/helm/releases/tag/streaming-hub-v2.2.10)

🧰 Maintenance:
- Updated the streaming-hub Helm chart components to `3.10.0` through an automated update. (#3534, @lerian-studio-midaz-push-bot)

[Compare changes](https://github.com/LerianStudio/helm/compare/streaming-hub-v2.2.9...streaming-hub-v2.2.10)

---

## [2.2.9](https://github.com/LerianStudio/helm/releases/tag/streaming-hub-v2.2.9)

🧰 Maintenance:
- Automated update of the streaming-hub Helm chart components to `3.9.0`. (#3517, @lerian-studio-midaz-push-bot)

[Compare changes](https://github.com/LerianStudio/helm/compare/streaming-hub-v2.2.8...streaming-hub-v2.2.9)

---

## [2.2.8](https://github.com/LerianStudio/helm/releases/tag/streaming-hub-v2.2.8)

🧰 Maintenance:
- Automated update of the streaming-hub Helm chart components to `streaming-hub@3.8.2`. (#3513, @lerian-studio-midaz-push-bot)

[Compare changes](https://github.com/LerianStudio/helm/compare/streaming-hub-v2.2.7...streaming-hub-v2.2.8)

---

## [2.2.7](https://github.com/LerianStudio/helm/releases/tag/streaming-hub-v2.2.7)

🧰 Maintenance:
- Automated update of the streaming-hub Helm chart components, bringing streaming-hub to `3.8.1`. (#3509, @lerian-studio-midaz-push-bot)

[Compare changes](https://github.com/LerianStudio/helm/compare/streaming-hub-v2.2.6...streaming-hub-v2.2.7)

---

## [2.2.6](https://github.com/LerianStudio/helm/releases/tag/streaming-hub-v2.2.6)

🧰 Maintenance:
- Updated the streaming-hub Helm chart components to `3.8.0` through an automated update. (#3507, @lerian-studio-midaz-push-bot)

[Compare changes](https://github.com/LerianStudio/helm/compare/streaming-hub-v2.2.5...streaming-hub-v2.2.6)

---

## [2.2.5](https://github.com/LerianStudio/helm/releases/tag/streaming-hub-v2.2.5)

🧰 Maintenance:
- Updated the streaming-hub Helm chart components to `streaming-hub@3.7.0` through an automated update. (#3492, @lerian-studio-midaz-push-bot)

[Compare changes](https://github.com/LerianStudio/helm/compare/streaming-hub-v2.2.4...streaming-hub-v2.2.5)

---

## [2.2.4](https://github.com/LerianStudio/helm/releases/tag/streaming-hub-v2.2.4)

🧰 Maintenance:
- Updated the Helm chart components to streaming-hub `3.6.0` through an automated update. (#3478, @lerian-studio-midaz-push-bot)

[Compare changes](https://github.com/LerianStudio/helm/compare/streaming-hub-v2.2.3...streaming-hub-v2.2.4)

---

## [2.2.3](https://github.com/LerianStudio/helm/releases/tag/streaming-hub-v2.2.3)

🧰 Maintenance:
- Automated update of the Helm chart components for streaming-hub, bringing them to `streaming-hub@3.5.1`. (#3436, @lerian-studio-midaz-push-bot)

[Compare changes](https://github.com/LerianStudio/helm/compare/streaming-hub-v2.2.2...streaming-hub-v2.2.3)

---

## [2.2.2](https://github.com/LerianStudio/helm/releases/tag/streaming-hub-v2.2.2)

🧰 Maintenance:
- Updated the Helm chart components for streaming-hub to `streaming-hub@3.5.0` through an automated update. (#3415, @lerian-studio-midaz-push-bot)

[Compare changes](https://github.com/LerianStudio/helm/compare/streaming-hub-v2.2.1...streaming-hub-v2.2.2)

---

## [2.2.1](https://github.com/LerianStudio/helm/releases/tag/streaming-hub-v2.2.1)

Features:
- Show `allowInsecureOtel` in the `global.observability` example. (@guimoreirar)
- Document `ALLOW_INSECURE_OTEL` in `values.yaml`. (@guimoreirar)

Fixes:
- Ensure the modeled `ALLOW_INSECURE_OTEL` takes precedence over the chart Secret. (@guimoreirar)
- Maintain a chart-Secret `ALLOW_INSECURE_OTEL` and document the setting. (@guimoreirar)
- Retrieve `ALLOW_INSECURE_OTEL` from the modeled setting. (@guimoreirar)
- Keep an `ALLOW_INSECURE_OTEL` set in `streamingHub.secrets`. (@guimoreirar)
- Allow the node-local OTEL hop to boot in production. (@guimoreirar)

Improvements:
- Correct the `2.1.0` upgrade guide for app `3.1.0`. (@gandalf-at-lerian)
- State license server egress as an install requirement. (@fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/streaming-hub-v2.2.0...streaming-hub-v2.2.1)

---

## [2.2.0](https://github.com/LerianStudio/helm/releases/tag/streaming-hub-v2.2.0)

Features:
- Ship streaming-hub `3.4.0` with the health preset on port `8099`. (@fredcamaral)

Fixes:
- Warn that a pinned `replicaCount` of `1` ensures one replica is maintained. (@fredcamaral)
- Document the rollback process for migrations Job and trim the health helper. (@fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/streaming-hub-v2.1.0...streaming-hub-v2.2.0)

---

## [2.1.0](https://github.com/LerianStudio/helm/releases/tag/streaming-hub-v2.1.0)

Features:
- Mounted an optional `lib-license-go` `v5` license file. (@fredcamaral)

Fixes:
- Projected only the license key in the license file volume. (@fredcamaral)

Improvements:
- Added the verified `2.0.4` upgrade guide. (@fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/streaming-hub-v2.0.4...streaming-hub-v2.1.0)

---

## [2.0.4](https://github.com/LerianStudio/helm/releases/tag/streaming-hub-v2.0.4)

Fixes:
- Align chart defaults with the `3.1.0` app. (@fredcamaral)

Improvements:
- Add Helm upgrade guide for `v2.0.3`. (@dy-shimizu)
- Fix `v2.0.3` upgrade guide. (@gandalf-at-lerian)
- Apply review fixes to chart documentation and upgrade guides. (@dy-shimizu, @gandalf-at-lerian)
- Include values file in upgrade preview. (@gandalf-at-lerian)
- Align final upgrade command with Step 4 in the documentation. (@gandalf-at-lerian)

[Compare changes](https://github.com/LerianStudio/helm/compare/streaming-hub-v2.0.3...streaming-hub-v2.0.4)

---

## [2.0.3](https://github.com/LerianStudio/helm/releases/tag/streaming-hub-v2.0.3)

Features:

- Add verified upgrade guides for transitioning from `2.0.1` to `2.0.2`. (@fredcamaral)

Fixes:

- Update `streaming-hub` to `3.1.0`. (@fredcamaral)

Improvements:

- Correct chart documentation to align with templates and application code. (@fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/streaming-hub-v2.0.2...streaming-hub-v2.0.3)

---

## [2.0.2](https://github.com/LerianStudio/helm/releases/tag/streaming-hub-v2.0.2)

Fixes:

- Prevent the rendering of `IS_DEVELOPMENT` in the streaming-hub component. (@fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/streaming-hub-v2.0.1...streaming-hub-v2.0.2)

---

## [2.0.1](https://github.com/LerianStudio/helm/releases/tag/streaming-hub-v2.0.1)

Improvements:
- Relicense streaming-hub under Elastic License `2.0`. (@fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/streaming-hub-v2.0.0...streaming-hub-v2.0.1)

---

## [2.0.0](https://github.com/LerianStudio/helm/releases/tag/streaming-hub-v2.0.0)

Features:
- Add streaming-hub chart for the license-gated `3.0.0` line. (@guimoreirar)

Fixes:
- Correct the role count in the double-consume rule documentation. (@guimoreirar)

Improvements:
- Remove orphaned streaming-hub documentation left after the removal of the chart. (@guimoreirar)
- Remove the streaming-hub chart, which has been moved to helm-internal. (@guimoreirar)
- Add a Helm upgrade guide for streaming-hub `v1.1.1`. (@guimoreirar)
- Add a Helm upgrade guide for streaming-hub `v1.1.0`. (@guimoreirar)

[Compare changes](https://github.com/LerianStudio/helm/compare/streaming-hub-v1.1.1...streaming-hub-v2.0.0)

