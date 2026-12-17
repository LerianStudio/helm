<!-- {% raw %} -->
# Helm Upgrade from v0.9.5 to v0.9.6

## Topics

- **[Overview](#overview)**
- **[Fixes](#fixes)**
  - [1. Payment Signing Configuration Now Applied to Worker](#1-payment-signing-configuration-now-applied-to-worker)
- **[Configuration Reference](#configuration-reference)**
  - [Payment Signing Configuration](#payment-signing-configuration)
- **[Migration Steps](#migration-steps)**
  - [Step 1: Review Your Payment Signing Configuration](#step-1-review-your-payment-signing-configuration)
  - [Step 2: Remove Stale Worker Overrides (If Present)](#step-2-remove-stale-worker-overrides-if-present)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

This release fixes the payment-order signing configuration so that the **worker** receives the same signing key, certificate, and algorithm as the api. Previously, the worker did not receive these values from the chart, requiring operators to duplicate them manually in `worker.extraConfigmap` and `worker.extraSecrets`. Now the chart renders them automatically for both components from the single source in `api.secrets` and `api.configmap`.

| Setting | v0.9.5 | v0.9.6 |
|---------|--------|--------|
| Chart Version | 0.9.5 | 0.9.6 |
| App Version | 1.9.0 | 1.9.0 |
| Payment Signing Config Rendered for Worker | No (manual workaround required) | Yes (automatic from `api.*`) |

**No breaking changes for a documented setup.** If you worked around the issue with `worker.extraConfigmap` and `worker.extraSecrets`, the values in `api.*` now win: in single-tenant the worker always takes the api's algorithm, and a PEM in `worker.extraSecrets` is skipped when `api.secrets` carries the same key. A stale copy therefore cannot outlive a key rotation in `api.*`. A PEM in `worker.extraSecrets` still reaches the worker when `api.secrets` has none, which is the case when the api reads its PEMs from `api.existingSecret.name`; see [Step 2](#step-2-remove-stale-worker-overrides-if-present) before you remove it.

> **Note:** The pods restart on this upgrade even with unchanged values. The ConfigMaps and Secrets carry the `helm.sh/chart` label, which changes to `plugin-br-pix-jd-helm-0.9.6`, and the Deployments hash those objects into the `checksum/config` and `checksum/secret` pod annotations. The api pods restart with a rolling update. With `worker.enabled=true`, the worker pods restart with the `Recreate` strategy: the old worker stops before the new one starts.

## Fixes

### 1. Payment Signing Configuration Now Applied to Worker

**What changed:**

The chart now renders the payment-order signing configuration for the **worker** in addition to the api. The worker signs the later-hop MED return, so it needs the same private key, certificate, and algorithm as the api. Previously, these values were only rendered in the api's ConfigMap and Secret, and operators had to duplicate them manually in `worker.extraConfigmap` and `worker.extraSecrets`.

The following values are now automatically rendered for the worker from the single source in `api.*`:

- `api.secrets.JD_PAYMENT_SIGNING_PRIVATE_KEY` → worker Secret
- `api.secrets.JD_PAYMENT_SIGNING_CERTIFICATE` → worker Secret
- `api.configmap.JD_PAYMENT_SIGNING_ALGORITHM` → worker ConfigMap

**Why it matters:**

Without the signing key and certificate, the worker cannot sign MED returns, and those operations fail. Before this fix, operators had to maintain two copies of the signing configuration (one in `api.*` and one in `worker.extra*`), which created a risk of configuration drift during key rotation. Now the chart maintains a single source of truth in `api.*` and renders it for both components automatically.

**Template changes:**

The worker ConfigMap merge order now includes the payment signing algorithm:

**Before (v0.9.5):**

```yaml
{{- $data := mergeOverwrite $platform $domain $qrcode $cron $mt $streaming $courierClaims (.Values.worker.extraConfigmap | default dict) -}}
```

**After (v0.9.6):**

```yaml
{{- $signing := fromYaml (include "plugin-br-pix-jd.paymentSigningEnv" $) | default dict -}}
{{- $extraCfg := .Values.worker.extraConfigmap | default dict -}}
{{- if include "plugin-br-pix-jd.paymentSigningApplies" $ -}}
{{- $extraCfg = omit $extraCfg "JD_PAYMENT_SIGNING_ALGORITHM" -}}
{{- end -}}
{{- $data := mergeOverwrite $platform $domain $qrcode $cron $signing $mt $streaming $courierClaims $extraCfg -}}
```

The worker Secret now includes the payment signing key and certificate:

**Before (v0.9.5):**

```yaml
{{- range $key, $value := (.Values.worker.extraSecrets | default dict) }}
{{ $key }}: {{ $value | b64enc | quote }}
{{- end }}
```

**After (v0.9.6):**

```yaml
{{- $signing := include "plugin-br-pix-jd.paymentSigningSecrets" $ }}
{{- with $signing }}
{{- . | nindent 2 }}
{{- end }}
{{- $signingKeys := keys (fromYaml $signing | default dict) }}
{{- range $key, $value := (.Values.worker.extraSecrets | default dict) }}
{{- if not (has $key $signingKeys) }}
{{ $key }}: {{ $value | b64enc | quote }}
{{- end }}
{{- end }}
```

**Operational impact:**

- The worker now receives `JD_PAYMENT_SIGNING_ALGORITHM`, `JD_PAYMENT_SIGNING_PRIVATE_KEY`, and `JD_PAYMENT_SIGNING_CERTIFICATE` from the same source as the api (`api.configmap` and `api.secrets`)
- If you have been setting these values in `worker.extraConfigmap` or `worker.extraSecrets` as a workaround, the values in `api.*` now win: `worker.extraConfigmap.JD_PAYMENT_SIGNING_ALGORITHM` is dropped in single-tenant, and a PEM in `worker.extraSecrets` is skipped when `api.secrets` carries the same key
- The signing configuration is only rendered when it applies: with `MULTI_TENANT_ENABLED=true`, the app does not read these variables, so nothing is rendered or checked
- With `worker.existingSecret.name`, the chart does not render a Secret for the worker, so the gate does not apply to the worker — you must add the signing key and certificate to your existing Secret manually

**Values.yaml documentation updates:**

The comments for `api.configmap.JD_PAYMENT_SIGNING_ALGORITHM` and `api.secrets.JD_PAYMENT_SIGNING_PRIVATE_KEY` / `JD_PAYMENT_SIGNING_CERTIFICATE` now clarify that these values are rendered for both the api and the worker:

**Before (v0.9.5):**

```yaml
# JD_PAYMENT_SIGNING_ALGORITHM picks the payment-order signature:
# ECDSA_P256_SHA256 (app default when empty), ECDSA_P384_SHA384 or RSA_PKCS1_SHA256.
# It must match the key in api.secrets.JD_PAYMENT_SIGNING_PRIVATE_KEY. Emitted only
# when set.
```

**After (v0.9.6):**

```yaml
# JD_PAYMENT_SIGNING_ALGORITHM picks the payment-order signature:
# ECDSA_P256_SHA256 (app default when empty), ECDSA_P384_SHA384 or RSA_PKCS1_SHA256.
# It must match the key in api.secrets.JD_PAYMENT_SIGNING_PRIVATE_KEY. Emitted only
# when set, to the api and the worker.
```

**Before (v0.9.5):**

```yaml
# Optional, both or neither: the PEM private key that signs the JDPI payment order
# and the PEM certificate registered at JD for it. Needed only when the JD enforces
# signed orders; with neither, orders are sent unsigned. The render fails when only
# one is set. Multi-line: use --set-file or a YAML block scalar.
```

**After (v0.9.6):**

```yaml
# Optional, both or neither: the PEM private key that signs the JDPI payment order
# and the PEM certificate registered at JD for it. Needed only when the JD enforces
# signed orders; with neither, orders are sent unsigned. The render fails when only
# one is set. Rendered for the api and the worker. Multi-line: use --set-file or a
# YAML block scalar.
```

The helper comment in `_helpers.tpl` now clarifies that both the api and the worker receive the same keys:

**Before (v0.9.5):**

```
With MULTI_TENANT_ENABLED=true the app does not read these variables, so nothing is
rendered or checked.

With api.existingSecret.name the operator's Secret carries the two PEMs and the chart
renders no Secret of its own, so the gate does not apply.
```

**After (v0.9.6):**

```
The api and the worker get the same keys, from api.*. With MULTI_TENANT_ENABLED=true
the app does not read these variables, so nothing is rendered or checked.

With a component's existingSecret.name the operator's Secret carries the two PEMs and
the chart renders no Secret for it, so the gate does not apply to that component.
```

## Configuration Reference

### Payment Signing Configuration

The payment-order signing configuration is set once in `api.*` and rendered for both the api and the worker:

```yaml
api:
  configmap:
    # Optional: the signature algorithm. Must match the key type in
    # api.secrets.JD_PAYMENT_SIGNING_PRIVATE_KEY. Emitted only when set, to the api
    # and the worker. Choices: ECDSA_P256_SHA256 (app default when empty),
    # ECDSA_P384_SHA384, RSA_PKCS1_SHA256.
    JD_PAYMENT_SIGNING_ALGORITHM: ""
  secrets:
    # Optional, both or neither: the PEM private key that signs the JDPI payment order
    # and the PEM certificate registered at JD for it. Needed only when the JD enforces
    # signed orders; with neither, orders are sent unsigned. The render fails when only
    # one is set. Rendered for the api and the worker. Multi-line: use --set-file or a
    # YAML block scalar.
    JD_PAYMENT_SIGNING_PRIVATE_KEY: ""
    JD_PAYMENT_SIGNING_CERTIFICATE: ""
```

**Field reference:**

| Field | Default | Rendered for | Description |
|-------|---------|--------------|-------------|
| `api.configmap.JD_PAYMENT_SIGNING_ALGORITHM` | `""` (app default: `ECDSA_P256_SHA256`) | api, worker | The signature algorithm for payment orders. Must match the key type in `JD_PAYMENT_SIGNING_PRIVATE_KEY`. Emitted only when set. |
| `api.secrets.JD_PAYMENT_SIGNING_PRIVATE_KEY` | `""` | api, worker | The PEM private key that signs the JDPI payment order. Optional; with neither key nor certificate, orders are sent unsigned. The render fails when only one is set. |
| `api.secrets.JD_PAYMENT_SIGNING_CERTIFICATE` | `""` | api, worker | The PEM certificate registered at JD for the signing key. Optional; with neither key nor certificate, orders are sent unsigned. The render fails when only one is set. |

**Validation rules:**

The chart enforces the following at render time:

1. **Both or neither:** If you set `JD_PAYMENT_SIGNING_PRIVATE_KEY`, you must also set `JD_PAYMENT_SIGNING_CERTIFICATE`, and vice versa. The render fails when only one is set.
2. **Multi-tenant:** With `MULTI_TENANT_ENABLED=true`, the app does not read these variables, so nothing is rendered or checked.
3. **Existing secrets:** With `api.existingSecret.name` or `worker.existingSecret.name`, the chart does not render a Secret for that component, so the gate does not apply to it. You must add the signing key and certificate to your existing Secret manually.

**The values in `api.*` win over worker overrides:**

In single-tenant, `JD_PAYMENT_SIGNING_ALGORITHM` in `worker.extraConfigmap` is dropped: the worker signs with the api's key, so it always takes the api's algorithm, also when the api leaves it empty for the default. A signing key or certificate in `worker.extraSecrets` is skipped when `api.secrets` carries the same key, and still reaches the worker when it does not.

## Migration Steps

### Step 1: Review Your Payment Signing Configuration

Check whether you have been setting the payment signing configuration in `worker.extraConfigmap` or `worker.extraSecrets` as a workaround for the missing chart support.

**If you have NOT been setting these values in `worker.extra*`:**

No action is required. The chart now renders the signing configuration for the worker automatically from `api.*`.

**If you HAVE been setting these values in `worker.extra*`:**

Proceed to [Step 2](#step-2-remove-stale-worker-overrides-if-present).

### Step 2: Remove Stale Worker Overrides (If Present)

Where the api's PEMs live decides what you remove:

- **The PEMs are in `api.secrets`:** remove the signing key and certificate from `worker.extraSecrets` and the algorithm from `worker.extraConfigmap`. The chart already skips them; removing them keeps one source.
- **The api reads its PEMs from `api.existingSecret.name`:** the chart cannot see them, so the copies in `worker.extraSecrets` are still the worker's only source. Keep them, or set `worker.existingSecret.name` to the same Secret before you remove them. If you remove them without that, the worker sends unsigned orders again and a JD that requires the signature refuses them (JDPISPI017). `worker.existingSecret.name` replaces the worker's whole Secret: the chart then renders none, so `worker.secrets`, the other `worker.extraSecrets` entries and the `LICENSE_KEY` fallback stop applying. Confirm that Secret carries every credential the worker reads, or set `worker.licenseFile.existingSecret` for the license. You can always remove the algorithm from `worker.extraConfigmap`.

> **Note:** With `api.existingSecret.name` and no `worker.existingSecret.name`, the chart renders a Secret for the worker and now checks the signing values in `api.secrets` for it. A single leftover PEM there fails the render. Remove it, or set both.

**Before (v0.9.5 workaround, PEMs in `api.secrets`):**

```yaml
api:
  configmap:
    JD_PAYMENT_SIGNING_ALGORITHM: "ECDSA_P256_SHA256"
  secrets:
    JD_PAYMENT_SIGNING_PRIVATE_KEY: |
      -----BEGIN EC PRIVATE KEY-----
      ...
      -----END EC PRIVATE KEY-----
    JD_PAYMENT_SIGNING_CERTIFICATE: |
      -----BEGIN CERTIFICATE-----
      ...
      -----END CERTIFICATE-----

worker:
  extraConfigmap:
    JD_PAYMENT_SIGNING_ALGORITHM: "ECDSA_P256_SHA256"  # Remove this
  extraSecrets:
    JD_PAYMENT_SIGNING_PRIVATE_KEY: |  # Remove this
      -----BEGIN EC PRIVATE KEY-----
      ...
      -----END EC PRIVATE KEY-----
    JD_PAYMENT_SIGNING_CERTIFICATE: |  # Remove this
      -----BEGIN CERTIFICATE-----
      ...
      -----END CERTIFICATE-----
```

**After (v0.9.6):**

```yaml
api:
  configmap:
    JD_PAYMENT_SIGNING_ALGORITHM: "ECDSA_P256_SHA256"
  secrets:
    JD_PAYMENT_SIGNING_PRIVATE_KEY: |
      -----BEGIN EC PRIVATE KEY-----
      ...
      -----END EC PRIVATE KEY-----
    JD_PAYMENT_SIGNING_CERTIFICATE: |
      -----BEGIN CERTIFICATE-----
      ...
      -----END CERTIFICATE-----

worker:
  extraConfigmap: {}  # Signing algorithm now rendered automatically
  extraSecrets: {}    # Signing key and certificate now rendered automatically
```

> **Important:** If you set the signing key and certificate with `--set-file` at install time, you must repeat those flags on every upgrade, or the chart will drop them and payment orders will go out unsigned. The chart does not store file contents in the release values.

**Verify the configuration:**

After upgrading, check that the worker ConfigMap and Secret include the signing configuration:

```bash
kubectl get configmap plugin-br-pix-jd-worker -n midaz-plugins -o yaml
kubectl get secret plugin-br-pix-jd-worker -n midaz-plugins -o yaml
```

You should see `JD_PAYMENT_SIGNING_ALGORITHM` in the ConfigMap and `JD_PAYMENT_SIGNING_PRIVATE_KEY` and `JD_PAYMENT_SIGNING_CERTIFICATE` in the Secret.

## Preview changes before upgrading

```bash
helm diff upgrade plugin-br-pix-jd oci://ghcr.io/lerianstudio/plugin-br-pix-jd-helm -n midaz-plugins --version 0.9.6 -f <your-values>.yaml
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade plugin-br-pix-jd oci://ghcr.io/lerianstudio/plugin-br-pix-jd-helm -n midaz-plugins --version 0.9.6 -f <your-values>.yaml
```

> **Important:** If you set the signing key and certificate with `--set-file` at install time, add the same two `--set-file` flags to this command. Otherwise the upgrade drops them and payment orders go out unsigned:

```bash
helm upgrade plugin-br-pix-jd oci://ghcr.io/lerianstudio/plugin-br-pix-jd-helm -n midaz-plugins --version 0.9.6 -f <your-values>.yaml \
  --set-file api.secrets.JD_PAYMENT_SIGNING_PRIVATE_KEY=./signing-key.pem \
  --set-file api.secrets.JD_PAYMENT_SIGNING_CERTIFICATE=./signing-cert.pem
```
<!-- {% endraw %} -->
