<!-- {% raw %} -->
# Helm Upgrade from v2.4.0 to v2.5.0

## Topics

- **[Fixes](#fixes)**
  - [1. appsIngress refuses to publish /internal routes](#1-appsingress-refuses-to-publish-internal-routes)
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Fixes

### 1. appsIngress refuses to publish /internal routes

**What changed:**

The default `appsIngress.routes` now publish the client API prefixes only, and the render fails for any route that would publish an app's `/internal` group. This chart version needs Pix images 1.7.0 or later.

| Route | v2.4.0 | v2.5.0 |
|-------|--------|--------|
| `spi` | `/spi` (Prefix) | `/spi/v1` (Prefix) + `/spi/health` and `/spi/version` (Exact) |
| `dictHub` | `/dict-hub` (Prefix) | `/dict-hub/v1` (Prefix) + `/dict-hub/health` and `/dict-hub/version` (Exact) |
| `cobHub` | `/cob-hub` (Prefix) | `/cob-hub/v1` (Prefix) + `/cob-hub/health` and `/cob-hub/version` (Exact) |

The guard fails the render when an enabled component's route has an `/internal` segment, or is a non-Exact route of `spi`, `dictHub`, `cobHub`, `pixauto` or `adapterLerian` at that app's bare prefix (`/spi`, `/dict-hub`, `/cob-hub`, `/pixauto`, `/lerian`) or at `/`, or an ALB wildcard such as `/spi/*`. It applies to `appsIngress` only; `providersIngress` is unchanged because adapter-lerian serves its webhooks under `/lerian/internal/v1`.

**Why it matters:**

`/internal` routes are in-cluster calls between Pix components. The bare prefixes published them on the client ingress.

**Requires Pix images 1.7.0 or later.** Pix 1.6.0 serves the routes below only under `/internal`, so with 1.6.0 images this chart version leaves their callers without a route. Upgrade the Pix images to 1.7.0 and change the callers **before** taking this chart version.

**Routes that moved off `/internal` (Pix 1.6.0 to 1.7.0, no alias; the old path now answers 404):**

| App | Pix 1.6.0 | Pix 1.7.0 |
|-----|-----------|-----------|
| SPI | `/spi/internal/v1/executions/schedules/{dispatch,window-close,day-close,reconcile,overdue}` (POST) | `/spi/v1/executions/schedules/{dispatch,window-close,day-close,reconcile,overdue}` |
| SPI | `/spi/internal/v1/executions/schedules/open-claims` (GET) | `/spi/v1/executions/schedules/open-claims` |
| SPI | `/spi/internal/v1/executions/recurrences/materialize` (POST) | `/spi/v1/executions/recurrences/materialize` |
| SPI | `/spi/internal/v1/executions/inbound-scheduled-messages/open-claims` (GET) | `/spi/v1/executions/inbound-scheduled-messages/open-claims` |
| SPI | `/spi/internal/v1/scheduled-payments/{schedule_id}/conclude-parked` (POST) | `/spi/v1/scheduled-payments/{schedule_id}/conclude-parked` |
| SPI | `/spi/internal/v1/transfers/debit-recovery` (POST) | `/spi/v1/transfers/debit-recovery` |
| SPI | `/spi/internal/v1/transfers/dispatch-outcome-recovery` (POST) | `/spi/v1/transfers/dispatch-outcome-recovery` |
| SPI | `/spi/internal/v1/transfers/{transfer_id}/conclude-not-dispatched` (POST) | `/spi/v1/transfers/{transfer_id}/conclude-not-dispatched` |
| SPI | `/spi/internal/v1/refunds/{refund_id}/conclude-not-dispatched` (POST) | `/spi/v1/refunds/{refund_id}/conclude-not-dispatched` |
| Pix Automatico | `/pixauto/internal/v1/executions/authorization-requests/expire` (POST) | `/pixauto/v1/executions/authorization-requests/expire` |
| Pix Automatico | `/pixauto/internal/v1/executions/authorizations/conclusion-timeout/notify` (POST) | `/pixauto/v1/executions/authorizations/conclusion-timeout/notify` |
| Pix Automatico | `/pixauto/internal/v1/executions/settlements/{dispatch,intraday-retry,window-close,reconcile}` (POST) | `/pixauto/v1/executions/settlements/{dispatch,intraday-retry,window-close,reconcile}` |
| Pix Automatico | `/pixauto/internal/v1/executions/open-claims` (GET) | `/pixauto/v1/executions/open-claims` |
| COB hub | `/cob-hub/internal/v1/cob/backlog/orphaned-collections` (GET) and `.../{id}/resolve` (POST) | `/cob-hub/v1/backlog/orphaned-collections` and `.../{id}/resolve` |
| COB hub | `/cob-hub/internal/v1/cob/backlog/orphaned-cancellations` (GET) and `.../{id}/resolve` (POST) | `/cob-hub/v1/backlog/orphaned-cancellations` and `.../{id}/resolve` |
| COB hub | `/cob-hub/internal/v1/cob/backlog/create-operations` (GET) and `.../{id}/reprocess` (POST) | `/cob-hub/v1/backlog/create-operations` and `.../{id}/reprocess` |
| COB hub | `/cob-hub/internal/v1/cob/backlog/notification-outbox/reprocess` (POST) | `/cob-hub/v1/backlog/notification-outbox/reprocess` |

That is 27 routes: 13 on SPI, 7 on Pix Automatico and 7 on the COB hub (the `/cob` segment is dropped). The DICT hub moved none.

New in Pix 1.7.0, not moved: `POST /spi/v1/settlement-reports/sweep`.

Through this chart the Pix Automatico execution routes were never reachable before (the chart refused `/pixauto/internal` since 2.1.0); since Pix 1.7.0 they are served under `/pixauto/v1`, which the default route already publishes; this chart version only adds the Exact `/pixauto/version` route to the pixauto defaults.

**Who is affected:**

- **A client or operator that calls any route above through the ingress.** Change the URL to the Pix 1.7.0 path.
- **A client whose `appsIngress.routes` override uses a bare `/spi`, `/dict-hub`, `/cob-hub` or `/pixauto` Prefix, `/`, `/spi/*` or any `/internal` path.** `helm template`, `install` and `upgrade` fail with `plugin-br-pix-lerian: appsIngress route "/spi" (pathType Prefix) publishes an /internal route group on the apps host. /internal routes are in-cluster calls between Pix components and must not be routed from outside the cluster. Publish the client API prefix instead (/spi/v1, /dict-hub/v1, /cob-hub/v1, /pixauto/v1), as values.yaml ships by default.` Replace each such route with `Prefix /<app>/v1` plus `Exact /<app>/health` and `Exact /<app>/version`.
- **A client on the default routes.** `/spi`, `/dict-hub` and `/cob-hub` paths outside `/v1`, `/health` and `/version` (including `<prefix>/internal/*` and `<prefix>/readyz`) are no longer answered on the apps host.

**How to handle it:**

Replace an override like

```yaml
appsIngress:
  routes:
    - {path: /spi, component: spi}
```

with

```yaml
appsIngress:
  routes:
    - {path: /spi/v1, pathType: Prefix, component: spi}
    - {path: /spi/health, pathType: Exact, component: spi}
    - {path: /spi/version, pathType: Exact, component: spi}
```

and likewise `/dict-hub/v1` and `/cob-hub/v1`.

## Preview changes before upgrading

```bash
helm diff upgrade <release-name> oci://ghcr.io/lerianstudio/plugin-br-pix-lerian-helm --namespace <namespace> --version 2.5.0
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

```bash
helm upgrade <release-name> oci://ghcr.io/lerianstudio/plugin-br-pix-lerian-helm --namespace <namespace> --version 2.5.0
```
<!-- {% endraw %} -->
