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

This is a **patch release** that introduces support for trusted proxy configuration and bumps the application version to 1.10.0. The chart now allows operators to configure trusted proxy IP addresses or CIDR ranges, which the application's authentication library uses when forwarding the caller's IP address to the Access Manager.

| Setting | v0.9.7 | v0.9.8 |
|---------|--------|--------|
| Chart Version | 0.9.7 | 0.9.8 |
| App Version | 1.9.1 | 1.10.0 |
| API Image Tag | 1.9.1 | 1.10.0 |
| Worker Image Tag | 1.9.1 | 1.10.0 |
| Migrations Image Tag | 1.9.1 | 1.10.0 |
| Trusted Proxy Support | Not supported | Optional via new ConfigMap key |

## Features

### 1. Trusted Proxy Support

The chart now supports **optional trusted proxy configuration** through a new ConfigMap key. This feature allows operators to specify which proxy IP addresses or CIDR ranges the application should trust when extracting the original client IP from proxy headers (e.g., `X-Forwarded-For`, `X-Real-IP`).

**Key characteristics:**

- **Optional by design**: When not configured, the application uses its default trusted proxy behavior
- **Read by lib-auth**: The authentication library reads this configuration and uses it when forwarding the caller's IP address to the Access Manager for authorization decisions
- **Worker component**: The worker does not perform authorization and does not read this configuration

**New configuration field:**

| Field | Type | Required | Description |
|-------|------|----------|-------------|
| `api.configmap.TRUSTED_PROXIES` | String | No | Comma-separated list of trusted proxy IP addresses or CIDR ranges (e.g., `10.0.0.0/8,172.16.0.0/12`) |

**Template changes:**

The chart adds trusted proxy configuration to the API ConfigMap template in `templates/api/configmap.yaml`:

**Before (v0.9.7):**

```yaml
{{- $http := dict
      "MAX_PAGINATION_LIMIT" (include "plugin-br-pix-jd.cfg" (dict "configmap" $cfg "key" "MAX_PAGINATION_LIMIT" "default" "100"))
      "MAX_PAGINATION_MONTH_DATE_RANGE" (include "plugin-br-pix-jd.cfg" (dict "configmap" $cfg "key" "MAX_PAGINATION_MONTH_DATE_RANGE" "default" "3"))
      "SWAGGER_ENABLED" (include "plugin-br-pix-jd.cfg" (dict "configmap" $cfg "key" "SWAGGER_ENABLED" "default" "false")) -}}
{{- if eq (index $http "SWAGGER_ENABLED" | toString) "true" -}}
```

**After (v0.9.8):**

```yaml
{{- $http := dict
      "MAX_PAGINATION_LIMIT" (include "plugin-br-pix-jd.cfg" (dict "configmap" $cfg "key" "MAX_PAGINATION_LIMIT" "default" "100"))
      "MAX_PAGINATION_MONTH_DATE_RANGE" (include "plugin-br-pix-jd.cfg" (dict "configmap" $cfg "key" "MAX_PAGINATION_MONTH_DATE_RANGE" "default" "3"))
      "SWAGGER_ENABLED" (include "plugin-br-pix-jd.cfg" (dict "configmap" $cfg "key" "SWAGGER_ENABLED" "default" "false")) -}}
{{- /* Read by lib-auth, which sends the caller IP to the Access Manager; the worker authorizes no request. */ -}}
{{- with index $cfg "TRUSTED_PROXIES" }}{{- $_ := set $http "TRUSTED_PROXIES" . -}}{{- end -}}
{{- if eq (index $http "SWAGGER_ENABLED" | toString) "true" -}}
```

The template conditionally includes `TRUSTED_PROXIES` in the ConfigMap only when explicitly set in values. When omitted, the application uses its default trusted proxy behavior.

### 2. Application Version Bump

The application version has been bumped from **1.9.1** to **1.10.0** across all components:

| Component | v0.9.7 | v0.9.8 |
|-----------|---------|---------|
| API (`appVersion`) | 1.9.1 | 1.10.0 |
| API (`api.image.tag`) | 1.9.1 | 1.10.0 |
| Worker (`worker.image.tag`) | 1.9.1 | 1.10.0 |
| Migrations (`migrations.image.tag`) | 1.9.1 | 1.10.0 |

This version bump includes the trusted proxy feature implementation in the application itself. Operators who pin image tags explicitly in their values files should update them to match.

## Configuration Reference

### Trusted Proxy Configuration

The trusted proxy feature is configured through one new ConfigMap value:

```yaml
api:
  configmap:
    # Optional: comma-separated list of trusted proxy IP addresses or CIDR ranges
    # When set, the application trusts these proxies to provide the original client IP
    # via X-Forwarded-For, X-Real-IP, or similar headers
    # Example: "10.0.0.0/8,172.16.0.0/12,192.168.1.1"
    TRUSTED_PROXIES: ""
```

**When to configure:**

- **Behind a load balancer or ingress controller**: Set `TRUSTED_PROXIES` to the IP address or CIDR range of your load balancer or ingress controller to ensure the application correctly identifies the original client IP for authorization decisions
- **Direct pod access**: Leave unset if clients connect directly to the API pods without passing through a proxy

**Example configurations:**

For a cluster with an internal load balancer in the `10.0.0.0/8` range:

```yaml
api:
  configmap:
    TRUSTED_PROXIES: "10.0.0.0/8"
```

For multiple proxy layers (e.g., external load balancer + internal ingress):

```yaml
api:
  configmap:
    TRUSTED_PROXIES: "10.0.0.0/8,172.16.0.0/12"
```

For a specific proxy IP address:

```yaml
api:
  configmap:
    TRUSTED_PROXIES: "192.168.1.100"
```

> **Important:** Only configure IP addresses or CIDR ranges that you control. Trusting untrusted proxies allows clients to spoof their IP address by setting proxy headers, which may bypass IP-based authorization rules in the Access Manager.

## Migration Impact

**No action required** for most deployments. This release introduces:

1. **Optional trusted proxy configuration** — The new `TRUSTED_PROXIES` ConfigMap key is optional. When not set, the application uses its default trusted proxy behavior.

2. **Application version bump** — All component images are updated to 1.10.0. If you pin image tags explicitly in your values file, update them to `1.10.0`.

3. **Authorization behavior** — If you use IP-based authorization rules in the Access Manager and your API pods sit behind a load balancer or ingress controller, consider configuring `TRUSTED_PROXIES` to ensure the Access Manager receives the correct client IP address.

**Action required if:**

- **You pin image tags explicitly**: Update `api.image.tag`, `worker.image.tag`, and `migrations.image.tag` to `1.10.0` in your values file
- **You use IP-based authorization**: Review your network topology and configure `TRUSTED_PROXIES` if the API pods receive requests through a proxy layer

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
