<!-- {% raw %} -->
# Helm Upgrade from v2.0.10 to v2.1.0

This guide covers the upgrade from `alloy-lerian` chart version **2.0.10** to **2.1.0**. This minor release counts the export queue of the node agent in bytes, not in batches.

**If you run with `fleetManagement.enabled: false`, restart the node agents right after the upgrade.** Without the restart, an agent can stop accepting telemetry and still look healthy.

---

## Topics

- **[Restart the node agents](#restart-the-node-agents)**
- **[Queue size](#queue-size)**
- **[Batching, full queue and metrics](#batching-full-queue-and-metrics)**
- **[Installs with Fleet Management on](#installs-with-fleet-management-on)**
- **[Migration steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**
- **[Verify](#verify)**
- **[Rollback](#rollback)**

The commands in this guide use the release name `alloy-lerian` and the namespace `monitoring`. These are examples: replace them with the values you used at install time.

To see which case you are in:

```bash
helm get values alloy-lerian -n monitoring
```

Fleet Management is off only if the output shows `enabled: false` under `fleetManagement`. It is on by default. If a GitOps tool applies the chart, read the key in the values of your GitOps source: there may be no Helm release to query.

---

## Restart the node agents

This applies to installs with `fleetManagement.enabled: false`.

The upgrade writes a new node configuration. No pod template changes, so `helm upgrade` restarts no agent pod, unless you change `node.alloy.resources` in the same upgrade. In that case the pods are replaced by the upgrade itself, and you can skip the restart. The `config-reloader` sidecar loads the new file into the running agent.

That load can hang the agent. The OTLP receiver changes, so it stops and waits for the calls in progress. A call in progress waits for the new exporter. The new exporter starts only after the load ends. In a real upgrade, one agent in three hung this way.

A hung agent:

- accepts no telemetry
- stays `Ready`
- logs nothing from the agent itself
- does not recover by itself

Its `config-reloader` container logs `reload request failed ... context deadline exceeded`.

Restart the node DaemonSet right after `helm upgrade`:

```bash
kubectl rollout restart daemonset/alloy-lerian-node -n monitoring
kubectl rollout status daemonset/alloy-lerian-node -n monitoring
```

The DaemonSet is named `<release>-node`. Do not wait for a sign of trouble, because a hung pod looks healthy. If a GitOps tool applies the chart, run the restart right after the sync.

What the restart costs:

- The queue is in memory, not on disk. A restart loses what is waiting in it at that moment. The chart does not set `terminationGracePeriodSeconds`, so each pod has the Kubernetes default of 30 seconds to stop.
- While the pod of a node is replaced, the applications on that node have no agent to send to.
- The pods are replaced one node at a time. A pod that waits for its turn can load the new file and hang until it is replaced.

The singleton does not need a restart. It has no OTLP receiver. Its configuration changes only in comments and in the list of agent metrics that it keeps.

Restart the node agents in the same way after any later upgrade that changes their configuration while Fleet Management is off, such as a new `sizeBytes`.

---

## Queue size

On the node role, `destination.queue.sizeBytes` replaces `destination.queue.size`.

| Key | Unit | 2.0.10 | 2.1.0 |
|-----|------|--------|-------|
| `destination.queue.size` | batches | `1000` | ignored |
| `destination.queue.sizeBytes` | bytes, for each signal | not present | `12582912` (12 MiB) |

An old `size` in your values raises no error. It just has no effect. The smallest `sizeBytes` is `8388608` (8 MiB). The render fails below it.

Who must act:

- **You raised `size` to hold more data:** set `sizeBytes`, or the queue goes back to 12 MiB. There is no direct conversion from batches to bytes. Choose a value with [DIMENSIONAMENTO-FILA.md](DIMENSIONAMENTO-FILA.md) (in Portuguese). Raise the node memory request and limit with it, in `node.alloy.resources`.
- **A node agent handles more than about 50 log lines per second:** choose a `sizeBytes` the same way, even if you never set `size`. Above that rate the new default holds less time of logs than 2.0.10 did (calculated, not measured).
- **All others:** nothing to do.

| `sizeBytes` | Node memory limit |
|-------------|-------------------|
| `12582912` (default) | `512Mi` (default) |
| `25165824` | `768Mi` |
| `50331648` | `1280Mi` |

The singleton queue does not change. It still uses `destination.queue.singletonSize`, counted in requests.

---

## Batching, full queue and metrics

These changes are in the node configuration that the chart renders with Fleet Management off.

**Batching is by bytes.** The separate batch step (200 ms or 512 items) is gone. The exporter batches. A batch leaves when it reaches 512 KiB, or after a wait of up to **5 s for logs and metrics** and **1 s for traces**. A batch is at most 8 MiB. Traces now have their own exporter, `otelcol.exporter.otlphttp.destino_traces`.

**A full queue refuses the call.** The application gets HTTP `503`, or `unavailable` on gRPC. Its SDK tries again for a short time, then drops the data. In 2.0.10, with the default `blockOnOverflow: false`, the application got a success answer and the agent dropped the data. Metrics that the agent scrapes or derives itself are lost when refused.

**HTTP requests have a size limit of 12 MiB.** The limit on port 4318 is equal to `sizeBytes`, up to 20 MiB. A larger request gets `400` (`request body too large`), which the SDK does not retry. The limit counts the body after decompression.

**The node role never blocks.** `destination.queue.blockOnOverflow: true` no longer has an effect on the node role. It still applies to the singleton.

**Three more agent metrics are kept.** They count what a full queue refused:

- `otelcol_exporter_enqueue_failed_metric_points_total`
- `otelcol_exporter_enqueue_failed_log_records_total`
- `otelcol_exporter_enqueue_failed_spans_total`

**Do not upgrade with `--reuse-values`.** It keeps the 2.0.10 defaults. The list of kept metrics stays without the three new ones, and the span metrics cap stays at `20000`. A values file that is a full copy of the 2.0.10 values does the same. Pass a values file with only your own settings. You can also use `--reset-then-reuse-values` (Helm 3.14 or later). If you set your own `collection.selfMetricsAllowlist`, add the three names.

**The span metrics cap is lower.** `spanMetrics.cardinalityLimit` goes from `20000` to `2000` for each pod. It matters only with `spanMetrics.enabled: true`, which is off by default. Combinations past the cap are folded into one series with `otel.metric.overflow="true"`. A flush costs about 1.1 KB for each combination, with all pods of the node added up. What does not fit in `sizeBytes` is lost. Check that the flush fits, also at the default cap: six pods at the cap on one node already pass 12 MiB.

---

## Installs with Fleet Management on

No restart is needed.

- The node ConfigMap does not change. It holds only the logging and Fleet settings.
- The singleton ConfigMap changes: comments, and the three new metric names. The `config-reloader` sidecar loads it. The singleton has no OTLP receiver.
- No pod template changes, so no agent pod restarts.

The node pipeline comes from the configuration published to Fleet Management, not from your chart version. This upgrade does not change it. `destination.queue.sizeBytes`, `destination.retry.maxElapsedTime` and `spanMetrics` in your values do not reach the node agents.

---

## Migration steps

1. With Fleet Management off, and a raised `destination.queue.size` or a busy node ([Queue size](#queue-size)): set `destination.queue.sizeBytes` and the node memory limit before the upgrade.
2. If you upgrade with `--reuse-values`: change to a values file or to `--reset-then-reuse-values`.
3. With Fleet Management off: upgrade, then restart the node agents.

With Fleet Management on, only step 2 applies.

---

## Preview changes before upgrading

```bash
helm diff upgrade alloy-lerian oci://ghcr.io/lerianstudio/alloy-lerian-helm --version 2.1.0 -n monitoring -f values.yaml
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

---

## Command to upgrade

```bash
helm upgrade alloy-lerian oci://ghcr.io/lerianstudio/alloy-lerian-helm --version 2.1.0 -n monitoring -f values.yaml
```

With Fleet Management off, run this right after it:

```bash
kubectl rollout restart daemonset/alloy-lerian-node -n monitoring
kubectl rollout status daemonset/alloy-lerian-node -n monitoring
```

---

## Verify

```bash
kubectl get pods -n monitoring -l app.kubernetes.io/instance=alloy-lerian
```

The pods must be `Running`, and telemetry must keep arriving at the destination. `Ready` alone does not prove that an agent accepts telemetry.

With Fleet Management off, check every node pod. Each one must answer on `/metrics`, port 12345, and show the new queue capacity:

```bash
for pod in $(kubectl get pods -n monitoring -l app.kubernetes.io/instance=alloy-lerian,app.kubernetes.io/name=node -o name); do
  echo "== $pod"
  kubectl port-forward -n monitoring "$pod" 12345:12345 >/dev/null &
  pf=$!
  sleep 5
  curl -s -m 10 http://localhost:12345/metrics | grep '^otelcol_exporter_queue_capacity'
  kill "$pf"
done
```

Each pod must print six lines that end in `1.2582912e+07`. If you set `sizeBytes`, the lines show your value. A pod that prints nothing, or still shows `1000`, did not load the new configuration. Run the check again for a pod that prints nothing, because the port-forward can fail. If the result is the same, delete the pod with `kubectl delete -n monitoring <pod>`, then check again.

---

## Rollback

A rollback also loads a configuration into the running agents. With Fleet Management off, restart the node agents right after it.

```bash
helm history alloy-lerian -n monitoring
helm rollback alloy-lerian <revision> -n monitoring
kubectl rollout restart daemonset/alloy-lerian-node -n monitoring
kubectl rollout status daemonset/alloy-lerian-node -n monitoring
```

With a GitOps tool, set the chart version back in your GitOps source and sync instead of `helm rollback`.

Use the revision that ran 2.0.10. Then run the check in [Verify](#verify). On 2.0.10 each pod prints three lines, and the capacity is `1000`, or the `destination.queue.size` you had set.
<!-- {% endraw %} -->
