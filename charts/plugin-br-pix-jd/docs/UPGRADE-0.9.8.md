<!-- {% raw %} -->
# Helm Upgrade from v0.9.7 to v0.9.8

## Topics

- **[Overview](#overview)**
- **[Features](#features)**
  - [1. Trusted Proxy Support](#1-trusted-proxy-support)
  - [2. Application Version Bump](#2-application-version-bump)
- **[Configuration Reference](#configuration-reference)**
  - [Trusted Proxy Configuration](#trusted-proxy-configuration)
- **[Migration Impact](#migration-impact)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This is a **patch release**. The chart now passes `api.configmap.TRUSTED_PROXIES` to the API, and the default image tags move to 1.10.0. Charts up to 0.9.7 ignored that key.

| Setting | v0.9.7 | v0.9.8 |
|---------|--------|--------|
| Chart Version | 0.9.7 | 0.9.8 |
| App Version | 1.9.1 | 1.10.0 |
| API Image Tag | 1.9.1 | 1.10.0 |
| Worker Image Tag | 1.9.1 | 1.10.0 |
| Migrations Image Tag | 1.9.1 | 1.10.0 |
| `api.configmap.TRUSTED_PROXIES` | Ignored | Optional, passed to the API |

## Features

### 1. Trusted Proxy Support

The API sends the caller's address to the Access Manager, which checks it against the IP allowlist of the organization or partner. `api.configmap.TRUSTED_PROXIES` names the addresses the API believes when they say who the caller is. The worker does not read it.

You need it only if your organization or a partner keeps an IP allowlist in the Access Manager. The [chart README](../README.md#optional-values) describes the value and the matching settings of the Access Manager and Product Console.

### 2. Application Version Bump

The application version has been bumped from **1.9.1** to **1.10.0** across all components:

| Component | v0.9.7 | v0.9.8 |
|-----------|---------|---------|
| API (`appVersion`) | 1.9.1 | 1.10.0 |
| API (`api.image.tag`) | 1.9.1 | 1.10.0 |
| Worker (`worker.image.tag`) | 1.9.1 | 1.10.0 |
| Migrations (`migrations.image.tag`) | 1.9.1 | 1.10.0 |

If you pin image tags in your values file, update the three together.

## Configuration Reference

### Trusted Proxy Configuration

```yaml
api:
  configmap:
    # CIDRs only: the proxies and load balancers in front of the API, and the network
    # Product Console calls the API from. Replace with your own ranges.
    TRUSTED_PROXIES: "10.20.0.0/28,10.20.1.0/28"
```

> **Important:** List no wider range than you need, and not the whole pod network. Any address inside a listed range can choose the caller address that is checked.

- A bare address, such as `192.168.1.100`, is dropped with an error log. Write `192.168.1.100/32`.
- A range wider than `/8` (IPv4) or `/48` (IPv6) is dropped too. If nothing is left, the value counts as empty.

## Migration Impact

**No action required** if your values file does not set `api.configmap.TRUSTED_PROXIES` and does not pin image tags.

**Action required if:**

- **Your values file already sets `api.configmap.TRUSTED_PROXIES`**: the value starts to apply on this upgrade. Check first that it covers the proxies and load balancers in front of the API and the network Product Console calls it from, and no wider range. With an IP allowlist active, a call from Product Console answers `403` when the value does not cover its network.
- **You pin image tags**: update `api.image.tag`, `worker.image.tag` and `migrations.image.tag` to `1.10.0`.

## Preview changes before upgrading

```bash
helm diff upgrade plugin-br-pix-jd oci://ghcr.io/lerianstudio/plugin-br-pix-jd-helm -n midaz-plugins --version 0.9.8
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade plugin-br-pix-jd oci://ghcr.io/lerianstudio/plugin-br-pix-jd-helm -n midaz-plugins --version 0.9.8
```
<!-- {% endraw %} -->
