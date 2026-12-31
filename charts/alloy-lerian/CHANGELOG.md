# Alloy-lerian Changelog

## [2.1.0](https://github.com/LerianStudio/helm/releases/tag/alloy-lerian-v2.1.0)

🔄 Behavior changes:
- alloy-lerian now batches logs and metrics for 5 seconds, so they may reach their destination a few seconds later than before. (#3771, @fredcamaral)

🧰 Maintenance:
- Documentation now includes an upgrade guide for `2.0.10`. (#3081, @fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/alloy-lerian-v2.0.10...alloy-lerian-v2.1.0)

---

## [2.0.10](https://github.com/LerianStudio/helm/releases/tag/alloy-lerian-v2.0.10)

Features:

- Added an upgrade guide for `2.0.9`. (@fredcamaral)

Improvements:

- Explained why span metrics are off by default. (@fredcamaral)
- Clarified that the fleet guard checks only enabled roles. (@fredcamaral)
- Named both roles that the fleet guard checks in the `2.0.9` guide. (@fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/alloy-lerian-v2.0.9...alloy-lerian-v2.0.10)

---

## [2.0.9](https://github.com/LerianStudio/helm/releases/tag/alloy-lerian-v2.0.9)

Features:
- Add the `2.0.8` upgrade guide. (@fredcamaral)
- Word the `2.0.8` permission change by its rules. (@fredcamaral)

Fixes:
- Correct the fleet environment guard message and neutralize a description. (@fredcamaral)

Improvements:
- Drop an environment name and a cross-repo reference from the span metrics note. (@fredcamaral)
- Drop environment detail from the span metrics comment. (@fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/alloy-lerian-v2.0.8...alloy-lerian-v2.0.9)

---

## [2.0.8](https://github.com/LerianStudio/helm/releases/tag/alloy-lerian-v2.0.8)

Features:
- Add verified upgrade guides for versions `2.0.4` to `2.0.6`. (@fredcamaral)
- Add the verified `2.0.7` upgrade guide. (@fredcamaral)

Fixes:
- Remove Secret, ConfigMap, and pod log read permissions from agent RBAC. (@fredcamaral)
- Remove Secret and ConfigMap read permissions from agent RBAC. (@fredcamaral)

Improvements:
- Trim comments and a guard example to operator facts. (@fredcamaral)
- Remove internal rationale from comments and a guard message. (@fredcamaral)
- Keep only operator-facing destination auth text in documentation. (@fredcamaral)
- Neutralize internal names in comments. (@fredcamaral)
- Remove internal environment names from the `1.0` upgrade guide. (@fredcamaral)
- Remove contradictory fleet note from NOTES. (@fredcamaral)
- Verify chart documentation and upgrade guides. (@fredcamaral)
- State that node changes reach agents after the fleet publish. (@fredcamaral)
- Remove installation names from the `2.0.2` guide. (@fredcamaral)
- Correct chart documentation against templates and app code. (@fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/alloy-lerian-v2.0.7...alloy-lerian-v2.0.8)

---

## [2.0.7](https://github.com/LerianStudio/helm/releases/tag/alloy-lerian-v2.0.7)

Fixes:

- Dropped installation names and internal examples from the chart. (@fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/alloy-lerian-v2.0.6...alloy-lerian-v2.0.7)

