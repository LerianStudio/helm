<!-- {% raw %} -->
# Helm Upgrade from v2.3.0 to v2.3.1

## Topics

- **[What changes](#what-changes)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

---

## What changes

Chart 2.3.1 changes one thing: the default image is now `1.3.0`.

| Setting | v2.3.0 | v2.3.1 |
|---------|---------|---------|
| `appVersion` | `1.2.1` | `1.3.0` |
| `jd-courier.image.tag` | `1.2.1` | `1.3.0` |

**Read [the guide to 2.3.0](UPGRADE-2.3.md) before you upgrade.** Image 1.3.0 needs preparation, and the move affects a path that carries money.

- If your values do not set `jd-courier.image.tag`, this upgrade moves you to image 1.3.0.
- If your values pin `1.2.1`, you keep 1.2.1.
- If you already run 1.3.0, the image does not change.
- If you come from chart 2.2.3, follow the same guide and use `--version 2.3.1` in its upgrade commands. In its [return to 1.2.1](UPGRADE-2.3.md#6-return-to-121), use `--version 2.3.1` too.

These commands work once chart 2.3.1 is published.

---

## Preview changes before upgrading

```bash
helm diff upgrade <release> oci://ghcr.io/lerianstudio/br-jd-courier-helm --version 2.3.1 -n <namespace> -f values.yaml
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

---

## Command to upgrade

```bash
helm upgrade <release> oci://ghcr.io/lerianstudio/br-jd-courier-helm --version 2.3.1 -n <namespace> -f values.yaml --timeout 15m
```
<!-- {% endraw %} -->
