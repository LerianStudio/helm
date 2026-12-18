# Charter Changelog

## [1.0.1](https://github.com/LerianStudio/helm/releases/tag/charter-v1.0.1)

⚠️ Breaking changes / action required:
- Charter now requires the tracer URL to be configured and will not start without it. Set the tracer URL in your charter configuration before upgrading to this release. (#3626, @fredcamaral)

🛠️ Fixes:
- When the host mask is empty, charter now derives the hosts of its bundled datastores instead of leaving them unset. (#3630, @fredcamaral)

[Compare changes](https://github.com/LerianStudio/helm/compare/charter-v1.0.0...charter-v1.0.1)

---

## [1.0.0](https://github.com/LerianStudio/helm/releases/tag/charter-v1.0.0)

✨ Features:
- Charter is now available as a chart, so you can install and run it with the new `charter` chart. (#3605, @fredcamaral)

[View all changes](https://github.com/LerianStudio/helm/commits/charter-v1.0.0)

