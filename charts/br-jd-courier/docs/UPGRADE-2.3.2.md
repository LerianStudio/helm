<!-- {% raw %} -->
# Helm Upgrade from v2.3.1 to v2.3.2

## Topics

- **[What changes](#what-changes)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

---

## What changes

Chart 2.3.2 changes one thing: the default image is now `1.3.1`.

| Setting | v2.3.1 | v2.3.2 |
|---------|---------|---------|
| `appVersion` | `1.3.0` | `1.3.1` |
| `jd-courier.image.tag` | `1.3.0` | `1.3.1` |

Image 1.3.1 changes when a common TED (control number in `NumCtrlIF`) that got no answer from JD counts as not sent. JD can answer `ALN01` ("not found") for a TED that it has not registered yet and still settles.

| Your core asks `ConsultaNumCtrlIF` and JD answers `ALN01` | 1.3.0 | 1.3.1 |
|---|---|---|
| less than 15 minutes after the send | closes the send as not delivered | keeps it open |
| 15 minutes after the send, or later | closes the send as not delivered | the same |

Your core still receives each answer of JD unchanged. **An `ALN01` that comes less than 15 minutes after the send is not final. On it, your core must not mark the TED as failed, return the money to the payer or pay again.** Let it ask again after that time, on the same day: that `ALN01` closes the send. If you use the alert for sends without an answer, it can now stay on until your core asks again.

**An `ALN01` that comes on a later day than the send, by the date in Brasília, is no proof either: the query may no longer find an old send.** Image 1.3.1 still closes that send as not delivered and stops its alert, unless 1.2.1 recorded it. Your core must keep the money held and not pay again until someone [checks the send in JD's console](#check-a-send-in-jds-console). If your core releases the money by itself on any `ALN01`, as Lerian's TED engine does, its team must hold the money again at once. Set an alert on the log lines `reconciliation.failed_not_found` and `reconciliation.resolution_announcement_refused`, which the engine writes at that moment. One send can write several: hold its money only once. Take `controlNumber` from the line, read `sentAt` in `GET /v1/send-journal/<controlNumber>`, and act when the send is from an earlier day.

### Check a send in JD's console

Do this for every send that stays open, for every send whose early `ALN01` your core took as final, for every send whose `ALN01` came on a later day, and for every `ALN01` of a [new message code](UPGRADE-2.3.md#new-message-codes). **Trust the console only for a send that is at least 15 minutes old**, a second payment included: it can also miss a send that JD has not registered yet. Until then, nobody pays. When the console does not list a send, that is proof only if the send is from today, by the date in Brasília. The Courier's list gives `sentAt` in UTC, 3 hours ahead: `2026-01-31T02:50:00Z` is 30 January in Brasília. The queries give `sent_at` in the time zone of your database session.

Take what the console shows, final or not, to your core's team **before anyone pays**. The team first says whether the core returned the money to the payer, and whether it already paid again and under which control numbers. Check each of them in the same way. If more than one send of this payment is there, or waits for JD's answer, and was not rejected or cancelled, it may have been paid twice or be about to be: the team stops pending sends until at most one send was paid or can still be paid. Once each has a final result, it recovers every payment but one. **The payer's amount stays held or debited exactly once, whichever send did it, until it is certain that every send of this payment moved no money.** If nothing holds it, the team holds it again. If it is held or debited more than once, the team gives back all but one. Then, by the status of this send:

- **Paid:** nobody pays again. The core's team makes sure that the payer is debited exactly once and the beneficiary is paid exactly once.
- **Pending:** nobody pays again. Look again later.
- **Rejected or cancelled, or sent today and not there:** this send moved no money. Only when every other send of this payment also moved no money, by this same rule, the core's team gives back to the payer what is still held or debited. Only then may the core pay again, with a new debit and a new control number.
- **Not there, and sent before today:** this is no proof, because the console may no longer list an old send. Nobody pays again. Ask JD at once, in a ticket, for the result of this control number, unless `GET /v1/send-journal/<controlId>` answers with `outcome` `NOT_SENT`: then it never left the Courier, and this send moved no money, as in the bullet above. JD's written answer is the status of this send. An `ALN01` to your core's query is not that answer: the query may no longer find an old send either. If JD writes that it never received it, or that it did not send it on and will not, this send moved no money, as in the bullet above.

[Close an open send by hand](UPGRADE-2.3.md#close-an-open-send-by-hand) only when you have a final result. The close is only a record: it stops the alert and tells your core nothing.

### Check the sends closed on an `ALN01` that is no proof

Run this query each time a step sends you here. Run it again after the upgrade, when no `spb-sender` pod of the older image is listed any more, `Terminating` included. It finds the sends closed too early or on a later day, but misses those that JD had accepted: your core's team must list the ones that the core failed on such an `ALN01`. Every image up to 1.3.1 closes a send on a later day, so run it again each day while you use one of them. Run it in the Courier database, or, with `config.MULTI_TENANT_ENABLED: "true"`, in the database of each tenant. Check each send in JD's console as above. These sends are already closed, so record the result outside the Courier.

```sql
SELECT tenant_id, control_id, engine_id, sent_at, resolved_at
  FROM send_journal
 WHERE actual_outcome = 'DID_NOT_REACH_VENDOR'
   AND (resolved_at < sent_at + interval '15 minutes'
        OR (resolved_at AT TIME ZONE 'America/Sao_Paulo')::date > (sent_at AT TIME ZONE 'America/Sao_Paulo')::date)
 ORDER BY resolved_at DESC;
```

### Before you upgrade

There is no migration and no new setting.

- **If you come from image 1.2.1, read [the guide to 2.3.0](UPGRADE-2.3.md) before you upgrade.** Use image `1.3.1` and `--version 2.3.2` where it says `1.3.0` and `--version 2.3.0`.
- **If you already moved from 1.2.1 to 1.3.0, do [step 6 of section 4](UPGRADE-2.3.md#4-after-the-upgrade) of that guide now**, with a token of each tenant, if you did not do it then.
- If your values do not set `jd-courier.image.tag`, this upgrade moves you to image 1.3.1, also from 1.2.1.
- If your values set it, change it to `1.3.1`. A pinned tag keeps the old image without any message.

These commands work once chart 2.3.2 is published.

---

## Preview changes before upgrading

```bash
helm diff upgrade <release> oci://ghcr.io/lerianstudio/br-jd-courier-helm --version 2.3.2 -n <namespace> -f values.yaml
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

---

## Command to upgrade

```bash
helm upgrade <release> oci://ghcr.io/lerianstudio/br-jd-courier-helm --version 2.3.2 -n <namespace> -f values.yaml --timeout 15m
```
<!-- {% endraw %} -->
