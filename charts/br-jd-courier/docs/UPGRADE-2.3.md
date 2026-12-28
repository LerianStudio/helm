<!-- {% raw %} -->
# Helm Upgrade from v2.2.3 to v2.3.0

## Topics

- **[What chart 2.3.0 changes](#1-what-chart-230-changes)**
- **[Before you move to image 1.3.0](#2-before-you-move-to-image-130)**
- **[Upgrade](#3-upgrade)**
- **[After the upgrade](#4-after-the-upgrade)**
- **[If the migration stops halfway](#5-if-the-migration-stops-halfway)**
- **[Return to 1.2.1](#6-return-to-121)**

Set these once in each terminal. Every command below uses them.

```bash
NS=<namespace>
RELEASE=<release>
FULL=<fullname>
SECRET=<secret>
TOKEN=<token>
```

- `FULL`: a Deployment name without the role. List them with `kubectl -n "$NS" get deploy`.
- `SECRET`: `secrets.existingSecret`, or the same value as `FULL`.
- `TOKEN`: an Access Manager token of a person with the Courier admin role.

The commands assume the default ports. `values.yaml` is the values file of your release.

**This guide is for single-tenant installs with `migrations.enabled: true`, the default.** With `false` no Job runs: apply migrations 43 to 47 before you change the image tag. Without them 1.3.0 answers `503` to every SPB send and reads nothing from JD, while its pods read Ready. For a multi-tenant install, ask Lerian for the procedure before you change the image tag.

---

## 1. What chart 2.3.0 changes

The port of the health probes now follows the image tag.

| Image | Liveness and readiness probes |
|---|---|
| up to 1.2.x | port 8080 |
| 1.3.0 and later | port 8099 |

- The default image stays `1.2.1`. If you move only the chart, no pod restarts. The migration Job runs and changes nothing.
- A tag that is not a version (for example your own mirror tag) counts as 1.3.0 or later. Do not run 1.2.1 under such a tag.
- `config.HEALTH_PORT` now stops the render. Remove it: the chart sets the port.

**Never run image 1.3.0 on chart 2.2.3 or older.** `spb-sender`, `pix-ingress` and `admin` never become Ready, and the old pods stay. `spb-consumer` is replaced, and nothing restarts it if its reading from JD dies. The database is already migrated.

---

## 2. Before you move to image 1.3.0

Do each step before the upgrade window.

1. **Set the image tag.** Set `jd-courier.image.tag: "1.3.0"` in your values. Add the key if it is not there. A pinned `1.2.1` keeps the old application without any message, also on a later chart. Always pass your values file with `-f`: `--reuse-values` keeps the old tag. Image `1.3.0` must be published before you start.
2. **Check the licence.** Ask Lerian to confirm that your key was issued for product `br-jd-courier` in Lerian's production licence environment and is not expired. This applies to a test install too. Every pod start needs an answer from `license.lerian.io` on port 443, without TLS inspection. 1.2.1 served up to 6 hours without that answer; 1.3.0 serves nothing. The node clock must not be more than 5 minutes behind. Check now: the migration runs before any pod checks the licence.
3. **Ask JD for permission.** The JD user in `JD_USER_CODE` needs permission for each [new message code](#new-message-codes) you will send. Without it JD answers `ACE12` and that control number is used up. After JD grants the permission, send the message again under a new control number.
4. **Clean the configuration and the Secret.**
   - Remove `SHUTDOWN_TIMEOUT` from both. The chart refuses it under `config` with image 1.3.0. In the Secret, a value below 90 seconds stops the `spb-consumer` from starting, so nothing reads JD, while the other roles read Ready.
   - Keep `ORGANIZATION_IDS` exactly as Lerian issued it. 1.3.0 ignores it, but 1.2.1 does not start without it.
   - Set `config.AWS_REGION` to the region of your engine credentials if it is empty. 1.3.0 reads `AWS_DEFAULT_REGION` and the AWS config profile before it falls back to `us-east-1`.
   - `POSTGRES_PORT` and `POSTGRES_SSLMODE` (and the replica keys) must hold one value, with no space or line break after it.

   ```bash
   kubectl -n "$NS" get configmap "$FULL" -o yaml
   kubectl -n "$NS" describe secret "$SECRET"
   ```

   `describe` prints the key names, not the values.

   **If Lerian replaces your licence key**, leave the old key in this Secret: 1.2.1 can refuse the new one. Copy the Secret after the changes above, put the new key in the copy, and set `secrets.existingSecret` to the copy together with the new image tag. Until you rule out a return to 1.2.1, make every other Secret change in both, and ask Lerian to keep the old key active.

5. **Check the SPB channel on 1.2.1.** Open the admin port in a second terminal, then list the channels. The `spb` channel must show `ACTIVE`. If it does not, and your core receives SPB messages through the Courier, stop and call Lerian: 1.3.0 would stop reading that queue.

   ```bash
   kubectl -n "$NS" port-forward deploy/"$FULL"-admin 8080:8080
   ```

   ```bash
   curl -s -H "Authorization: Bearer $TOKEN" http://localhost:8080/v1/channels
   ```

6. **Bring the open sends to zero.** Your core asks `ConsultaNumCtrlIF` for each send of today on this list. `sentFrom` is the start of today in Brasília, 03:00 UTC, and `sentTo` is the UTC time of 15 minutes ago, for example `2026-01-31T03:00:00Z` and `2026-01-31T12:00:00Z`. **Do not ask about a newer send: JD can answer `ALN01` ("not found") for a TED that it has not registered yet and still settles.**

   ```bash
   curl -s -H "Authorization: Bearer $TOKEN" 'http://localhost:8080/v1/send-journal?open=true&limit=200&sentFrom=<start>&sentTo=<time>'
   ```

   Then list the older sends: leave out `sentFrom`, and set `sentTo` to the start of today. **An `ALN01` that comes on a later day than the send is no proof, because the query may no longer find an old send.** 1.2.1 still closes the send on it. If your core releases the money by itself on any `ALN01`, as Lerian's TED engine does, its team must hold the money again at once: set [the alert](UPGRADE-2.3.2.md#what-changes), and run [this query](UPGRADE-2.3.2.md#check-the-sends-closed-on-an-aln01-that-is-no-proof) now to find these sends. [Check each older send in JD's console](UPGRADE-2.3.2.md#check-a-send-in-jds-console). In both lists, one call shows the newest 200, and `&page=2` shows the next ones.

   After the upgrade, `ALN01` no longer settles a send recorded by 1.2.1. For a send that stays open, [check it in JD's console](UPGRADE-2.3.2.md#check-a-send-in-jds-console) and [close it by hand](#close-an-open-send-by-hand) once its result is final. A send still pending at JD, or waiting for JD's answer, does not stop the upgrade. Write it down: [step 6 of section 4](#4-after-the-upgrade) checks it again.

7. **Plan the database window.** Choose a time of low traffic. Run no `pg_dump` and no long query from the start of the upgrade until the migration Job ends: they block migrations 43 to 47.
8. **Open the health port.** If you use a NetworkPolicy, allow the node to reach the pods on 8099. No Ingress, Service or load balancer needs it. An ALB health check stays `/health` on 8080.
9. **Update your monitors.**
   - `/readyz` moves to port 8099. Port 8080 answers it with `404`. `/metrics` is new, on 8099, and serves only `health_check_status` and `health_ready`. That port has no authentication.
   - `jdc_license_state` still leaves over OTLP, not on `/metrics`, and changes meaning: `0` valid, `1` waiting for the licence and serving nothing, `2` revoked. Value `3` no longer exists. Also alert on pod restarts.
   - `jdc_readyz_check_duration_milliseconds` and `jdc_selfprobe_up` no longer exist.
   - A database outage after boot no longer makes a pod NotReady. Alert on `health_check_status{check="postgres",status="down"} == 1`.

---

## 3. Upgrade

Preview the change (needs the [helm-diff plugin](https://github.com/databus23/helm-diff)):

```bash
helm diff upgrade "$RELEASE" oci://ghcr.io/lerianstudio/br-jd-courier-helm --version 2.3.0 -n "$NS" -f values.yaml
```

> **Do not delete the migration Job, and do not start a second `helm upgrade` while it runs.** Deleting the Job can roll out 1.3.0 on a database that is not migrated.

**During the rollout, send none of the [new message codes](#new-message-codes).** Wait until no 1.2.1 pod of `spb-sender` or `spb-consumer` is listed, `Terminating` included. Common TEDs (control number in `NumCtrlIF`) may continue.

```bash
helm upgrade "$RELEASE" oci://ghcr.io/lerianstudio/br-jd-courier-helm --version 2.3.0 -n "$NS" -f values.yaml --timeout 15m
```

What happens:

1. The migration Job runs first.
2. `spb-consumer` stops before the new one starts. Messages wait in JD's queue.
3. `spb-sender` runs both versions for a while. Some connections from your core can be refused; nothing is sent on those.

Watch the pods. This lists the image of each one and shows which are being deleted:

```bash
kubectl -n "$NS" get pods -l app.kubernetes.io/instance="$RELEASE" \
  -o custom-columns='NAME:.metadata.name,READY:.status.containerStatuses[0].ready,IMAGE:.spec.containers[0].image,DELETING:.metadata.deletionTimestamp'
```

If a new pod stays not Ready or restarts, read its log with `kubectl -n "$NS" logs <pod>`, and its `/readyz` through `kubectl -n "$NS" port-forward pod/<pod> 8099:8099` ([step 2 below](#4-after-the-upgrade)). The usual causes are the licence, the database and a refused configuration value. The old `spb-consumer` is already gone, so nothing reads JD until this is fixed or you [roll back](#if-you-use-helm-rollback-instead).

---

## 4. After the upgrade

1. **Check the four roles.** This must print `successfully rolled out` once for each role. If it stays on `Waiting` for three minutes, the rollout is stuck. `kubectl get deploy` is no proof: it also counts the old pods.

   ```bash
   kubectl -n "$NS" rollout status deploy -l app.kubernetes.io/instance="$RELEASE" --timeout=3m
   ```

2. **Check the permissions.** Open the health port in a second terminal, then read `/readyz`.

   ```bash
   kubectl -n "$NS" port-forward deploy/"$FULL"-admin 8099:8099
   ```

   ```bash
   curl -s http://localhost:8099/readyz
   ```

   `permission_declaration` must read `"status":"up"`. `degraded` means the Access Manager has not accepted the new permissions, and the pods are Ready anyway. `config.IDP_DECLARATION_ENABLED` must be `true`. If it stays `degraded`, check `IDP_HOST` and the pod log. After an `ERROR` line about the token or the declaration, fix the cause and run `kubectl -n "$NS" rollout restart deploy/"$FULL"-admin`.

3. **Check the SPB channel.** Open the admin port on 8080 again. In the `spb` item of `GET /v1/channels`, `state.lease.held` must be `true` and `state.lease.state` must not be `halted_ambiguous`. The new consumer can need one minute to take the lease. If it is still wrong after that, nothing reads JD's queue: call Lerian. If it is halted, ask JD what it delivered after `state.lease.lastProgressAt` before anyone lifts the halt: a message may be lost.

   ```bash
   curl -s -H "Authorization: Bearer $TOKEN" http://localhost:8080/v1/channels
   ```

4. **Look for sends marked as not delivered during the swap.** Run this in the Courier database after the last 1.2.1 `spb-sender` pod is gone:

   ```sql
   SELECT tenant_id, control_id, control_field, engine_id, sent_at
     FROM send_journal
    WHERE actual_outcome = 'DID_NOT_REACH_VENDOR'
      AND control_field <> 'NumCtrlIF';
   ```

   [Check each row in JD's console](UPGRADE-2.3.2.md#check-a-send-in-jds-console). These sends are already closed, so record the result outside the Courier.

5. **Only now send the new message codes.**
6. **Look again at the sends that 1.2.1 left open.** `ALN01` never closes a send that 1.2.1 recorded, so a send that JD does not find stays open until someone checks it. 1.2.1 can also have closed a send on an `ALN01` that is no proof, and image 1.3.0 still does: when the last 1.2.1 `spb-sender` pod is gone, run [this query](UPGRADE-2.3.2.md#check-the-sends-closed-on-an-aln01-that-is-no-proof) and check each send that it returns. Run it again each day while you use 1.3.0 or 1.3.1. Then wait until 15 minutes after the last 1.2.1 `spb-sender` pod is gone. List the open sends, with `sentTo` set to the UTC time of 15 minutes ago. [Check each one in JD's console](UPGRADE-2.3.2.md#check-a-send-in-jds-console), tell your core's team the result, and [close it by hand](#close-an-open-send-by-hand) once the result is final. Look at the ones still open again later, until the list is empty. Check also the sends that you wrote down in [step 6 of section 2](#2-before-you-move-to-image-130). One call shows the newest 200, and `&page=2` shows the next ones.

   ```bash
   curl -s -H "Authorization: Bearer $TOKEN" 'http://localhost:8080/v1/send-journal?open=true&limit=200&sentTo=<time>'
   ```

### New message codes

| Moves money | Query |
|---|---|
| `SLB0002`, `SLB0007`, `SME0002`, `LPI0004` | `STR0012`, `STR0013`, `STR0014`, `SLB0006` |

The table is not complete. 1.3.0 decides by the field, not by the code: it now also accepts messages with the control number in `NumCtrlIF_LDL`, `NumCtrlIEME`, `NumCtrlPSPI` or `NumCtrlPart`. Others move money too, for example `LPI0002`, `LPI0003`, `LDL0006` and some `TES` messages. In this guide, "new message codes" means all of them.

**`ALN01` for any of them is no proof that the message was not sent. Nobody returns the money or pays again before [checking JD's console](UPGRADE-2.3.2.md#check-a-send-in-jds-console).** Agree this with your core's team before the first send.

### New admin actions

A person with role `admin` can close and release retained messages. So can every machine credential of yours, which holds that role by default, unless it is registered as the credential of a core. Both answer `403` until the Access Manager accepts the new permissions.

| Action | Treats | What it does |
|---|---|---|
| Close | SPB and Pix messages retained `CLASSIFICATION_FAILED` | records the message and stops its alert; nobody receives it |
| Release | SPB messages retained `ACCOUNT_UNASSIGNED` | hands the message to the core you name (`engineId`, listed by `GET /v1/engines`) |

Neither action credits anybody by itself.

- **Before a release, confirm that nobody has already credited or returned the money by hand: the core will do it again.** The core you name receives the message on its next `RecebeMensagem` and decides to credit or return it. Confirm the result in that core.
- **If someone has already moved the money, call Lerian. Do not release the message and do not assign its account.** The message also goes to a core by itself as soon as that core claims the account. Tell every core's team now. Until Lerian answers:
  - Every core's team stops claiming this account, and stops its automatic claim of accounts. Lerian's TED and Pix engines claim every account of their CRM when `COURIER_ACCOUNT_CLAIMS_ENABLED` is `"true"`: turn it off at once and restart the engine. This stops the claims of every tenant that the engine serves.
  - **While a core does not claim its accounts, TED credits to those with no owner wait, but the Courier refuses every Pix to them with `AC03` (account not found).** So assign them by hand, for every tenant and every participant (ISPB), on the Courier that it uses and with a token of that tenant:
    1. **An assignment delivers every message retained for that account.** Before each one, read every page of `GET /v1/retained?reason=ACCOUNT_UNASSIGNED&limit=200`. `unassignedKey` shows `<branch>:<account>` without leading zeros, dots or dashes, and without the branch for a payment account: branch `0001`, account `00123-4` is `1:1234`. Leave out each account that it shows, until you confirm that nobody has already credited or returned the money of any of its messages.
    2. Assign each other open account that has no owner to the core that holds it. `GET /v1/ownership/assignments?keyKind=ACCOUNT&limit=200` lists the accounts that have an owner, and `&page=2` shows the next ones. The command is below. Leave `branch` out for a payment account.
    3. Do the same for each new account as soon as it is opened.
  - Do not block or close the account of the message in the core: Lerian's TED engine then returns the TED by itself, and a return that has left cannot be undone.
- **Before a close, look for the message at JD. If it is a credit, make sure it was credited or returned outside the Courier first.** A closed message cannot be reopened. For Pix, also confirm that no engine credited it.

Keep each answer: no API shows it later.

```bash
curl -s -H "Authorization: Bearer $TOKEN" 'http://localhost:8080/v1/retained?reason=CLASSIFICATION_FAILED&limit=200'
curl -s -H "Authorization: Bearer $TOKEN" 'http://localhost:8080/v1/retained?reason=ACCOUNT_UNASSIGNED&limit=200'
```

```bash
curl -s -X POST -H "Authorization: Bearer $TOKEN" -H "X-Idempotency: <new-unique-key>" -H "Content-Type: application/json" \
  -d '{"note":"<10 to 500 characters>"}' "http://localhost:8080/v1/retained/<messageId>/close"
curl -s -X POST -H "Authorization: Bearer $TOKEN" -H "X-Idempotency: <new-unique-key>" -H "Content-Type: application/json" \
  -d '{"engineId":"<engine>","note":"<10 to 500 characters>"}' "http://localhost:8080/v1/retained/<messageId>/release"
curl -s -X POST -H "Authorization: Bearer $TOKEN" -H "X-Idempotency: <new-unique-key>" -H "Content-Type: application/json" \
  -d '{"keyKind":"ACCOUNT","branch":"<branch>","account":"<account>","engineId":"<engine>"}' "http://localhost:8080/v1/ownership/assignments"
```

After a `4xx` answer, fix the cause and use a new `X-Idempotency` key.

---

## 5. If the migration stops halfway

`helm upgrade` fails with `pre-upgrade hooks failed`, and the 1.2.1 pods keep running. If a change was interrupted, later attempts print `error: Dirty database version N. Fix and force version.`

1. Read **all** pods of the Job. Only the first one has the real error. If no pod is listed, the Job used its 10 minutes: usually a dump blocked it, or its image could not be pulled.

   ```bash
   kubectl -n "$NS" logs -l app.kubernetes.io/instance="$RELEASE",app.kubernetes.io/component=migrate --prefix --tail=-1
   ```

2. End the dump or the query that blocked it.
3. If a log shows `Dirty database version N`, run the [manual migration Job](#manual-migration-job) with `"force", "<N-1>"`: one less than the number in the message. **Never force `N`.** It marks a change as applied that was not. If no log shows that message, skip this step.
4. Run the `helm upgrade` command again. If it stops with that message, go back to step 1.

### Manual migration Job

The image has no shell, so run `/migrate` as a Job. Save this as `courier-migrate.yaml`. Put the name of your Secret in place of `<secret>`. After that, change only the last items of `args`. Use your own image repository, pull secrets and node scheduling if your values set them.

```yaml
apiVersion: batch/v1
kind: Job
metadata:
  name: courier-migrate-manual
spec:
  backoffLimit: 0
  template:
    spec:
      restartPolicy: Never
      automountServiceAccountToken: false
      securityContext:
        runAsNonRoot: true
        runAsUser: 65532
        runAsGroup: 65532
        seccompProfile:
          type: RuntimeDefault
      containers:
        - name: migrate
          image: ghcr.io/lerianstudio/br-jd-courier:1.3.0
          command: ["/migrate"]
          args: ["-path", "/migrations", "-database", "$(DATABASE_URL)", "version"]
          env:
            - name: DATABASE_URL
              valueFrom:
                secretKeyRef:
                  name: <secret>
                  key: DATABASE_URL
          securityContext:
            allowPrivilegeEscalation: false
            readOnlyRootFilesystem: true
            capabilities:
              drop: ["ALL"]
```

Run it. The third command must print `condition met`. If it times out, the Job failed or still waits: read the log. If the log is empty, another database session (a dump or an earlier migration) blocks it. Find that session in `pg_stat_activity`, end it, and run only the last two commands again.

```bash
kubectl -n "$NS" delete job courier-migrate-manual --ignore-not-found
kubectl -n "$NS" apply -f courier-migrate.yaml
kubectl -n "$NS" wait --for=condition=complete job/courier-migrate-manual --timeout=2m
kubectl -n "$NS" logs job/courier-migrate-manual
```

---

## 6. Return to 1.2.1

**This stops SPB in both directions, common TEDs included. Plan a window and stop sends from your core.** Keep the admin running until the Helm step. The calls below use the admin port on 8080, opened as in [step 5 of section 2](#2-before-you-move-to-image-130).

1. Stop sending the [new message codes](#new-message-codes). Wait for their returns: 1.2.1 cannot match them to the sender. Wait until 15 minutes after the last send, then let your core query its open sends ([step 6 of section 2](#2-before-you-move-to-image-130)): after step 3 nothing answers it. Close none by hand here: step 5 does that, and tells the core's team.
2. 1.2.1 cannot [close or release](#new-admin-actions) retained messages. Finish only the ones you have already checked. The others stay retained, with their alert, and nothing is lost.
3. Stop the two SPB roles and wait for the pods to go. Messages wait in JD's queue.

   ```bash
   kubectl -n "$NS" scale deploy/"$FULL"-spb-consumer deploy/"$FULL"-spb-sender --replicas=0
   kubectl -n "$NS" wait --for=delete pod -l "app.kubernetes.io/instance=$RELEASE,app.kubernetes.io/component in (spb-consumer,spb-sender)" --timeout=150s
   ```

4. Save the sends of the new codes. If the channel is halted, also save `state`, `haltReason`, `haltedAt`, `haltCause` and `haltHttpStatus` from `state.lease` of the `spb` item in `GET /v1/channels`. The next database step erases both.

   ```sql
   SELECT tenant_id, control_id, control_field, engine_id, sent_at, outcome, actual_outcome
     FROM send_journal
    WHERE control_field <> 'NumCtrlIF';
   ```

5. List the open sends. [Check each one in JD's console](UPGRADE-2.3.2.md#check-a-send-in-jds-console) and [close it by hand](#close-an-open-send-by-hand). Repeat until every page shows only sends still pending at JD or waiting for JD's answer: one call shows the newest 200, and `&page=2` shows the next ones. Write those down and continue. **Tell your core's team which sends JD paid, still has pending or has not yet answered for: the core must not pay them again or return their money, whatever `ALN01` says.** If the core returns the money by itself, as Lerian's TED engine does, the team must hold it again at once: it watches [the log lines of the alert](UPGRADE-2.3.2.md#what-changes) for each of these sends, whatever its date. 1.2.1 marks a send as not delivered on any `ALN01`, even after a close by hand.

   ```bash
   curl -s -H "Authorization: Bearer $TOKEN" 'http://localhost:8080/v1/send-journal?open=true&limit=200'
   ```

6. Take the database back. With `migrations.enabled: false`, skip this step: 1.2.1 works on version 47. Run the [manual migration Job](#manual-migration-job) with `"goto", "42"` and the 1.3.0 image. Then run it with `"version"`: it must print `42` without `dirty`. If it prints `N (dirty)`, run `"force", "<N+1>"` and then `goto` again. If it prints another number without `dirty`, run `goto` again.
7. Set `jd-courier.image.tag: "1.2.1"` in your values. If you changed the Secret for a new licence key, set `secrets.existingSecret` back to the old one: 1.2.1 does not start with a key it refuses. Keep `ORGANIZATION_IDS` present and exactly as Lerian issued it. Upgrade on the same chart:

   ```bash
   helm upgrade "$RELEASE" oci://ghcr.io/lerianstudio/br-jd-courier-helm --version 2.3.0 -n "$NS" -f values.yaml --timeout 15m
   ```

8. Check the four roles and the SPB channel as in steps 1 and 3 of [section 4](#4-after-the-upgrade). Then let your core send again. Check the sends that you wrote down again, until each one has a final result. Run [this query](UPGRADE-2.3.2.md#check-the-sends-closed-on-an-aln01-that-is-no-proof) each day while 1.2.1 runs.

If you upgrade to 1.3.0 again later, use the list you saved in step 4 for these old sends: the database no longer knows them.

### Close an open send by hand

The close is only a record. It takes the send off the open list and its alert, so [check it in JD's console](UPGRADE-2.3.2.md#check-a-send-in-jds-console) first and close it only when its result is final.

```bash
curl -s -X POST -H "Authorization: Bearer $TOKEN" -H "X-Idempotency: <new-unique-key>" -H "Content-Type: application/json" \
  -d '{"evidenceReference":"<1 to 512 characters>","note":"<10 to 500 characters>"}' \
  "http://localhost:8080/v1/send-journal/<controlId>/resolve"
```

### If you use `helm rollback` instead

`helm rollback` runs no migration Job. 1.2.1 works on the new database schema (version 47), so no data is lost.

**If 1.3.0 sent no [new message code](#new-message-codes), skip steps 1 to 7: you do not have to stop SPB.** This is certain if no 1.3.0 `spb-sender` pod ever became Ready. It is also certain if your core has stopped sending these codes and the query in step 4 then returns no row. In any other case do steps 1 to 5 first. After the rollback, do step 8.

The rollback brings back the old Secret name, not the old Secret content. **If the old licence key is no longer in that Secret, put it back before the rollback:** 1.2.1 does not start with a key it refuses.

`helm history` can show `1.2.1` for a revision that ran image 1.3.0. Check the image before you use a revision:

```bash
helm get manifest "$RELEASE" -n "$NS" --revision <revision> | grep 'image:'
helm rollback "$RELEASE" <revision> -n "$NS"
```

Set `jd-courier.image.tag: "1.2.1"`, and the old `secrets.existingSecret` if you changed it, in your values now, or the next `helm upgrade` installs 1.3.0 again. With `1.2.1`, that upgrade fails in the Job with `no migration found for version 47` until you do [step 6](#6-return-to-121). The 1.2.1 pods can keep running during that step.
<!-- {% endraw %} -->
