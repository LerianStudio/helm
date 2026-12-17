<!-- {% raw %} -->
# Helm Upgrade from v3.3.0 to v3.4.0

## Topics

- **[Overview](#overview)**
- **[Features](#features)**
  - [1. Collections receiver payment operation support](#1-collections-receiver-payment-operation-support)
  - [2. Collections electronic payer (DDA) operation support](#2-collections-electronic-payer-dda-operation-support)
- **[Configuration Reference](#configuration-reference)**
- **[Migration Steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This guide covers the `plugin-br-payments` chart upgrade from `3.3.0` to `3.4.0`. The application version remains `1.8.0`; the chart bump to `3.4.0` is a minor release that introduces two new optional configuration flags for the collections module when the LERIAN provider is enabled. These flags control whether the LERIAN provider declares the bill-payment (receiver payment) operation and the electronic payer (DDA payer) operation.

This upgrade requires no operator action beyond running the upgrade command. Both new configuration flags are optional and default to `false` in the application binary. Existing deployments will continue to work without values changes.

## Features

### 1. Collections receiver payment operation support

A new optional configuration flag `COLLECTIONS_RECEIVER_PAYMENT_ENABLED` was added to the ConfigMap template. When set to `"true"` and the LERIAN provider is included in `ENABLED_PROVIDERS`, the LERIAN provider will declare the bill-payment operation, allowing a BANKSLIP payment route to name LERIAN as the provider. The collections module will then pay a boleto as Recebedora at the PCR.

**Template change:**

**Before (v3.3.0):**

```yaml
  {{- if hasKey $cm "COLLECTIONS_PCR_RAIL_BUNDLE_ENABLED" }}
  COLLECTIONS_PCR_RAIL_BUNDLE_ENABLED: {{ index $cm "COLLECTIONS_PCR_RAIL_BUNDLE_ENABLED" | quote }}
  {{- end }}
  {{- if hasKey $cm "COLLECTIONS_QUEUE_WATCH_INTERVAL_SEC" }}
  COLLECTIONS_QUEUE_WATCH_INTERVAL_SEC: {{ index $cm "COLLECTIONS_QUEUE_WATCH_INTERVAL_SEC" | quote }}
  {{- end }}
```

**After (v3.4.0):**

```yaml
  {{- if hasKey $cm "COLLECTIONS_PCR_RAIL_BUNDLE_ENABLED" }}
  COLLECTIONS_PCR_RAIL_BUNDLE_ENABLED: {{ index $cm "COLLECTIONS_PCR_RAIL_BUNDLE_ENABLED" | quote }}
  {{- end }}
  {{- /* Read only when LERIAN is in ENABLED_PROVIDERS. "true" has the LERIAN provider
     declare the bill-payment operation, so a BANKSLIP payment route may name LERIAN
     and the collections module pays a boleto as Recebedora at the PCR. No chart
     default (app default "false": a payment route to LERIAN is refused, 422
     PBP-0702). */}}
  {{- if hasKey $cm "COLLECTIONS_RECEIVER_PAYMENT_ENABLED" }}
  COLLECTIONS_RECEIVER_PAYMENT_ENABLED: {{ index $cm "COLLECTIONS_RECEIVER_PAYMENT_ENABLED" | quote }}
  {{- end }}
  {{- /* Read only when LERIAN is in ENABLED_PROVIDERS. "true" has the LERIAN provider
     declare the electronic payer (DDA payer) operation. No chart default (app
     default "false": a new electronic payer route to LERIAN is refused, 422
     PBP-0702). */}}
  {{- if hasKey $cm "COLLECTIONS_ELECTRONIC_PAYER_ENABLED" }}
  COLLECTIONS_ELECTRONIC_PAYER_ENABLED: {{ index $cm "COLLECTIONS_ELECTRONIC_PAYER_ENABLED" | quote }}
  {{- end }}
  {{- if hasKey $cm "COLLECTIONS_QUEUE_WATCH_INTERVAL_SEC" }}
  COLLECTIONS_QUEUE_WATCH_INTERVAL_SEC: {{ index $cm "COLLECTIONS_QUEUE_WATCH_INTERVAL_SEC" | quote }}
  {{- end }}
```

**Operational impact:**

If you do not set `COLLECTIONS_RECEIVER_PAYMENT_ENABLED` in your values overlay, the application defaults to `false`. Any attempt to create a BANKSLIP payment route that names LERIAN as the provider will be rejected with a `422 PBP-0702` error. To enable this operation, add the flag to your values overlay:

```yaml
app:
  configmap:
    COLLECTIONS_RECEIVER_PAYMENT_ENABLED: "true"
```

> **Note:** This flag is read only when LERIAN is included in the `ENABLED_PROVIDERS` list. If LERIAN is not enabled, the flag has no effect.

> **Warning:** Enabling this flag allows the collections module to pay boletos as Recebedora at the PCR. Ensure your LERIAN provider integration is configured and tested before enabling this operation in production.

### 2. Collections electronic payer (DDA) operation support

A new optional configuration flag `COLLECTIONS_ELECTRONIC_PAYER_ENABLED` was added to the ConfigMap template. When set to `"true"` and the LERIAN provider is included in `ENABLED_PROVIDERS`, the LERIAN provider will declare the electronic payer (DDA payer) operation, allowing new electronic payer routes to name LERIAN as the provider.

**Operational impact:**

If you do not set `COLLECTIONS_ELECTRONIC_PAYER_ENABLED` in your values overlay, the application defaults to `false`. Any attempt to create a new electronic payer route that names LERIAN as the provider will be rejected with a `422 PBP-0702` error. To enable this operation, add the flag to your values overlay:

```yaml
app:
  configmap:
    COLLECTIONS_ELECTRONIC_PAYER_ENABLED: "true"
```

> **Note:** This flag is read only when LERIAN is included in the `ENABLED_PROVIDERS` list. If LERIAN is not enabled, the flag has no effect.

> **Important:** Enabling this flag allows the creation of electronic payer (DDA) routes to LERIAN. Verify that your LERIAN provider integration supports DDA operations before enabling this flag in production.

## Configuration Reference

| Flag | Default | Description |
|------|---------|-------------|
| `COLLECTIONS_RECEIVER_PAYMENT_ENABLED` | `"false"` (app default) | When `"true"` and LERIAN is in `ENABLED_PROVIDERS`, the LERIAN provider declares the bill-payment operation. A BANKSLIP payment route may name LERIAN, and the collections module pays a boleto as Recebedora at the PCR. When `"false"`, payment routes to LERIAN are refused with `422 PBP-0702`. |
| `COLLECTIONS_ELECTRONIC_PAYER_ENABLED` | `"false"` (app default) | When `"true"` and LERIAN is in `ENABLED_PROVIDERS`, the LERIAN provider declares the electronic payer (DDA payer) operation. When `"false"`, new electronic payer routes to LERIAN are refused with `422 PBP-0702`. |

**Example values overlay:**

```yaml
app:
  configmap:
    # Enable LERIAN bill-payment operation (optional)
    COLLECTIONS_RECEIVER_PAYMENT_ENABLED: "true"
    # Enable LERIAN electronic payer (DDA) operation (optional)
    COLLECTIONS_ELECTRONIC_PAYER_ENABLED: "true"
```

| Setting | v3.3.0 | v3.4.0 |
|---------|--------|--------|
| `app.configmap.COLLECTIONS_RECEIVER_PAYMENT_ENABLED` | not present | optional (no chart default, app default `"false"`) |
| `app.configmap.COLLECTIONS_ELECTRONIC_PAYER_ENABLED` | not present | optional (no chart default, app default `"false"`) |

## Migration Steps

1. **(Optional)** If you want to enable the LERIAN bill-payment operation, add `COLLECTIONS_RECEIVER_PAYMENT_ENABLED: "true"` to your values overlay under `app.configmap`. If you do not add this flag, the application will default to `"false"` and refuse BANKSLIP payment routes to LERIAN.

2. **(Optional)** If you want to enable the LERIAN electronic payer (DDA) operation, add `COLLECTIONS_ELECTRONIC_PAYER_ENABLED: "true"` to your values overlay under `app.configmap`. If you do not add this flag, the application will default to `"false"` and refuse new electronic payer routes to LERIAN.

3. Run the upgrade command during a maintenance window (see [Command to upgrade](#command-to-upgrade)).

4. Verify all pods are running and healthy after the upgrade:

```bash
kubectl get pods -n midaz-plugins
```

5. **(Optional)** If you enabled either flag, verify the ConfigMap contains the new environment variables:

```bash
kubectl get configmap -n midaz-plugins -l app.kubernetes.io/name=plugin-br-payments -o yaml | grep -E 'COLLECTIONS_RECEIVER_PAYMENT_ENABLED|COLLECTIONS_ELECTRONIC_PAYER_ENABLED'
```

6. **(Optional)** If you enabled `COLLECTIONS_RECEIVER_PAYMENT_ENABLED`, test creating a BANKSLIP payment route that names LERIAN as the provider. If you enabled `COLLECTIONS_ELECTRONIC_PAYER_ENABLED`, test creating an electronic payer route to LERIAN. Verify the operations are accepted by the application.

> **Note:** The upgrade triggers a rolling restart of the plugin pods. Depending on your replica count and readiness probe configuration, this may cause brief request handling interruptions.

## Preview changes before upgrading

```bash
helm diff upgrade my-payments oci://ghcr.io/lerianstudio/plugin-br-payments-helm --namespace midaz-plugins --version 3.4.0
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade my-payments oci://ghcr.io/lerianstudio/plugin-br-payments-helm --namespace midaz-plugins --version 3.4.0
```
<!-- {% endraw %} -->
