<!-- {% raw %} -->
# Helm Upgrade from v1.3.0 to v1.4.0

## Topics

- **[Features](#features)**
  - [1. Prometheus Operator Integration](#1-prometheus-operator-integration)
- **[Configuration Reference](#configuration-reference)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

---

## Features

### 1. Prometheus Operator Integration

This minor release adds optional Prometheus Operator integration for alerting on refused TED postings. The chart can now render a `PrometheusRule` resource that defines the `ted-refused-postings` alert group.

| Feature | Default | Description |
|---------|---------|-------------|
| `monitoring.prometheusRule.enabled` | `false` | Render the PrometheusRule resource |
| `monitoring.prometheusRule.labels` | `{}` | Extra labels on the PrometheusRule (the Operator selects rules by label) |

**Configuration:**

```yaml
monitoring:
  prometheusRule:
    enabled: true
    labels:
      prometheus: kube-prometheus
      role: alert-rules
```

**Impact:** When `monitoring.prometheusRule.enabled` is `true`, the chart renders a `PrometheusRule` resource in the same namespace as the plugin. The rule defines a single alert, `TedRefusedPostingParked`, that fires immediately when the `ted_refused_postings_parked` metric is greater than zero for any tenant, kind, class, or code combination.

The alert includes detailed annotations with remediation steps for each refusal class:
- `routing-missing`: Bind the route in the routing document; the worker resends automatically
- `antifraud-unavailable`: The Tracer did not answer; the worker resends automatically
- `antifraud-refused`: The Tracer denied the posting; manual action required (RETURN or RETRY_LEDGER_EFFECT)
- `account-refused`: Fix the account in Midaz, then CREDIT, RETRY_LEDGER_EFFECT, or RETURN
- `never-sent`: Manual action required for refunds (CREDIT or RETURN)
- `unanswered`: Fee refund not answered by Midaz for five minutes; check Midaz if it persists
- `fee-skip-refused`: Allow the fee skip on the ledger; the worker repeats the refund

The runbook annotation points to the reconciliation API endpoints:
- Credits: `GET /v1/reconciliation/queue?kind=MANUAL_REVIEW`
- Refunds: `GET /v1/reconciliation/reviews`

> **Note:** The `PrometheusRule` resource is only available in clusters with the Prometheus Operator installed. If your cluster does not have the Operator, leave `monitoring.prometheusRule.enabled` set to `false` (the default). Enabling it in a cluster without the Operator will cause the Helm upgrade to fail with a resource validation error.

> **Important:** The `monitoring.prometheusRule.labels` field is critical for the Prometheus Operator to discover the rule. The Operator selects `PrometheusRule` resources by label selector. Consult your cluster's Prometheus configuration to determine which labels are required. Common label patterns include `prometheus: <name>` or `role: alert-rules`.

**New template:**

The chart adds `templates/prometheusrule.yaml`, which renders only when both `plugin-br-ted-lerian.enabled` and `monitoring.prometheusRule.enabled` are `true`.

**Before (v1.3.0):**

No `PrometheusRule` resource was rendered.

**After (v1.4.0):**

```yaml
apiVersion: monitoring.coreos.com/v1
kind: PrometheusRule
metadata:
  name: plugin-br-ted-lerian-alerts
  namespace: plugin-br-ted-lerian
  labels:
    app.kubernetes.io/name: plugin-br-ted-lerian
    app.kubernetes.io/instance: plugin-br-ted-lerian
    # Additional labels from monitoring.prometheusRule.labels
spec:
  groups:
    - name: ted-refused-postings
      interval: 1m
      rules:
        - alert: TedRefusedPostingParked
          expr: max by (tenant, kind, class, code) (ted_refused_postings_parked) > 0
          for: 0m
          labels:
            severity: critical
          annotations:
            summary: "Refused {{ $labels.kind }} ({{ $labels.class }}) waiting for institution {{ $labels.tenant }}"
            description: "..."
            runbook: "..."
```

---

## Configuration Reference

This release introduces the `monitoring` configuration block in `values.yaml` and adds the corresponding schema entries in `values.schema.json`.

| Setting | v1.3.0 | v1.4.0 |
|---------|--------|--------|
| `monitoring.prometheusRule.enabled` | *(not present)* | `false` |
| `monitoring.prometheusRule.labels` | *(not present)* | `{}` |

**New configuration block:**

```yaml
monitoring:
  prometheusRule:
    enabled: false
    labels: {}
```

**Schema changes:**

The schema now declares the `monitoring` key at the root level. The schema accepts:
- `monitoring.prometheusRule.enabled` (boolean)
- `monitoring.prometheusRule.labels` (object with string values)

No action is required unless you have overridden values that conflict with the new schema structure. The chart sets both `monitoring.prometheusRule.enabled` and `monitoring.prometheusRule.labels` with defaults, so no release values are required.

> **Note:** If your release values include a `monitoring` key that is not an object (e.g., a string or boolean), the upgrade will fail schema validation. Remove or restructure the conflicting key before upgrading.

---

## Preview changes before upgrading

```bash
helm diff upgrade plugin-br-ted-lerian oci://ghcr.io/lerianstudio/plugin-br-ted-lerian-helm --namespace plugin-br-ted-lerian --version 1.4.0
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade plugin-br-ted-lerian oci://ghcr.io/lerianstudio/plugin-br-ted-lerian-helm --namespace plugin-br-ted-lerian --version 1.4.0
```
<!-- {% endraw %} -->
