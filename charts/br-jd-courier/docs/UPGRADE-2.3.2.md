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

Your core still receives each answer of JD unchanged. **It must not pay again on an `ALN01` that comes less than 15 minutes after the send.** Let it ask again after that time: that `ALN01` closes the send. If it does not ask again, wait until 15 minutes after the send, look for it in JD's console and [close it by hand](UPGRADE-2.3.md#close-an-open-send-by-hand). JD's console can also miss a TED that JD has not registered yet.

If you use the alert for sends without an answer, expect to see it more often: it can now start 15 minutes after the send and stay until your core asks again.

An older image can have closed some sends too early. This query, run in the Courier database, lists them. Look for each one in JD's console. If JD has it, ask your core's team whether it was paid again:

```sql
SELECT tenant_id, control_id, engine_id, sent_at
  FROM send_journal
 WHERE actual_outcome = 'DID_NOT_REACH_VENDOR'
   AND resolved_at < sent_at + interval '15 minutes';
```

There is no migration and no new setting.

- **If you come from image 1.2.1, read [the guide to 2.3.0](UPGRADE-2.3.md) before you upgrade.** Use image `1.3.1` and `--version 2.3.2` where it says `1.3.0` and `--version 2.3.0`.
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
