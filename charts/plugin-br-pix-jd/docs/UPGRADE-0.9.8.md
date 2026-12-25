<!-- {% raw %} -->
# Helm Upgrade from v0.9.7 to v0.9.8

## Topics

- **[Overview](#overview)**
- **[Features](#features)**
  - [1. Trusted Proxy Support](#1-trusted-proxy-support)
  - [2. Application Version Bump](#2-application-version-bump)
- **[Configuration Reference](#configuration-reference)**
  - [Trusted Proxy Configuration](#trusted-proxy-configuration)
- **[Before you upgrade](#before-you-upgrade)**
- **[Institutions that post by flow name](#institutions-that-post-by-flow-name)**
- **[Mixed versions during the rollout](#mixed-versions-during-the-rollout)**
- **[Rolling back](#rolling-back)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

## Overview

The chart is a **patch release** (0.9.7 to 0.9.8): it now passes `api.configmap.TRUSTED_PROXIES` to the API. Charts up to 0.9.7 ignored that key. The application it ships is a **minor release with required steps** (1.9.1 to 1.10.0): read [Before you upgrade](#before-you-upgrade) and roll the worker before the API, as [Command to upgrade](#command-to-upgrade) shows.

| Setting | v0.9.7 | v0.9.8 |
|---------|--------|--------|
| Chart Version | 0.9.7 | 0.9.8 |
| App Version | 1.9.1 | 1.10.0 |
| API Image Tag | 1.9.1 | 1.10.0 |
| Worker Image Tag | 1.9.1 | 1.10.0 |
| Migrations Image Tag | 1.9.1 | 1.10.0 |
| `api.configmap.TRUSTED_PROXIES` | Ignored | Optional, passed to the API |

## Features

### 1. Trusted Proxy Support

The API sends the caller's address to the Access Manager, which checks it against the IP allowlist of the organization or partner. `api.configmap.TRUSTED_PROXIES` names the addresses the API believes when they say who the caller is. The worker does not read it.

You need it only if your organization or a partner keeps an IP allowlist in the Access Manager. The [chart README](../README.md#optional-values) describes the value and the matching settings of the Access Manager and Product Console.

### 2. Application Version Bump

The API, the worker and the migrations move from **1.9.1** to **1.10.0**. If you pin image tags in your values file, set the three to `1.10.0`. The upgrade command below holds the API back on its own for the first step.

## Configuration Reference

### Trusted Proxy Configuration

```yaml
api:
  configmap:
    # CIDRs only: the proxies and load balancers in front of the API, and the network
    # Product Console calls the API from. Replace with your own ranges.
    TRUSTED_PROXIES: "10.20.0.0/28,10.20.1.0/28"
```

> **Important:** List no wider range than you need, and not the whole pod network. Any address inside a listed range can choose the caller address that is checked. If Product Console calls the API inside the cluster, give its pods a dedicated range (an IP pool or a node subnet) and list that range: a narrow range around the current pods stops matching when a pod moves.

- A bare address, such as `192.168.1.100`, is dropped with an error log. Write `192.168.1.100/32`.
- A range wider than `/8` (IPv4) or `/48` (IPv6) is dropped too. If nothing is left, the value counts as empty.

## Before you upgrade

1. **Prepare the ledger.**
   - Finish any Midaz upgrade before step 1: the Tracer first, then every ledger pod. After 1.10.0 runs, take a ledger below `v4.5.0` to a `v4.5` to `v4.7` release on every pod before `v4.8.0`, and never roll a ledger back below `v4.5.0`: an older pod moves the balances of a returned Pix and records no transaction until an operator acts.
   - Turn on `settings.overrides.allowDebtSettlementSkip` in every ledger at `v4.8.0-beta.50` or later that receives a Pix blocked by the cautelar rule. Without it, the ledger refuses the credit and the block with `422 0490`, and nothing is posted. Turn it on only after every pod of that ledger runs such a version, never roll that ledger back below it afterwards, and take a ledger on `beta.50` or `beta.51` to `beta.52` or later first. A ledger that reaches such a version after this upgrade needs the setting as soon as its last pod rolls.
   - The setting serves every `/v2` caller, not only this application: let only trusted systems and people create transactions in that ledger.
2. **Apply migrations `000098` to `000115`.** 1.10.0 reads columns they add: while a database lacks them, its transaction and MED refund reads fail with SQLSTATE 42703. Who runs them depends on the install:

   | Install | Runs the migrations | When |
   |---------|---------------------|------|
   | External PostgreSQL (default) | Job `plugin-br-pix-jd-migrations`, `pre-upgrade` hook | in step 1 of the upgrade, before any pod rolls out |
   | Bundled PostgreSQL (`postgresql.enabled=true`) | the same Job, `post-upgrade` hook | in step 1 of the upgrade, after the manifests are applied: the worker logs errors until the Job finishes |
   | Multi-tenant (`MULTI_TENANT_ENABLED=true`) | the Tenant Manager, in each tenant database | the chart renders no Job, and the Tenant Manager starts by itself only when the 1.10.0 API is up. Before step 1, apply them in each tenant with `targetVersion` 115 (`POST /v1/tenants/{tenantId}/migrations`) and confirm that every tenant database is at `000115` |
   | Single-tenant with the Job turned off (`migrations.enabled=false`) | you | the chart renders no Job: run the `plugin-br-pix-jd-migrations:1.10.0` image before step 1 |

3. **Check `api.configmap.TRUSTED_PROXIES` if your values file already sets it.** The value starts to apply on this upgrade. [Trusted Proxy Configuration](#trusted-proxy-configuration) says what it must cover. With an IP allowlist active, a call from Product Console answers `403` when the value does not cover its network.
4. **If your organization or a partner keeps an IP allowlist, set the three values.** They are `configmap.TRUSTED_PROXIES` in the Product Console chart, `auth.configmap.TRUSTED_PROXIES` in the Access Manager chart, and `api.configmap.TRUSTED_PROXIES` here. Each takes a different value. Set the Product Console one first. The `auth` one must cover three networks, added to the ranges it already holds: the ingress and load balancers in front of the Access Manager, the API, and the network Product Console calls the Access Manager from. If it misses the first, every sign-in through that ingress is refused for an organization or partner with a list. If it misses Product Console, or Product Console's own value is empty, every sign-in and session refresh through Product Console in an organization with a list is refused. If it misses the API, the list is not checked on the calls made through this API and nothing fails, so a sign-in test does not show it. List no wider range than you need, and not the whole pod network: any pod inside a listed range can choose the address checked at sign-in. The [chart README](../README.md#optional-values) describes the other two, what happens while one is unset, and a second key that Access Manager charts before 10.0.3 need.
5. **If a client will send `holdIds` to the MED effectuation**, first run the API and the worker on 1.10.0. Set `OUTBOX_ENABLED`, `STREAMING_ENABLED` and `STREAMING_BROKERS` in `api.configmap`, which the chart also gives to the worker. The worker and both flags are off by default.
6. **If an institution holds no route id**, it starts to post by flow name on this upgrade. Prepare its ledger and its Tracer policies before step 1, as the next section says.

## Institutions that post by flow name

Version 1.9.1 posts only by route id, and refuses the Pix of an institution that holds none. On 1.10.0, an institution posts by flow name when it holds no route id, or when the plugin setting `tenant_policy/posting.name_mode_organizations` lists it. For one that holds no route id, meet conditions 1 to 3 before step 1 and condition 4 right after step 3, because the Charter reads the flows from the 1.10.0 API. For one you switch from route ids, first finish the upgrade on every API and worker pod, and then meet all four before you list it.

1. Its Midaz runs `v4.8.0-beta.52` or later, with `allowDebtSettlementSkip` on as item 1 of [Before you upgrade](#before-you-upgrade) says. `MIDAZ_FEE_MODE` is not `legacy`: with it, no posting by flow name goes through.
2. `settings.overrides.allowFeeSkip` is on in the ledger. Without it, every return of a settled Pix Automático debit is refused with `PIX-0186`, and the payer stays debited.
3. If `tracer.mode` is `enforce`, or if `tracer.flow` is `decide` and the ledger has an `ENFORCE` binding, the Tracer must let two schemes through: `REFUND` and `PIX-CAUTELAR`. That takes `tracer.flow` set to `decide`, at least one published policy, and, in this ledger, two bindings on every published policy, one per scheme, with rules **and** limits set to `AUDIT`, before any enforcing binding.
   - Check it with `GET /v1/bindings/effective?ledger_id=<ledger>&scheme=REFUND` on the Tracer: every policy answers `AUDIT` for the rules and the limits. Repeat with `scheme=PIX-CAUTELAR`. A binding covers one ledger only.
   - With the default flow, `reserve`, or with no published policy, bindings have no effect and every active rule and limit applies. The Tracer can then refuse the return of a Pix Automático, and the payer stays debited. A settled Pix that it refused can stay uncredited until an operator acts.
   - If something is missing, follow this order: upgrade every Tracer pod; if no policy is published, publish one that holds every active rule and limit, `DENY` and `REVIEW` rules before `ALLOW` ones; add the bindings; then set `tracer.flow` to `decide`. If policies are already published, do not add one, since a policy applies to every ledger of the tenant: check that they hold every rule and limit this ledger needs, because one left out of every policy stops applying on `decide`.
4. The Charter, at `v1.0.0-beta.16` or later and with its approved `br` catalog at revision 3, has **applied** the routes to that Midaz, not only simulated them. It skips a flow its catalog lacks without an error, so confirm in the Midaz routes screen that `pix-out-reversal` (with its `fee-refund` leg), `pix-med-excess-credit`, `pix-med-fee-refund`, `pix-out-fee-refund` and their `-pj` names exist. Nothing checks the routes at the switch: without them, every sent Pix is refused with `PIX-0105` and every received credit waits as `ROUTING_MISSING`.

The two settings and the bindings serve every `/v2` caller, not only this application: let only trusted systems and people create transactions in that ledger.

## Mixed versions during the rollout

Roll the worker first, then the API, and let no MED effectuation (`POST /v1/med/refunds/{idSolDevolucao}/effectuate`) reach the API while it rolls:

- A 1.9.1 API pod that retries an effectuation started on a 1.10.0 pod cancels the block the new pod took for the MED, and the blocked money goes back to the holder. The API rolls with `maxUnavailable: 0`, so pods of both versions serve together.
- A 1.9.1 worker commits a cautelar block taken by a 1.10.0 API whole, and posts neither the excess credit nor the fee.

## Rolling back

> **Warning:** Do not roll the application back below 1.10.0 on your own, with `helm rollback`, with `helm upgrade --version 0.9.7` or by pinning the image tags. Talk to Lerian support first.

1.9.1 does not know states that 1.10.0 writes. It can free money a MED refund holds, post a Pix without asking the Tracer, or refuse every new Pix because it cannot read the stored organization catalog. A safe rollback needs checks in every tenant database, a change in the catalog and MED effectuation stopped. In some states, such as rows posted by flow name, there is no safe rollback. Do not run the `down` migrations by hand.

## Preview changes before upgrading

```bash
helm diff upgrade plugin-br-pix-jd oci://ghcr.io/lerianstudio/plugin-br-pix-jd-helm -n midaz-plugins --version 0.9.8 -f <your-values>.yaml
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

Replace `plugin-br-pix-jd` after `helm upgrade` with your release name if it differs.

1. Move the worker to 1.10.0 and keep the API on 1.9.1. This step also runs the migrations Job, except in a multi-tenant install or with `migrations.enabled=false`. Wait for the worker:

   ```bash
   helm upgrade plugin-br-pix-jd oci://ghcr.io/lerianstudio/plugin-br-pix-jd-helm -n midaz-plugins --version 0.9.8 -f <your-values>.yaml --set api.image.tag=1.9.1 --timeout 15m
   kubectl -n midaz-plugins rollout status deployment/plugin-br-pix-jd-worker
   ```

2. Stop the MED effectuation calls in every system that sends them. Product Console is one of them, and inside the cluster it does not go through your gateway. Wait at least 2 minutes, so a request already in flight ends.
3. Move the API to 1.10.0 with the same command without the pin, and wait for it:

   ```bash
   helm upgrade plugin-br-pix-jd oci://ghcr.io/lerianstudio/plugin-br-pix-jd-helm -n midaz-plugins --version 0.9.8 -f <your-values>.yaml --timeout 15m
   kubectl -n midaz-plugins rollout status deployment/plugin-br-pix-jd-api
   ```

4. Open the MED effectuation calls again.

With `worker.enabled=false`, run step 1 too, without its `rollout status` command: where the chart renders the migrations Job (item 2), it applies the migrations while the API stays on 1.9.1. Then continue at step 2.

With Argo CD, use two commits. The first moves the chart to 0.9.8 and pins `api.image.tag: "1.9.1"` in the values. Push the commit that removes the pin only after Argo CD shows the sync of the first commit as succeeded, its migrations Job included, every worker pod (if you run the worker) is on 1.10.0, and step 2 is done. If that sync failed, fix it first: a ready worker does not prove that the migrations ran. Argo CD applies two commits that land within one poll as one sync.

> **Note:** Always pass `-f`. Helm then drops the stored values: repeat every `--set` and `--set-file` you used at install (signing key, certificate). Keep `--timeout` above `migrations.activeDeadlineSeconds`; the default `5m` is shorter than the Job's `600` seconds.
<!-- {% endraw %} -->
