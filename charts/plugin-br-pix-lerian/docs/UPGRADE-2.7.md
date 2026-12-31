<!-- {% raw %} -->
# Helm Upgrade from v2.6.0 to v2.7.0

## Topics

- **[Features](#features)**
  - [1. Prometheus Alert Expansion](#1-prometheus-alert-expansion)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Features

### 1. Prometheus Alert Expansion

**What changed:**

The `monitoring.prometheusRule` feature now renders three alert groups instead of one. The existing `spi-inbound-credit-parked` group is unchanged. Two new alert groups have been added:

- `spi-cautelar-expiry` — alerts when the SPI pass that releases blocked received Pix at their deadline fails or stops running
- `spi-hop-return-parked` — alerts when a MED return cannot be booked in full

The `monitoring.prometheusRule` comment in `values.yaml` has been updated to reflect the expanded scope.

| Setting | v2.6.0 | v2.7.0 |
|---------|--------|--------|
| `monitoring.prometheusRule` comment | "Renders the spi-inbound-credit-parked group only." | "Renders the SPI alerts for a parked inbound credit, a failing blocked-Pix release and a parked MED return." |

**Why it matters:**

The new alerts detect critical operational failures that can leave customer funds blocked or unbooked:

- **PixCautelarExpiryFailing**: The `spi-cautelar-expiry` ticker, which runs every minute to release blocked received Pix at their 72-hour legal deadline, has failed at least 5 times in 15 minutes or has not run at all in that time. A customer's blocked money may stay blocked past its legal deadline.

- **PixMedReturnParked**: A Pix MED return could not be booked, or not in full. The customer's money may still be blocked or not yet debited. This alert fires immediately when the `spi_hop_return_parked_total` or `dict_hop_return_parked_total` metric increases or appears for the first time.

Both alerts have `severity: critical` and require immediate operator action. The alert annotations include detailed runbook instructions.

**How to handle it:**

#### If monitoring.prometheusRule.enabled is false

No action is required. The PrometheusRule resource is not rendered, and no alerts are configured.

#### If monitoring.prometheusRule.enabled is true

The new alert groups will be added automatically on upgrade. Ensure that your Prometheus Operator is configured to discover PrometheusRule resources in the target namespace, and that your alerting pipeline (Alertmanager, PagerDuty, Slack, etc.) is ready to receive critical alerts from these new groups.

**After (v2.7.0) values.yaml:**

```yaml
# -- Prometheus Operator alerts. Off by default: a cluster without the Operator
# has no PrometheusRule resource. Renders the SPI alerts
# for a parked inbound credit, a failing blocked-Pix release and a parked MED return.
monitoring:
  prometheusRule:
    # -- Render the PrometheusRule
    enabled: false
```

**New alert: PixCautelarExpiryFailing**

This alert fires when the `spi-cautelar-expiry` ticker fails repeatedly or stops running.

**Alert expression:**

```yaml
expr: |-
  sum by (namespace, k8s_namespace_name) (increase(tenant_ticker_runs_total{ticker="spi-cautelar-expiry",result=~"failed|skipped"}[15m])) >= 5
  or
  (
    group by (namespace, k8s_namespace_name) (present_over_time(tenant_ticker_runs_total{ticker="spi-cautelar-expiry"}[1d] offset 15m))
    unless
    sum by (namespace, k8s_namespace_name) (increase(tenant_ticker_runs_total{ticker="spi-cautelar-expiry",result!="busy"}[15m])) > 0
  )
```

**Alert labels:**

```yaml
severity: critical
```

**Alert annotations:**

```yaml
summary: "The release of blocked received Pix at their deadline keeps failing or stopped"
description: "The SPI pass that frees a blocked received Pix at its deadline, run every minute, failed or was skipped at least 5 times in 15 minutes, or did not run at all in that time, in namespace {{ or $labels.k8s_namespace_name $labels.namespace }}. A customer's blocked money may stay blocked past its legal deadline (72 hours)."
action: >-
  In the SPI log, find "ticker: tenant run not ok" for ticker spi-cautelar-expiry: it has the tenant
  (multi-tenant) and the error, and is written when the failures start, not on every run. With no such
  line, the pass is not running: check that the SPI pods are up, and look for errors reading the tenant
  list. If both are fine, check that the SPI metrics still reach Prometheus. Clear the cause; the pass
  retries by itself. If it keeps failing, contact Lerian support. While this alert is on, check the log for
  other tenants too: their failures send no new alert. It clears about a day after the SPI stops exporting
  the metric: a cleared alert does not prove that the pass runs.
```

**Operational impact:**

When this alert fires, blocked Pix funds may not be released at their legal deadline. The operator must:

1. Check the SPI logs for `"ticker: tenant run not ok"` entries with `ticker="spi-cautelar-expiry"`
2. Verify that SPI pods are running and healthy
3. Check for errors reading the tenant list
4. Verify that SPI metrics are reaching Prometheus
5. Clear the root cause (the ticker retries automatically)
6. If failures persist, contact Lerian support
7. While the alert is active, check logs for other tenants (their failures do not trigger new alerts)

> **Warning:** A cleared alert does not prove that the ticker is running. The alert clears about a day after the SPI stops exporting the metric.

**New alert: PixMedReturnParked**

This alert fires immediately when a MED return cannot be booked in full.

**Alert expression:**

```yaml
expr: |-
  (sum by (namespace, k8s_namespace_name) (increase(spi_hop_return_parked_total[10m])) > 0)
  or
  sum by (namespace, k8s_namespace_name) (
    spi_hop_return_parked_total
    unless
    spi_hop_return_parked_total offset 10m
  )
  or
  (sum by (namespace, k8s_namespace_name) (increase(dict_hop_return_parked_total[10m])) > 0)
  or
  sum by (namespace, k8s_namespace_name) (
    dict_hop_return_parked_total
    unless
    dict_hop_return_parked_total offset 10m
  )
```

**Alert labels:**

```yaml
severity: critical
```

**Alert annotations:**

```yaml
summary: "A MED return is waiting for a person"
description: "A Pix MED return could not be booked, or not in full, in namespace {{ or $labels.k8s_namespace_name $labels.namespace }}. The customer's money may still be blocked or not yet debited."
action: >-
  Find every CRITICAL "hop return" log line (SPI and DICT hub) from 30 minutes before this alert started,
  and from further back after a gap in the metrics: the park is logged before the alert, and a second park
  does not alert again. For each end_to_end_id, check the rail's refund record and the blocking account in
  Midaz. The parked part is not booked by itself. Never send a second return for the same request, and never book the
  debit by hand in the ledger. Contact Lerian support with each end_to_end_id and its whole log line, which
  decides the next step.
```

**Operational impact:**

When this alert fires, a MED return has been parked and customer funds may be in an inconsistent state. The operator must:

1. Find all CRITICAL `"hop return"` log lines in SPI and DICT hub logs from 30 minutes before the alert (or further back if there was a metrics gap)
2. For each `end_to_end_id`, check the rail's refund record and the blocking account in Midaz
3. Contact Lerian support with each `end_to_end_id` and its complete log line
4. Wait for Lerian support to decide the next step

> **Warning:** Never send a second return for the same request. Never book the debit manually in the ledger. A second park for the same `end_to_end_id` does not trigger a new alert.

**After (v2.7.0) prometheusrule.yaml:**

The PrometheusRule resource now includes three alert groups:

```yaml
apiVersion: monitoring.coreos.com/v1
kind: PrometheusRule
metadata:
  name: {{ include "plugin-br-pix-lerian.fullname" . }}
  namespace: {{ include "plugin-br-pix-lerian.namespace" . }}
  labels:
    {{- include "plugin-br-pix-lerian.labels" . | nindent 4 }}
spec:
  groups:
    - name: spi-inbound-credit-parked
      interval: 1m
      rules:
        - alert: PixInboundCreditParked
          # ... (unchanged from v2.6.0)
    - name: spi-cautelar-expiry
      interval: 1m
      rules:
        - alert: PixCautelarExpiryFailing
          # ... (new in v2.7.0)
    - name: spi-hop-return-parked
      interval: 1m
      rules:
        - alert: PixMedReturnParked
          # ... (new in v2.7.0)
```

**Metrics required:**

The new alerts depend on the following metrics being exported by the SPI and DICT components:

| Metric | Component | Description |
|--------|-----------|-------------|
| `tenant_ticker_runs_total{ticker="spi-cautelar-expiry"}` | SPI | Counter of ticker runs, labeled by `result` (`success`, `failed`, `skipped`, `busy`) |
| `spi_hop_return_parked_total` | SPI | Counter of parked MED returns in the SPI hub |
| `dict_hop_return_parked_total` | DICT hub | Counter of parked MED returns in the DICT hub |

Ensure that your Prometheus scrape configuration includes the SPI and DICT metrics endpoints.

## Preview changes before upgrading

```bash
helm diff upgrade <release-name> oci://ghcr.io/lerianstudio/plugin-br-pix-lerian-helm --namespace <namespace> --version 2.7.0
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade <release-name> oci://ghcr.io/lerianstudio/plugin-br-pix-lerian-helm --namespace <namespace> --version 2.7.0
```
<!-- {% endraw %} -->
