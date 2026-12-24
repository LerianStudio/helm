<!-- {% raw %} -->
# Helm Upgrade from v1.4.0 to v1.4.1

## Topics

- **[Prometheus Alert Description Update](#prometheus-alert-description-update)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

---

## Prometheus Alert Description Update

This patch release updates the description field of the `TedRefusedPostingsParked` Prometheus alert to provide more detailed troubleshooting guidance for operators.

| Setting | v1.4.0 | v1.4.1 |
|---------|--------|--------|
| Chart version | `1.4.0` | `1.4.1` |
| App version | `1.0.0-beta.86` | `1.0.0-beta.86` |

### Alert Description Changes

The `TedRefusedPostingsParked` alert description has been enhanced with additional troubleshooting steps for the `routing-missing` error class.

**Before (v1.4.0):**
```yaml
description: "Institution {{ `{{ $labels.tenant }}` }} has a {{ `{{ $labels.kind }}` }} that Midaz refused or never answered, class {{ `{{ $labels.class }}` }}, code {{ `{{ $labels.code }}` }} (ted_refused_postings_parked). routing-missing: bind the route in the routing document, the worker sends it again. antifraud-unavailable: the Tracer did not answer, the worker sends it again; nothing needs doing unless it stays. An antifraud review the partner has not allowed must be repeated with CREDIT before its deadline, and a posting with an unanswered attempt past the window is escalated. antifraud-refused: the Tracer denied it and the worker never sends it again: RETURN the credit, or for a refund decide with the compliance owner, then RETRY_LEDGER_EFFECT. account-refused: fix the account in Midaz, then CREDIT or RETRY_LEDGER_EFFECT, or RETURN the credit. never-sent: nothing left for Midaz; a refund is sent again alone, a credit needs CREDIT or RETURN. unanswered: a fee refund Midaz has not answered for five minutes; the worker repeats it, check Midaz if it stays. fee-skip-refused: allow the fee skip on the ledger, then the worker repeats the refund."
```

**After (v1.4.1):**
```yaml
description: "Institution {{ `{{ $labels.tenant }}` }} has a {{ `{{ $labels.kind }}` }} that Midaz refused or never answered, class {{ `{{ $labels.class }}` }}, code {{ `{{ $labels.code }}` }} (ted_refused_postings_parked). routing-missing: bind the route in the routing document, the worker sends it again; by flow name, 0579: the route does not exist, create it in the Charter; 0580: the route exists and lacks a role, add the role that ledgerRefusal.role names to it in the Charter; NO_BINDING, read ledgerVersion in the coverage, then look for a pod of an older image. antifraud-unavailable: the Tracer did not answer, the worker sends it again; nothing needs doing unless it stays. An antifraud review the partner has not allowed must be repeated with CREDIT before its deadline, and a posting with an unanswered attempt past the window is escalated. antifraud-refused: the Tracer denied it and the worker never sends it again: RETURN the credit, or for a refund decide with the compliance owner, then RETRY_LEDGER_EFFECT. account-refused: fix the account in Midaz, then CREDIT or RETRY_LEDGER_EFFECT, or RETURN the credit. never-sent: nothing left for Midaz; a refund is sent again alone, a credit needs CREDIT or RETURN; only RECORD_INSTITUTION when the money is the institution's own. unanswered: a fee refund Midaz has not answered for five minutes; the worker repeats it, check Midaz if it stays. fee-skip-refused: allow the fee skip on the ledger, then the worker repeats the refund. The runbook lists what each class asks for."
```

**Impact:** This change provides operators with more specific troubleshooting steps when encountering `routing-missing` errors:

- **Error code 0579**: The route does not exist in the Charter. Operators should create the missing route.
- **Error code 0580**: The route exists but lacks a required role. Operators should add the role specified in `ledgerRefusal.role` to the route in the Charter.
- **NO_BINDING error**: Operators should read the `ledgerVersion` field in the coverage data and check for pods running an older image version.

Additionally, the `never-sent` error class guidance now includes the clarification to only use `RECORD_INSTITUTION` when the money belongs to the institution itself.

> **Note:** This is a documentation-only change in the Prometheus alert template. No configuration changes are required, and the upgrade will not trigger any pod restarts or service disruptions.

---

## Preview changes before upgrading

```bash
helm diff upgrade plugin-br-ted-lerian oci://ghcr.io/lerianstudio/plugin-br-ted-lerian-helm --namespace plugin-br-ted-lerian --version 1.4.1
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade plugin-br-ted-lerian oci://ghcr.io/lerianstudio/plugin-br-ted-lerian-helm --namespace plugin-br-ted-lerian --version 1.4.1
```
<!-- {% endraw %} -->
