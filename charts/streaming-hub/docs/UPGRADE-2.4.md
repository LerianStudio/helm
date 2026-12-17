# Helm Upgrade from v2.3.4 to v2.4.0

## Topics

- **[Features](#features)**
  - [1. TRUSTED_PROXIES and AUTH_CACHE_TTL accepted in streamingHub.configmap](#1-trusted_proxies-and-auth_cache_ttl-accepted-in-streaminghubconfigmap)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

---

## Features

The application version stays at `3.14.0`. With the same values the rendered manifests are identical to 2.3.4 apart from the `helm.sh/chart` labels, so the upgrade does not restart any pod.

### 1. TRUSTED_PROXIES and AUTH_CACHE_TTL accepted in streamingHub.configmap

| Setting | v2.3.4 | v2.4.0 |
|---------|--------|--------|
| `streamingHub.configmap.TRUSTED_PROXIES` | Rejected by the schema | Accepted; rendered only when set |
| `streamingHub.configmap.AUTH_CACHE_TTL` | Rejected by the schema | Accepted; rendered only when set |

Chart 2.3.4 rejected both keys under `streamingHub.configmap`; the documented route was `streamingHub.extraEnvVars`. A key you already set there keeps working, and no migration is needed. You can move it to `streamingHub.configmap`; if you do, remove the old `extraEnvVars` entry, because container env wins over the ConfigMap and the old value stays in effect while the entry remains. Neither key has a chart default: the ConfigMap carries a key only when you set it.

- `TRUSTED_PROXIES`: comma-separated CIDRs of the proxies in front of the hub, ingress included. Set it so the caller IP reaches the Access Manager: tenants and partners with an IP allowlist need it.
- `AUTH_CACHE_TTL`: TTL of the authorization cache, as a Go duration (`10s`). Empty or `0` disables the cache.

With image `3.14.0` (the chart default), the hub refuses to start on a `TRUSTED_PROXIES` entry that is neither an IP address nor a CIDR, or on an `AUTH_CACHE_TTL` without a unit (`30` instead of `30s`). A bare address (for example `10.1.2.3`) or a range wider than `/8` (IPv4) or `/48` (IPv6) does not stop the hub: it is dropped with an error log, and if every entry is dropped the hub behaves as if the key were unset. Every address inside a listed range is trusted to set `X-Forwarded-For`, so list only your ingress and proxy ranges: listing the whole pod or node network lets any workload there choose the caller IP that tenant IP allowlists are checked against.

**Configuration:**

```yaml
streamingHub:
  configmap:
    TRUSTED_PROXIES: "10.20.30.0/24"  # example: only the ingress / load balancer range
    # AUTH_CACHE_TTL: "10s"           # unset or "0" disables the cache
```

**Migration required:** None. With neither key set, nothing changes. Setting either key changes the ConfigMap, so every Deployment rolls. See [Access Manager client settings](../README.md#access-manager-client-settings-trusted_proxies-auth_cache_ttl) in the chart README.

---

## Preview changes before upgrading

```bash
helm diff upgrade streaming-hub oci://ghcr.io/lerianstudio/streaming-hub-helm -n streaming-hub --version 2.4.0
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

---

## Command to upgrade

```bash
helm upgrade streaming-hub oci://ghcr.io/lerianstudio/streaming-hub-helm -n streaming-hub --version 2.4.0
```
