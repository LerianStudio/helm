<!-- {% raw %} -->
# Helm Upgrade from v2.0.10 to v2.1.0

This guide covers the upgrade from `alloy-lerian` chart version **2.0.10** to **2.1.0**. This minor release replaces the batch-counted exporter queue with a byte-counted queue, removes the batching processor, adds queue refusal metrics, and adjusts span metrics defaults to prevent queue overflow.

---

## Topics

- **[Features](#features)**
  - [1. Byte-Counted Exporter Queue](#1-byte-counted-exporter-queue)
  - [2. Queue Refusal Metrics](#2-queue-refusal-metrics)
  - [3. Batching Processor Removed](#3-batching-processor-removed)
  - [4. Span Metrics Cardinality Limit Reduced](#4-span-metrics-cardinality-limit-reduced)
  - [5. HTTP Request Body Size Limit](#5-http-request-body-size-limit)
  - [6. Separate Trace Exporter](#6-separate-trace-exporter)
- **[Breaking Changes](#breaking-changes)**
  - [Queue Size Configuration](#queue-size-configuration)
- **[Configuration Reference](#configuration-reference)**
- **[Migration Steps](#migration-steps)**
- **[Preview changes before upgrading](#preview-changes-before-upgrading)**
- **[Command to upgrade](#command-to-upgrade)**

---

## Features

### 1. Byte-Counted Exporter Queue

The exporter queue now counts size in **bytes** instead of batches. This provides predictable memory usage and prevents queue overflow when span metrics flush large cardinality.

| Setting | v2.0.10 | v2.1.0 |
|---------|---------|--------|
| `destination.queue.size` | 1000 (batches) | **Removed** |
| `destination.queue.sizeBytes` | Not present | **12582912 (12 MiB)** |

**What changed:**

The queue sizing mechanism changed from counting batches (whose size varies) to counting bytes (predictable). The new default is 12 MiB per signal (metrics, logs, traces), which is the minimum safe size to hold the largest possible batch (8 MiB).

**Before (v2.0.10):**

```yaml
destination:
  queue:
    size: 1000
    consumers: 10
```

**After (v2.1.0):**

```yaml
destination:
  queue:
    # Node role, in BYTES per signal (12 MiB), minimum 8388608 (docs/DIMENSIONAMENTO-FILA.md).
    # `size` (batches) no longer has an effect: an install that had raised it sets this key.
    sizeBytes: 12582912
    consumers: 10
```

**What this means:**

- The queue size is now measured in bytes, not batches
- The default queue holds 12 MiB per signal (metrics, logs, traces)
- The minimum allowed value is 8388608 bytes (8 MiB), enforced by a template validation
- Memory usage is now predictable: `sizeBytes` × 3 signals × number of pods
- The old `size` field is ignored if present in your values

**Why this matters:**

The batch-counted queue could not prevent overflow when span metrics flushed high cardinality. A flush of 10,000 series (the old default `cardinalityLimit: 20000` divided by 2 for two metric types) is approximately 11 MB, which exceeds the 10 MB gateway limit and the default queue capacity. The byte-counted queue refuses calls that would overflow it, and the application SDK retries in the background.

**Migration impact:**

The chart enforces a minimum queue size of 8 MiB. If you have overridden `destination.queue.size` to a value higher than 1000, you should set `destination.queue.sizeBytes` to preserve your intended capacity. See [Migration Steps](#migration-steps) for sizing guidance.

### 2. Queue Refusal Metrics

The chart now collects `otelcol_exporter_enqueue_failed_*` metrics, which count how many times the queue refused a call because it was full.

**What changed:**

Three new metrics are added to the self-observation collection:

```yaml
collection:
  selfObservation:
    - otelcol_exporter_enqueue_failed_metric_points_total
    - otelcol_exporter_enqueue_failed_log_records_total
    - otelcol_exporter_enqueue_failed_spans_total
```

**What this means:**

- When the queue is full, the exporter refuses the call with a retryable 503 error
- The application SDK retries in the background for approximately 10 seconds, then discards
- `otelcol_exporter_enqueue_failed_*` counts these refusals
- Metrics and logs that the agent itself scrapes or derives are lost if refused (no retry)
- In the singleton role, a full queue **discards** instead of refusing (no application waiting)

**Why this matters:**

Queue saturation is now visible in two ways:

1. `otelcol_exporter_queue_size` approaching `otelcol_exporter_queue_capacity` (existing alert)
2. `otelcol_exporter_enqueue_failed_*` incrementing (new, shows actual loss)

The refusal mechanism prevents the queue from accepting calls it cannot hold, and the SDK retry gives transient bursts a chance to succeed without blocking the application.

### 3. Batching Processor Removed

The `otelcol.processor.batch` stage is removed. The exporter now batches directly, using byte-based sizing that aligns with the queue and the 10 MB gateway limit.

**What changed:**

The pipeline no longer includes a separate batching processor. The exporter's internal batching mechanism is configured to split large flushes into chunks that fit the queue.

**Before (v2.0.10):**

```yaml
otelcol.processor.batch "agrupamento" {
  timeout             = "200ms"
  send_batch_size     = 512
  send_batch_max_size = 1024

  output {
    metrics = [otelcol.exporter.otlphttp.destino.input]
    logs    = [otelcol.exporter.otlphttp.destino.input]
    traces  = [otelcol.exporter.otlphttp.destino.input]
  }
}
```

**After (v2.1.0):**

The batching processor is removed. The exporter batches internally:

```yaml
otelcol.exporter.otlphttp "destino" {
  sending_queue {
    batch {
      flush_timeout = "5s"
      sizer         = "bytes"
      min_size      = 524288  // 4% of the default queue
      max_size      = 8388608 // 8 MiB, the largest batch
    }
  }
}
```

**What this means:**

- The exporter batches by bytes, not by item count
- Maximum batch size is 8 MiB, which fits the queue and the gateway limit
- Minimum batch size is 512 KB (4% of the default queue), which triggers the saturation alert before the queue fills
- Flush timeout is 5 seconds for metrics and logs, 1 second for traces (see [Separate Trace Exporter](#6-separate-trace-exporter))

**Why this matters:**

The old batching processor counted items, not bytes. A batch of 1024 items could be 1 KB or 10 MB depending on the data. The exporter's byte-based batching ensures every batch fits the queue and the gateway limit.

### 4. Span Metrics Cardinality Limit Reduced

The default `spanMetrics.cardinalityLimit` is reduced from 20000 to 2000 to prevent queue overflow during the flush.

| Setting | v2.0.10 | v2.1.0 |
|---------|---------|--------|
| `spanMetrics.cardinalityLimit` | 20000 | **2000** |

**What changed:**

The cardinality limit is reduced by 10×. The comment now explains the relationship between cardinality, flush size, and queue capacity.

**Before (v2.0.10):**

```yaml
spanMetrics:
  # Ceiling on distinct dimension combinations per agent; 0 disables it. Past
  # the ceiling, new combinations fold into one entry labelled
  # `otel.metric.overflow="true"`, so hitting the limit is visible at the
  # destination. `span_name` is always a dimension, so one service that puts an
  # id in its span names can reach the ceiling. 20000 caps a runaway, not
  # normal traffic.
  cardinalityLimit: 20000
```

**After (v2.1.0):**

```yaml
spanMetrics:
  # Ceiling on distinct dimension combinations per pod; 0 disables it. Past
  # the ceiling, new combinations fold into one entry labelled
  # `otel.metric.overflow="true"`. `span_name` is always a dimension, so a
  # service that puts an id in its span names reaches it on every replica.
  # A flush costs about 1.1 KB per combination, all pods of the node added up;
  # what does not fit in `destination.queue.sizeBytes` is lost.
  cardinalityLimit: 2000
```

**What this means:**

- The limit is now counted **per pod**, not per agent (clarification, not a behavior change)
- A flush of 2000 combinations costs approximately 2.2 MB (1.1 KB × 2000), which fits the default 12 MiB queue
- Services that put IDs in span names will hit the limit on every replica
- Combinations past the limit fold into one series labelled `otel.metric.overflow="true"`

**Why this matters:**

The old default of 20000 could produce a flush of approximately 22 MB (20000 × 1.1 KB), which exceeds the 10 MB gateway limit and the default queue capacity. The queue would refuse the flush, and the derived metrics would be lost. The new default of 2000 ensures the flush fits the queue.

**Migration impact:**

If you have enabled span metrics (`spanMetrics.enabled: true`) and raised `cardinalityLimit` above 2000, verify that your queue is large enough to hold the flush. See [Migration Steps](#migration-steps) for sizing guidance.

### 5. HTTP Request Body Size Limit

The OTLP HTTP receiver now enforces a maximum request body size equal to the queue size, capped at 20 MB.

**What changed:**

The receiver configuration includes a new `max_request_body_size` setting:

```yaml
otelcol.receiver.otlp "entrada" {
  http {
    endpoint = "0.0.0.0:4318"
    // The queue refuses a call above its size with a retryable 503. This limit
    // answers 400 instead. It counts the decompressed body, so it also refuses
    // JSON that would fit the queue as protobuf.
    max_request_body_size = "{{ min $fila 20971520 }}B"
  }
}
```

**What this means:**

- The receiver refuses requests larger than the queue size (or 20 MB, whichever is smaller)
- The refusal is a 400 error (client error), not a 503 (server error)
- The limit counts the **decompressed** body, so JSON payloads are larger than protobuf
- This prevents the queue from refusing a call that the receiver already accepted

**Why this matters:**

Without this limit, the receiver could accept a 50 MB request, decompress it, and pass it to the queue, which would refuse it with a 503. The application would retry, wasting bandwidth and CPU. The receiver limit fails fast with a 400, which the application does not retry.

### 6. Separate Trace Exporter

Traces now use a separate exporter with a 1-second flush timeout, while metrics and logs use a 5-second timeout.

**What changed:**

The chart now renders two exporters: `destino` (metrics and logs) and `destino_traces` (traces only).

**Before (v2.0.10):**

```yaml
otelcol.processor.batch "agrupamento" {
  timeout             = "200ms"
  send_batch_size     = 512
  send_batch_max_size = 1024

  output {
    metrics = [otelcol.exporter.otlphttp.destino.input]
    logs    = [otelcol.exporter.otlphttp.destino.input]
    traces  = [otelcol.exporter.otlphttp.destino.input]
  }
}
```

**After (v2.1.0):**

```yaml
otelcol.processor.filter "ruido" {
  output {
    metrics = [otelcol.exporter.otlphttp.destino.input]
    logs    = [otelcol.processor.transform.sanitizacao.input]
    traces  = [otelcol.exporter.otlphttp.destino_traces.input]
  }
}

otelcol.exporter.otlphttp "destino" {
  sending_queue {
    batch {
      flush_timeout = "5s"
    }
  }
}

otelcol.exporter.otlphttp "destino_traces" {
  sending_queue {
    batch {
      flush_timeout = "1s"
    }
  }
}
```

**What this means:**

- Traces are flushed every 1 second
- Metrics and logs are flushed every 5 seconds
- Both exporters share the same queue size, retry settings, and destination endpoint

**Why this matters:**

Tail sampling at the destination decides whether to keep a trace within seconds of the root span arriving. Spans that arrive after the decision miss the sampling. The 1-second flush reduces the chance of late spans.

---

## Breaking Changes

### Queue Size Configuration

The `destination.queue.size` field is removed and replaced with `destination.queue.sizeBytes`.

| Setting | v2.0.10 | v2.1.0 | Action Required |
|---------|---------|--------|-----------------|
| `destination.queue.size` | 1000 | **Removed** | Migrate to `sizeBytes` |
| `destination.queue.sizeBytes` | Not present | 12582912 | Set if you had overridden `size` |

**What this means:**

- If your `values.yaml` sets `destination.queue.size`, it is now ignored
- The chart uses `destination.queue.sizeBytes` with a default of 12582912 (12 MiB)
- The minimum allowed value is 8388608 (8 MiB), enforced by a template validation

**Migration impact:**

If you have **not** overridden `destination.queue.size`, no action is required. The default queue size increases from approximately 1 MB (1000 batches × 1 KB average) to 12 MB.

If you **have** overridden `destination.queue.size` to a value higher than 1000, you should set `destination.queue.sizeBytes` to preserve your intended capacity. See [Migration Steps](#migration-steps) for sizing guidance.

---

## Configuration Reference

### New Fields

| Field | Default | Description |
|-------|---------|-------------|
| `destination.queue.sizeBytes` | 12582912 | Queue size in bytes per signal (metrics, logs, traces). Minimum 8388608 (8 MiB). |

### Changed Defaults

| Field | v2.0.10 | v2.1.0 | Reason |
|-------|---------|--------|--------|
| `spanMetrics.cardinalityLimit` | 20000 | 2000 | Prevent queue overflow during flush |

### Removed Fields

| Field | v2.0.10 | Replacement |
|-------|---------|-------------|
| `destination.queue.size` | 1000 | `destination.queue.sizeBytes` |

### New Metrics Collected

The chart now collects three additional metrics for self-observation:

- `otelcol_exporter_enqueue_failed_metric_points_total` — queue refusals for metrics
- `otelcol_exporter_enqueue_failed_log_records_total` — queue refusals for logs
- `otelcol_exporter_enqueue_failed_spans_total` — queue refusals for traces

These metrics count how many times the queue refused a call because it was full. The application SDK retries refused calls in the background for approximately 10 seconds.

---

## Migration Steps

### Step 1: Check if you have overridden the queue size

```bash
helm get values alloy-lerian -n monitoring
```

Look for `destination.queue.size` in the output. If it is not present, skip to [Step 3](#step-3-upgrade-the-chart).

### Step 2: Migrate to byte-based sizing

If you have overridden `destination.queue.size`, calculate the equivalent byte size and set `destination.queue.sizeBytes`.

#### Option 1: Use the default (recommended)

The new default of 12 MiB is larger than the old default of 1000 batches (approximately 1 MB). If you had raised `size` to handle bursts, the new default may be sufficient.

Remove `destination.queue.size` from your `values.yaml` and let the chart use the default:

```yaml
destination:
  queue:
    # sizeBytes: 12582912  # default, no need to set
    consumers: 10
```

#### Option 2: Calculate the equivalent byte size

If you had set `destination.queue.size` to a specific value based on measured traffic, calculate the equivalent byte size:

1. Measure the average batch size in your environment (check `otelcol_exporter_sent_metric_points`, `_log_records`, `_spans` and divide by the number of batches)
2. Multiply by your old `size` value
3. Add 20% headroom for variability
4. Ensure the result is at least 8388608 (8 MiB)

Example: if you had `size: 5000` and your average batch is 2 KB:

```
5000 batches × 2 KB × 1.2 headroom = 12 MB = 12582912 bytes
```

Set the calculated value in your `values.yaml`:

```yaml
destination:
  queue:
    sizeBytes: 12582912
    consumers: 10
```

> **Important:** The minimum allowed value is 8388608 (8 MiB). The chart will fail to render if you set a lower value.

#### Option 3: Size for high-volume environments

If you are running in a high-volume environment and had raised `size` to prevent saturation, refer to the sizing guidance in `docs/DIMENSIONAMENTO-FILA.md` (mentioned in the values.yaml comment). The byte-based queue provides predictable memory usage, so you can size it based on your retention target and measured throughput.

### Step 3: Check span metrics configuration

If you have enabled span metrics (`spanMetrics.enabled: true`), verify that your cardinality limit and queue size are compatible.

```bash
helm get values alloy-lerian -n monitoring | grep -A 5 spanMetrics
```

#### If you have not overridden `cardinalityLimit`

No action required. The new default of 2000 fits the default queue size of 12 MiB.

#### If you have raised `cardinalityLimit` above 2000

Calculate the flush size and ensure your queue can hold it:

1. Each combination costs approximately 1.1 KB
2. Multiply by your `cardinalityLimit`
3. Multiply by the number of pods on the busiest node (the flush is per pod, but all pods flush at the same time)
4. Ensure the result is less than `destination.queue.sizeBytes`

Example: if you have `cardinalityLimit: 10000` and 5 pods per node:

```
10000 combinations × 1.1 KB × 5 pods = 55 MB
```

This exceeds the default queue size of 12 MiB. You must either:

- Reduce `cardinalityLimit` to fit the queue (recommended)
- Increase `destination.queue.sizeBytes` to hold the flush

```yaml
spanMetrics:
  enabled: true
  cardinalityLimit: 2000  # reduced to fit the default queue

# OR

destination:
  queue:
    sizeBytes: 62914560  # 60 MiB, enough for the 55 MB flush plus headroom
```

> **Warning:** Increasing the queue size increases memory usage. Each pod allocates `sizeBytes` × 3 signals. A 60 MiB queue uses 180 MiB per pod.

### Step 4: Upgrade the chart

Follow the [Command to upgrade](#command-to-upgrade) section below.

### Step 5: Verify the queue size

After the upgrade, check that the queue capacity matches your configuration:

```bash
kubectl exec -n monitoring daemonset/alloy-lerian-node -- wget -qO- http://localhost:12345/metrics | grep otelcol_exporter_queue_capacity
```

The output should show:

```
otelcol_exporter_queue_capacity{exporter="otlphttp/destino",signal="logs"} 1.2582912e+07
otelcol_exporter_queue_capacity{exporter="otlphttp/destino",signal="metrics"} 1.2582912e+07
otelcol_exporter_queue_capacity{exporter="otlphttp/destino_traces",signal="traces"} 1.2582912e+07
```

The value should match your `destination.queue.sizeBytes` setting (default 12582912).

### Step 6: Monitor queue refusals

After the upgrade, monitor the new `otelcol_exporter_enqueue_failed_*` metrics to detect queue saturation:

```bash
kubectl exec -n monitoring daemonset/alloy-lerian-node -- wget -qO- http://localhost:12345/metrics | grep otelcol_exporter_enqueue_failed
```

If these metrics increment, the queue is refusing calls. This means:

- For application telemetry: the SDK retries in the background, and the application is not blocked
- For self-observation metrics: the data is lost (no retry)

If refusals are frequent, increase `destination.queue.sizeBytes` or reduce traffic (e.g., lower `spanMetrics.cardinalityLimit`, add filtering).

---

## Preview changes before upgrading

```bash
helm diff upgrade alloy-lerian oci://ghcr.io/lerianstudio/alloy-lerian-helm -n monitoring --version 2.1.0
```

> **Note:** Requires the [helm-diff plugin](https://github.com/databus23/helm-diff). Install with: `helm plugin install https://github.com/databus23/helm-diff`

---

## Command to upgrade

```bash
helm upgrade alloy-lerian oci://ghcr.io/lerianstudio/alloy-lerian-helm -n monitoring --version 2.1.0
```
<!-- {% endraw %} -->
