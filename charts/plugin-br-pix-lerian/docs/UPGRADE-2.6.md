<!-- {% raw %} -->
# Helm Upgrade from v2.5.1 to v2.6.0

## Topics

- **[Features](#features)**
  - [1. Prometheus Operator Alerting for Parked Pix Credits](#1-prometheus-operator-alerting-for-parked-pix-credits)
- **[Configuration Reference](#configuration-reference)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Features

### 1. Prometheus Operator Alerting for Parked Pix Credits

**What changed:**

Version 2.6.0 introduces native Prometheus Operator integration for alerting on parked inbound Pix credits. A new `monitoring.prometheusRule` configuration block controls whether the chart renders a `PrometheusRule` custom resource that defines the `PixInboundCreditParked` alert.

| Setting | v2.5.1 | v2.6.0 |
|---------|--------|--------|
| `monitoring.prometheusRule` block | Does not exist | Added with `enabled` and `labels` fields |
| `PrometheusRule` template | Does not exist | New template at `templates/prometheusrule.yaml` |

**Why it matters:**

When an incoming Pix transfer or refund settles at BACEN but its ledger credit or associated block cannot be confirmed, the SPI component parks the credit and increments the `pix_transfers_credit_parked_total` metric. Without alerting, operators may not discover parked credits until manual inspection or customer complaints.

The new `PrometheusRule` resource defines an alert that fires immediately when:

- The `pix_transfers_credit_parked_total` metric increases over a 10-minute window, **or**
- A new time series appears (the first park of a new label combination, which `increase()` cannot detect)

The alert includes:

- **Severity:** `critical`
- **Labels:** `namespace`, `k8s_namespace_name`, `ispb`, `kind` (transfer or refund), `reason`, `class`, `code`, `flow`
- **Annotations:** Summary, detailed description, runbook URL (`https://docs.lerian.studio/en/interfaces/pix-lerian/pix-lerian-spi#credit-a-received-pix-that-is-parked`), and action steps
- **For duration:** `0m` (fires immediately)

**Operational impact:**

- **Clusters without Prometheus Operator:** The `PrometheusRule` resource will not be recognized. The chart disables the feature by default (`monitoring.prometheusRule.enabled: false`), so no resources are created and the upgrade is safe.
- **Clusters with Prometheus Operator:** Operators can enable the feature to receive alerts when credits park. The Operator selects `PrometheusRule` resources by label and namespace, so you must configure `monitoring.prometheusRule.labels` to match your Prometheus instance's `ruleSelector`.

**How to handle it:**

#### Option 1: Keep alerting disabled (default)

If your cluster does not have Prometheus Operator installed, or if you do not want to enable alerting for parked credits, no action is required. The feature is disabled by default:

```yaml
monitoring:
  prometheusRule:
    enabled: false
```

The upgrade will not create a `PrometheusRule` resource.

```bash
helm upgrade plugin-br-pix-lerian oci://ghcr.io/lerianstudio/plugin-br-pix-lerian-helm --version 2.6.0 -n plugin-br-pix-lerian
```

#### Option 2: Enable alerting for parked credits

If your cluster has Prometheus Operator installed and you want to receive alerts when inbound Pix credits park, enable the feature and configure the labels that your Prometheus instance uses to select rules.

**Step 1:** Identify the `ruleSelector` for your Prometheus instance. Check your `Prometheus` custom resource:

```bash
kubectl get prometheus -n <prometheus-namespace> <prometheus-name> -o yaml
```

Look for the `spec.ruleSelector` field. For example:

```yaml
spec:
  ruleSelector:
    matchLabels:
      prometheus: kube-prometheus
      role: alert-rules
```

**Step 2:** Set `monitoring.prometheusRule.enabled: true` and configure `monitoring.prometheusRule.labels` to match the selector:

```yaml
spi:
  enabled: true

monitoring:
  prometheusRule:
    enabled: true
    labels:
      prometheus: kube-prometheus
      role: alert-rules
```

> **Important:** The `PrometheusRule` is only rendered when **both** `spi.enabled` and `monitoring.prometheusRule.enabled` are `true`. If the SPI component is disabled, the chart will not create the rule even if `monitoring.prometheusRule.enabled` is `true`.

**Step 3:** Upgrade the chart:

```bash
helm upgrade plugin-br-pix-lerian oci://ghcr.io/lerianstudio/plugin-br-pix-lerian-helm --version 2.6.0 -n plugin-br-pix-lerian -f values.yaml
```

**Step 4:** Verify that the Prometheus Operator loaded the rule:

```bash
kubectl get prometheusrule -n plugin-br-pix-lerian
```

You should see a resource named `<release-name>-alerts` (where `<release-name>` is the Helm release name, typically `plugin-br-pix-lerian`).

**Step 5:** Check the Prometheus UI to confirm the rule is active:

1. Port-forward to your Prometheus instance:

```bash
kubectl port-forward -n <prometheus-namespace> svc/<prometheus-service> 9090:9090
```

2. Open `http://localhost:9090/rules` in your browser
3. Search for the `spi-inbound-credit-parked` group
4. Verify that the `PixInboundCreditParked` alert appears with state `inactive` (no credits are parked) or `firing` (credits are currently parked)

**Alert behavior:**

- **First park of a new series:** The alert fires immediately when a new combination of labels (namespace, ISPB, kind, reason, class, code, flow) appears in the `pix_transfers_credit_parked_total` metric
- **Subsequent parks:** The alert fires when the metric increases over a 10-minute window
- **No repeat alerts:** A second park with the same label combination does not trigger a new alert if the first alert is still firing

**Action steps:**

When the alert fires, follow the runbook at the URL in the `runbook_url` annotation. The alert's `action` annotation provides a summary:

> Start now: for some causes the credit route posts only until 45 minutes after the park. In the SPI database, list the rows with credit_park_reason set, direction INBOUND and status PROCESSING, in transfers (kind transfer) and in refunds (kind refund): a second park with the same labels does not alert again. The reason there can be newer than the one here: for RETURNED_ON_RAIL the payer already has the money back. Then follow the step for each reason in runbook_url. Never post or reverse the credit by hand in the ledger and never edit the row by SQL: when the guide has no step left, escalate to Lerian support with the transfer or refund ID.

> **Warning:** Never manually post or reverse credits in the ledger, and never edit SPI database rows directly via SQL. Always follow the runbook steps. If the runbook does not resolve the issue, escalate to Lerian support with the transfer or refund ID.

**Template details:**

The new `templates/prometheusrule.yaml` template renders a `PrometheusRule` resource when both `spi.enabled` and `monitoring.prometheusRule.enabled` are `true`:

```yaml
{{- if and .Values.spi.enabled ((.Values.monitoring).prometheusRule).enabled }}
apiVersion: monitoring.coreos.com/v1
kind: PrometheusRule
metadata:
  name: {{ include "plugin-br-pix-lerian.name" . }}-alerts
  namespace: {{ include "global.namespace" . }}
  labels:
    {{- include "plugin-br-pix-lerian.labels" (dict "context" . "component" "spi") | nindent 4 }}
    {{- with .Values.monitoring.prometheusRule.labels }}
    {{- toYaml . | nindent 4 }}
    {{- end }}
spec:
  groups:
    - name: spi-inbound-credit-parked
      interval: 1m
      rules:
        - alert: PixInboundCreditParked
          expr: |-
            (sum by (namespace, k8s_namespace_name, ispb, kind, reason, class, code, flow) (increase(pix_transfers_credit_parked_total[10m])) > 0)
            or
            sum by (namespace, k8s_namespace_name, ispb, kind, reason, class, code, flow) (
              pix_transfers_credit_parked_total
              unless
              pix_transfers_credit_parked_total offset 10m
            )
          for: 0m
          labels:
            severity: critical
          annotations:
            summary: "Received Pix {{ `{{ $labels.kind }}` }} credit parked ({{ `{{ or $labels.class $labels.reason }}` }}), ISPB {{ `{{ $labels.ispb }}` }}"
            description: "An incoming Pix (kind transfer) or returned Pix (kind refund) settled at BACEN, but its ledger credit, or the block due with it, is not confirmed. Namespace {{ `{{ or $labels.k8s_namespace_name $labels.namespace }}` }}, institution ISPB {{ `{{ $labels.ispb }}` }}, class {{ `{{ $labels.class }}` }}, reason {{ `{{ $labels.reason }}` }}, code {{ `{{ $labels.code }}` }}, flow {{ `{{ $labels.flow }}` }}."
            runbook_url: "https://docs.lerian.studio/en/interfaces/pix-lerian/pix-lerian-spi#credit-a-received-pix-that-is-parked"
            action: >-
              Start now: for some causes the credit route posts only until 45 minutes after the park. In the SPI
              database, list the rows with credit_park_reason set, direction INBOUND and status PROCESSING, in transfers
              (kind transfer) and in refunds (kind refund): a second park with the same labels does not alert again.
              The reason there can be newer than the one here: for RETURNED_ON_RAIL the payer already has the money
              back. Then follow the step for each reason in runbook_url. Never post or reverse the credit by
              hand in the ledger and never edit the row by SQL: when the guide has no step left, escalate to Lerian
              support with the transfer or refund ID.
{{- end }}
```

The resource includes standard chart labels (via `plugin-br-pix-lerian.labels`) plus any custom labels from `monitoring.prometheusRule.labels`.

## Configuration Reference

The chart now declares the `monitoring` configuration block in `values.yaml` and `values.schema.json`. This block controls Prometheus Operator integration.

### monitoring

| Field | Type | Default | Description |
|-------|------|---------|-------------|
| `monitoring.prometheusRule.enabled` | boolean | `false` | Render the `PrometheusRule` resource for parked credit alerting |
| `monitoring.prometheusRule.labels` | object | `{}` | Extra labels on the `PrometheusRule` (the Prometheus Operator selects rules by label and namespace) |

**Schema validation:**

The `values.schema.json` now declares the `monitoring` key at the root level:

```json
"monitoring": {
  "type": "object",
  "additionalProperties": false,
  "properties": {
    "prometheusRule": {
      "type": "object",
      "additionalProperties": false,
      "properties": {
        "enabled": {
          "type": "boolean"
        },
        "labels": {
          "type": "object",
          "additionalProperties": {
            "type": "string"
          }
        }
      }
    }
  }
}
```

Helm validates values against the schema on every install and upgrade. The schema enforces:

- `monitoring` must be an object
- `monitoring.prometheusRule` must be an object
- `monitoring.prometheusRule.enabled` must be a boolean
- `monitoring.prometheusRule.labels` must be an object with string values
- No additional properties are allowed under `monitoring` or `monitoring.prometheusRule`

**Example configuration:**

```yaml
monitoring:
  prometheusRule:
    enabled: true
    labels:
      prometheus: kube-prometheus
      role: alert-rules
      team: payments
```

> **Note:** The `monitoring.prometheusRule.labels` field accepts any key-value pairs. Configure the labels to match your Prometheus instance's `ruleSelector`. Common label keys include `prometheus`, `role`, `team`, and `app`.

## Preview changes before upgrading

```bash
helm diff upgrade <release-name> oci://ghcr.io/lerianstudio/plugin-br-pix-lerian-helm --namespace <namespace> --version 2.6.0
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade <release-name> oci://ghcr.io/lerianstudio/plugin-br-pix-lerian-helm --namespace <namespace> --version 2.6.0
```
<!-- {% endraw %} -->
