# Helm Upgrade from v2.3.0 to v2.3.1

## Topics

- **[Fixes](#fixes)**
  - [1. DNS resolution optimization](#1-dns-resolution-optimization)
- **[Migration Steps](#migration-steps)**
  - [Step 1: Review DNS configuration](#step-1-review-dns-configuration)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

---

## Fixes

### 1. DNS resolution optimization

The chart now configures DNS resolution tuning for all Deployments and the migrations Job to reduce latency when resolving external hostnames (webhook destinations, Kafka brokers, database endpoints).

| Setting | v2.3.0 | v2.3.1 |
|---------|--------|--------|
| `streamingHub.dnsConfig` | Not present | Configured with `ndots: 2` and `timeout: 1` |

**Before (v2.3.0):**

```yaml
# No dnsConfig block in pod spec
spec:
  serviceAccountName: streaming-hub
  automountServiceAccountToken: false
  terminationGracePeriodSeconds: 90
  securityContext:
    # ...
```

**After (v2.3.1):**

```yaml
# dnsConfig block added to pod spec
spec:
  serviceAccountName: streaming-hub
  automountServiceAccountToken: false
  terminationGracePeriodSeconds: 90
  dnsConfig:
    options:
      - name: ndots
        value: "2"
      - name: timeout
        value: "1"
  securityContext:
    # ...
```

**Impact:** 

DNS queries for fully-qualified domain names (FQDNs) with 2 or more dots (e.g., `webhook.example.com`, `kafka.cluster.local`) are now sent as absolute queries first, avoiding unnecessary search domain suffixes. The timeout for each DNS query attempt is reduced from the resolver's default (typically 5 seconds) to 1 second, so a lost DNS packet costs 1 second instead of 5.

This optimization reduces tail latency for webhook dispatch and Kafka connections when DNS resolution is slow or packets are dropped.

**Configuration:**

The new default configuration is:

```yaml
streamingHub:
  dnsConfig:
    options:
      - name: ndots
        value: "2"
      - name: timeout
        value: "1"
```

| Flag | Default | Description |
|------|---------|-------------|
| `streamingHub.dnsConfig.options[0].name` | `ndots` | Threshold for absolute vs. search-domain queries |
| `streamingHub.dnsConfig.options[0].value` | `"2"` | Names with 2+ dots are queried absolute first |
| `streamingHub.dnsConfig.options[1].name` | `timeout` | DNS query timeout in seconds |
| `streamingHub.dnsConfig.options[1].value` | `"1"` | Each DNS query attempt times out after 1 second |

**Customization:**

If your environment requires different DNS tuning (e.g., a higher timeout for slow resolvers, or a different `ndots` threshold), override the entire `dnsConfig` block:

```yaml
streamingHub:
  dnsConfig:
    options:
      - name: ndots
        value: "3"
      - name: timeout
        value: "2"
```

**Disabling DNS tuning:**

If you need to remove the DNS configuration entirely (to use cluster defaults), set `dnsConfig` to `null`:

```yaml
streamingHub:
  dnsConfig: null
```

> **Note:** The `dnsConfig` block is applied to all Deployments (all, api, consumer, dispatcher, scheduler) and the migrations Job. It does not affect Services or other resources.

> **Important:** The `ndots` value of `2` is optimized for external FQDNs (webhook destinations, public Kafka brokers). If your streaming-hub primarily connects to single-label Kubernetes Services (e.g., `postgres`, `redis`), consider keeping the default `ndots: 5` by setting `dnsConfig: null` or adjusting the value to `5`.

---

## Migration Steps

### Step 1: Review DNS configuration

The new DNS tuning is applied automatically with safe defaults. No action is required unless you have specific DNS requirements.

**Check if you need to customize DNS settings:**

1. **If your DNS resolver is slow or unreliable**, the new 1-second timeout may cause resolution failures. Increase the timeout:

```yaml
streamingHub:
  dnsConfig:
    options:
      - name: ndots
        value: "2"
      - name: timeout
        value: "3"  # Increase to 3 seconds
```

2. **If your streaming-hub connects primarily to single-label Kubernetes Services** (e.g., `postgres`, `redis` instead of `postgres.namespace.svc.cluster.local`), the `ndots: 2` setting may cause extra DNS queries. Disable DNS tuning:

```yaml
streamingHub:
  dnsConfig: null
```

3. **If you have custom DNS requirements** (e.g., additional resolver options, nameservers, or search domains), override the entire `dnsConfig` block:

```yaml
streamingHub:
  dnsConfig:
    nameservers:
      - 10.96.0.10
    searches:
      - streaming-hub.svc.cluster.local
      - svc.cluster.local
      - cluster.local
    options:
      - name: ndots
        value: "2"
      - name: timeout
        value: "1"
      - name: attempts
        value: "3"
```

**If none of the above apply, no action is required.** The default configuration is optimized for typical streaming-hub deployments with external webhook destinations and Kafka brokers.

---

## Preview changes before upgrading

```bash
helm diff upgrade streaming-hub oci://ghcr.io/lerianstudio/streaming-hub-helm -n streaming-hub --version 2.3.1
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

---

## Command to upgrade

```bash
helm upgrade streaming-hub oci://ghcr.io/lerianstudio/streaming-hub-helm -n streaming-hub --version 2.3.1
```
