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

The application version has been bumped from **1.9.1** to **1.10.0** across all components:

| Component | v0.9.7 | v0.9.8 |
|-----------|---------|---------|
| API (`appVersion`) | 1.9.1 | 1.10.0 |
| API (`api.image.tag`) | 1.9.1 | 1.10.0 |
| Worker (`worker.image.tag`) | 1.9.1 | 1.10.0 |
| Migrations (`migrations.image.tag`) | 1.9.1 | 1.10.0 |

If you pin image tags in your values file, set the three to `1.10.0`. The upgrade command below holds the API back on its own for the first step.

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

1. **Allow the debt settlement skip in the ledger.** Turn on `settings.overrides.allowDebtSettlementSkip` in every Midaz ledger at `v4.8.0-beta.50` or later that receives a Pix blocked by the cautelar rule. Without it, the ledger refuses the credit and the block with `422 0490`, and nothing is posted.
2. **Apply migrations `000098` to `000115`.** 1.10.0 reads columns they add: while a database lacks them, its transaction and MED refund reads fail with SQLSTATE 42703. Who runs them depends on the install:

   | Install | Runs the migrations | When |
   |---------|---------------------|------|
   | External PostgreSQL (default) | Job `plugin-br-pix-jd-migrations`, `pre-upgrade` hook | in step 1 of the upgrade, before any pod rolls out |
   | Bundled PostgreSQL (`postgresql.enabled=true`) | the same Job, `post-upgrade` hook | in step 1 of the upgrade, after the worker rolls out: the worker logs errors until the Job finishes |
   | Multi-tenant (`MULTI_TENANT_ENABLED=true`) | the Tenant Manager, in each tenant database | the chart renders no Job: confirm that every tenant database is at `000115` before step 1 |

3. **Check `api.configmap.TRUSTED_PROXIES` if your values file already sets it.** The value starts to apply on this upgrade. It must cover the proxies and load balancers in front of the API and the network Product Console calls it from, and no wider range. With an IP allowlist active, a call from Product Console answers `403` when the value does not cover its network.
4. **If your organization or a partner keeps an IP allowlist, set the three values.** They are `api.configmap.TRUSTED_PROXIES` here, `auth.configmap.TRUSTED_PROXIES` in the Access Manager chart, and `TRUSTED_PROXIES` in Product Console. The list is not checked on calls to this API while its own value is unset, or while every entry of it is dropped. The [chart README](../README.md#optional-values) describes the three.

## Mixed versions during the rollout

Roll the worker first, then the API, and let no MED effectuation (`POST /v1/med/refunds/{idSolDevolucao}/effectuate`) reach the API while it rolls:

- A 1.9.1 API pod that retries an effectuation started on a 1.10.0 pod cancels the block the new pod took for the MED, and the blocked money goes back to the holder. The API rolls with `maxUnavailable: 0`, so pods of both versions serve together.
- A 1.9.1 worker commits a cautelar block taken by a 1.10.0 API whole, and posts neither the excess credit nor the fee.

## Rolling back

> **Warning:** Do not run 1.9.1 again in either case:
>
> - an institution already posts to the ledger by flow name (`posting.name_mode_organizations`). 1.9.1 would post those rows without asking the Tracer.
> - a MED refund that is not finished exists for a Pix that has, or had, a cautelar block. 1.9.1 can cancel the block and free the money to the holder. Stop the effectuation calls, wait at least 2 minutes and let those refunds finish first.

Then roll the API back first and the worker after it. The chart runs `migrate up` only: 1.9.1 runs on the 1.10.0 schema after `helm rollback`, while `helm upgrade --version 0.9.7` fails in the migrations Job. Do not run the `down` files by hand. Talk to Lerian support before you roll back a production install.

## Preview changes before upgrading

```bash
helm diff upgrade plugin-br-pix-jd oci://ghcr.io/lerianstudio/plugin-br-pix-jd-helm -n midaz-plugins --version 0.9.8 -f <your-values>.yaml
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

## Command to upgrade

1. With `worker.enabled=true`, move the worker to 1.10.0 and keep the API on 1.9.1. This step also runs the migrations Job. Wait for the worker:

   ```bash
   helm upgrade plugin-br-pix-jd oci://ghcr.io/lerianstudio/plugin-br-pix-jd-helm -n midaz-plugins --version 0.9.8 -f <your-values>.yaml --set api.image.tag=1.9.1 --timeout 15m
   kubectl -n midaz-plugins rollout status deployment/plugin-br-pix-jd-worker
   ```

2. Stop the MED effectuation calls before they reach the API, at your gateway or in the systems that send them. Wait at least 2 minutes, so a request already in flight ends.
3. Move the API to 1.10.0 with the same command without the pin, and wait for it:

   ```bash
   helm upgrade plugin-br-pix-jd oci://ghcr.io/lerianstudio/plugin-br-pix-jd-helm -n midaz-plugins --version 0.9.8 -f <your-values>.yaml --timeout 15m
   kubectl -n midaz-plugins rollout status deployment/plugin-br-pix-jd-api
   ```

4. Open the MED effectuation calls again.

With `worker.enabled=false`, start at step 2.

With Argo CD, use two commits: first pin `api.image.tag: "1.9.1"` in the values. After the worker finished and step 2 is done, push the commit that removes the pin. Argo CD applies two commits that land within one poll as one sync.

> **Note:** Without `-f`, Helm reuses the stored values, so a corrected `TRUSTED_PROXIES` or tag never lands. With `-f`, Helm drops the stored values: repeat every `--set` and `--set-file` you used at install (signing key, certificate). Keep `--timeout` above `migrations.activeDeadlineSeconds`; the default `5m` is shorter than the Job's `600` seconds.
<!-- {% endraw %} -->
