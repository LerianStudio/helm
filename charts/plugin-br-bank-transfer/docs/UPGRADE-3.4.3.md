# Helm Upgrade from v3.4.2 to v3.4.3

Version 3.4.3 is a patch release that updates the application to version 3.11.1 (from 3.10.0). The default image tag is updated accordingly. No configuration changes are required, and no migration steps are needed before or after the upgrade.

## What changes

- **Application version:** `appVersion` bumps from `3.10.0` to `3.11.1`
- **Default image tag:** `bankTransfer.image.tag` updates from `"3.10.0"` to `"3.11.1"`
- **Pod restart:** The `bank-transfer` deployment pods will restart once during the upgrade to pull the new image

| Setting | v3.4.2 | v3.4.3 |
|---------|--------|--------|
| `appVersion` | `3.10.0` | `3.11.1` |
| `bankTransfer.image.tag` | `"3.10.0"` | `"3.11.1"` |

> **Note:** If you have explicitly set `bankTransfer.image.tag` in your values file to pin to version `3.10.0`, your override will continue to apply. Remove the override or update it to `"3.11.1"` to use the new default.

## Preview changes before upgrading

```bash
helm diff upgrade plugin-br-bank-transfer oci://registry-1.docker.io/lerianstudio/plugin-br-bank-transfer-helm -n midaz-plugins --version 3.4.3
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade plugin-br-bank-transfer oci://registry-1.docker.io/lerianstudio/plugin-br-bank-transfer-helm -n midaz-plugins --version 3.4.3
```
