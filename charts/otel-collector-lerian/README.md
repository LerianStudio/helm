# OpenTelemetry Collector Lerian Helm Chart

## Chart Contract

- Chart type: `dependency-wrapper`
- Required secrets: `OTEL_API_KEY` must be supplied by the referenced `otel-api-key` Kubernetes Secret for telemetry export.
- Dependency notes: Wraps the upstream OpenTelemetry Collector chart and intentionally has no local application templates.
- Production overrides: Override collector endpoints, resource limits, RBAC scope, and the Secret referenced by `extraEnvs` for the target cluster.
- Source/license: Source is in `github.com/LerianStudio/helm`; license is Elastic License 2.0.

This Helm chart installs the [OpenTelemetry Collector](https://opentelemetry.io/docs/collector/) configured for Lerian's observability stack. It collects traces, logs, and metrics from Kubernetes workloads and exports them to Lerian's central telemetry backend.

This chart is intentionally a `dependency-wrapper`: it configures the upstream `opentelemetry-collector` chart and does not carry local Kubernetes templates. Application-chart requirements such as `templates/_helpers.tpl` and `values-template.yaml` do not apply unless local templates are added later. A `values.schema.json` is committed to keep the subchart configuration block validated, and `Chart.lock` is committed so dependency resolution is reproducible.

---

## Install OpenTelemetry Collector Lerian Helm Chart

To install the OpenTelemetry Collector using Helm, run the following command:

```console
$ helm install otel-collector-lerian oci://registry-1.docker.io/lerianstudio/otel-collector-lerian --version <version> -n midaz --create-namespace
```

This will create a new namespace called `midaz` if it doesn't already exist and deploy the OpenTelemetry Collector Helm chart.

After installation, you can verify that the release was successful by listing the Helm releases in the midaz namespace:

```console
$ helm list -n midaz
```

---

## Prerequisites

Before installing this chart, you need to create a Kubernetes secret containing the API key for authenticating with the central collector. Do not pass the key with `--from-literal`: it would be visible in the process list and in your shell history. Read it without echo and load it from a private file instead:

```console
$ umask 077
$ read -rs OTEL_API_KEY            # paste the key from Lerian; not echoed, not stored in history
$ KEYFILE=$(mktemp)
$ printf '%s' "$OTEL_API_KEY" > "$KEYFILE"
$ kubectl create secret generic otel-api-key --from-file=api-key="$KEYFILE" -n midaz
$ rm -f "$KEYFILE"; unset OTEL_API_KEY
```

The Secret must be named `otel-api-key` and carry the key `api-key`; the collector pod does not start without it.

You must also set your own `client.id` (see [Customizing the Client ID](#customizing-the-client-id)). The chart default is the placeholder `change-me`, and nothing validates it: if you do not override it, all telemetry is stamped with that placeholder.

---

## Features

This chart provides a pre-configured OpenTelemetry Collector with the following capabilities:

### Receivers
- **OTLP**: Receives traces, logs, and metrics from instrumented applications via gRPC (port 4317) and HTTP (port 4318)
- **k8s_cluster**: Collects cluster-level state information (pod status, deployments, HPA replicas, container status, node conditions)
- **kubeletstats**: Collects pod/container performance metrics (CPU, memory) from the node's Kubelet
- **jaeger** and **zipkin**: Defined by the upstream subchart defaults (ports 6831/UDP, 14250, 14268 and 9411), but no pipeline uses them. See [Node ports](#node-ports).
- **k8sobjects**: Watches Kubernetes events (pod scheduling, image pulls, OOMKills, etc.) for the namespaces in `k8sobjects.objects[0].namespaces` (default: `midaz` and `midaz-plugins`)

### Processors
- **memory_limiter**: Prevents out-of-memory situations (`check_interval: 1s`, `limit_percentage: 80`)
- **batch**: Batches traces and span metrics for efficient export (last in those pipelines, after enrichment)
- **k8sattributes**: Enriches telemetry with Kubernetes metadata (pod name, namespace, deployment). Uses a two-tier `pod_association` strategy: primary resolves identity from the `k8s.pod.ip` resource attribute (set by `lib-observability`-based apps via `OTEL_RESOURCE_ATTRIBUTES`); fallback uses the connection source IP (requires `hostNetwork: true` on the collector pod).
- **resource/add_client_id**: Adds `client.id` for multi-tenancy support
- **transform/remove_sensitive_attributes**: Removes sensitive payload data from spans (`app.request.payload`)
- **transform/normalize_http_semconv**: Bidirectional mirror between legacy HTTP attrs (`http.method`, `http.status_code`) and OTel stable (`http.request.method`, `http.response.status_code`). Keeps both forms populated on every span during the lib-observability migration window (only `trace_statements`; logs are not normalized because the access log fields use underscore form `http_method`/`http_status_code` and are parsed by Loki directly). Skips when the new method attr is `_OTHER` (cardinality protection sentinel).
- **transform/mask_body_sensitive_data**: Masks PII data in logs (documents, names, emails, addresses, phone numbers, PIX keys)
- **filter/drop_node_metrics**: Excludes node-level metrics
- **filter/include_midaz_namespaces**: BYOC privacy filter — restricts **metrics, logs and traces** to the `midaz` and `midaz-plugins` namespaces only. Telemetry from any other namespace is dropped at the collector before being exported.

### Connectors
- **spanmetrics**: Generates RED metrics (Rate, Errors, Duration) from trace spans

### Exporters
- **otlphttp/server**: Exports traces to Lerian's central telemetry endpoint (`https://telemetry.lerian.io`)
- **otlphttp/server-metrics-logs**: Exports metrics and logs to the same endpoint and batches them by bytes

---

## Configuration Parameters

### Global Settings

| Parameter | Description | Default |
| --- | --- | --- |
| `opentelemetry-collector.mode` | Deployment mode (daemonset required for kubeletstats) | `daemonset` |
| `opentelemetry-collector.image.repository` | Container image repository | `otel/opentelemetry-collector-contrib` |
| `opentelemetry-collector.image.tag` | Container image tag | `0.164.0` |

### Resource Configuration

| Parameter | Description | Default |
| --- | --- | --- |
| `opentelemetry-collector.resources.limits.cpu` | CPU limit | `650m` |
| `opentelemetry-collector.resources.limits.memory` | Memory limit | `512Mi` |
| `opentelemetry-collector.resources.requests.cpu` | CPU request | `250m` |
| `opentelemetry-collector.resources.requests.memory` | Memory request | `256Mi` |

### Environment Variables

| Parameter | Description | Default |
| --- | --- | --- |
| `opentelemetry-collector.extraEnvs[0].name` | API key environment variable name | `OTEL_API_KEY` |
| `opentelemetry-collector.extraEnvs[0].valueFrom.secretKeyRef.name` | Secret name for API key | `otel-api-key` |
| `opentelemetry-collector.extraEnvs[0].valueFrom.secretKeyRef.key` | Secret key for API key | `api-key` |
| `GOMEMLIMIT` | Go memory limit. Not set in `extraEnvs` — the subchart derives it from `opentelemetry-collector.resources.limits.memory` via `useGOMEMLIMIT` (enabled by default upstream). Raise the memory limit to raise it, or set `useGOMEMLIMIT: false` to manage it yourself. | 80% of `resources.limits.memory` (`409MiB` at the default `512Mi`) |
| `GOGC` | Go garbage collection percentage | `80` |
| `GOMAXPROCS` | Maximum number of Go processes | `2` |

### Receiver Configuration

| Parameter | Description | Default |
| --- | --- | --- |
| `opentelemetry-collector.config.receivers.otlp.protocols.grpc.endpoint` | OTLP gRPC endpoint | `0.0.0.0:4317` |
| `opentelemetry-collector.config.receivers.otlp.protocols.http.endpoint` | OTLP HTTP endpoint | `0.0.0.0:4318` |
| `opentelemetry-collector.config.receivers.k8s_cluster.collection_interval` | Cluster metrics collection interval | `60s` |
| `opentelemetry-collector.config.receivers.kubeletstats.collection_interval` | Kubelet stats collection interval | `60s` |

### Processor Configuration

| Parameter | Description | Default |
| --- | --- | --- |
| `opentelemetry-collector.config.processors.memory_limiter.limit_percentage` | Memory limit percentage | `80` |
| `opentelemetry-collector.config.processors.memory_limiter.spike_limit_percentage` | Spike limit percentage | `20` |
| `opentelemetry-collector.config.processors.batch.timeout` | Batch timeout (traces and span metrics) | `1s` |
| `opentelemetry-collector.config.processors.batch.send_batch_size` | Batch size (traces and span metrics) | `512` |
| `opentelemetry-collector.config.processors.batch.send_batch_max_size` | Maximum batch size (traces and span metrics) | `1024` |

`processors.batch` applies to traces and span metrics. The `metrics`, `metrics/cluster` and `logs` pipelines have no `batch`: `otlphttp/server-metrics-logs` batches them by bytes.

### Exporter Configuration

| Parameter | Description | Default |
| --- | --- | --- |
| `opentelemetry-collector.config.exporters.otlphttp/server.endpoint` | Central telemetry endpoint | `https://telemetry.lerian.io:443` |
| `opentelemetry-collector.config.exporters.otlphttp/server.sending_queue.queue_size` | Export queue size per signal, in bytes | `12582912` |
| `opentelemetry-collector.config.exporters.otlphttp/server-metrics-logs.sending_queue.queue_size` | Export queue size for metrics and for logs, in bytes | `25165824` |
| `opentelemetry-collector.config.exporters.otlphttp/server-metrics-logs.sending_queue.batch.flush_timeout` | Batch timeout (metrics and logs) | `5s` |
| `opentelemetry-collector.config.exporters.otlphttp/server-metrics-logs.sending_queue.batch.min_size` | Batch size that is sent without waiting, in bytes | `524288` |
| `opentelemetry-collector.config.exporters.otlphttp/server-metrics-logs.sending_queue.batch.max_size` | Maximum batch size, in bytes | `8388608` |

The queue refuses any single batch larger than `queue_size`. The default holds a span metrics flush of about 18,000 series per node: what does not fit is dropped and counted in `otelcol_exporter_enqueue_failed_metric_points`.

### Upgrading from chart 5.0.1 or earlier

- **Batch settings:** `processors.batch` used to apply to every signal. For metrics and logs, set `sending_queue.batch` on `otlphttp/server-metrics-logs`, in bytes.
- **Queue settings:** the sizes in `sending_queue` now count bytes, `batch.min_size` and `batch.max_size` included. Convert yours or remove them. On `otlphttp/server-metrics-logs`, a `queue_size` or a `max_size` below `min_size` stops the collector.
- **Exporter settings:** `otlphttp/server-metrics-logs` follows the endpoints and the `x-api-key` header set on `otlphttp/server`. Copy any other setting (`proxy_url`, `tls`, `auth`, another header) to it. Without them, metrics and logs go around your proxy, or the endpoint refuses them and they are lost. Keep `otlphttp/server` defined even if no pipeline uses it, and write `headers` as a map, not as a list: otherwise the render fails.
- **Your own pipelines:** check these if you list the `processors` or the `exporters` of a metrics or logs pipeline, or add one. `metrics/spanmetrics` always keeps `batch`.
  - **Exporter:** replace `otlphttp/server` with `otlphttp/server-metrics-logs`. The queue of `otlphttp/server` now holds 12 MiB, and what does not fit is lost. Keep your own exporters as they are.
  - **`batch`:** remove it if the data goes only to `otlphttp/server-metrics-logs`. With it, what does not fit in the queue is dropped after the application was told it was accepted. If the data goes to your own exporter, end the `processors` with `batch`. If it goes to more than one exporter, in one pipeline or in several that read the same receiver, end each of those pipelines with `batch`, the chart's included. Without it, a full queue makes the application send the same data to all of them again.
  - **`processors`:** Helm replaces a list whole. Start from the chart's full list, or you lose the namespace filter and the masking of personal data.

### Client Configuration

| Parameter | Description | Default |
| --- | --- | --- |
| `opentelemetry-collector.config.processors.resource/add_client_id.attributes[0].value` | Client ID for multi-tenancy. **Placeholder default: set your own value.** The chart does not validate it. | `change-me` |

---

## Telemetry Pipelines

The chart configures the following pipelines. All pipelines follow the same processor ordering: `memory_limiter` first, and `k8sattributes` before any batching (batching drops the connection context that pod_association relies on). The traces and span metrics pipelines end with the `batch` processor so all enrichment runs on individual records.

### Traces Pipeline
1. Receives traces via OTLP
2. `memory_limiter` (admission control)
3. `k8sattributes` (pod identity via k8s.pod.ip resource attribute or connection IP fallback)
4. `resource/add_client_id` (multi-tenancy)
5. `filter/include_midaz_namespaces` (BYOC privacy — drop spans from non-midaz namespaces)
6. `transform/remove_sensitive_attributes` (strip `app.request.payload`)
7. `transform/normalize_http_semconv` (mirror legacy ↔ OTel-stable HTTP attrs)
8. `batch`
9. Exports to central backend (`otlphttp/server`) AND feeds the `spanmetrics` connector

### Metrics Pipeline (OTLP-pushed application metrics)
Accepts OTLP-pushed metrics from applications. Required so apps using `lib-observability` (which emits `http.server.request.duration` and other OTel-native metrics directly via the OTel SDK) deliver those to the central backend.

1. Receives metrics via OTLP
2. `memory_limiter` → `k8sattributes` → `resource/add_client_id` → `filter/include_midaz_namespaces`
3. Exports to central backend (`otlphttp/server-metrics-logs`)

### Metrics/Spanmetrics Pipeline
Carries the RED metrics derived from spans by the `spanmetrics` connector.

1. Receives metrics from the `spanmetrics` connector
2. `memory_limiter` → `k8sattributes` → `resource/add_client_id` → `batch`
3. Exports to central backend (`otlphttp/server-metrics-logs`)

(No `filter/include_midaz_namespaces` here because spans were already filtered upstream in the `traces` pipeline.)

### Metrics/Cluster Pipeline
1. Receives metrics from `k8s_cluster` and `kubeletstats` receivers (OTLP is **not** in this pipeline — application OTLP metrics flow through the `Metrics` pipeline above to avoid double export)
2. `memory_limiter` → `k8sattributes` → `resource/add_client_id` → `filter/include_midaz_namespaces` → `filter/drop_node_metrics`
3. Exports to central backend (`otlphttp/server-metrics-logs`)

### Logs Pipeline
1. Receives logs via OTLP and Kubernetes events via `k8sobjects`
2. `memory_limiter` → `k8sattributes` → `resource/add_client_id` → `filter/include_midaz_namespaces` (drops logs from non-midaz namespaces before masking) → 10 `transform/mask_body_sensitive_data_replace_*` (PII masking)
3. Exports to central backend (`otlphttp/server-metrics-logs`)

## Pod identity (hostNetwork + pod_association)

The chart deploys the collector as a DaemonSet with `hostNetwork: true` and `dnsPolicy: ClusterFirstWithHostNet`. `hostPort` is set to `0` only for the two OTLP ports (`otlp` 4317 and `otlp-http` 4318), since hostNetwork binds the container directly to the node's network stack and a hostPort mapping would be redundant. The other four ports come from the upstream subchart defaults and keep their `hostPort`: `jaeger-compact` 6831/UDP, `jaeger-grpc` 14250, `jaeger-thrift` 14268 and `zipkin` 9411. See [Node ports](#node-ports).

This is required so the `k8sattributes` processor can resolve pod identity from the connection source IP — without `hostNetwork`, hostPort hairpin NAT would rewrite the source IP to the node IP and `k8sattributes` couldn't match telemetry to its originating pod.

Two-tier `pod_association`:
1. **Primary**: `from: resource_attribute, name: k8s.pod.ip` — works for any pod, no hostNetwork required. Apps need to emit `OTEL_RESOURCE_ATTRIBUTES=k8s.pod.ip=$(POD_IP)` (the `midaz` chart's `ledger`, `crm` and `tracer` templates set this automatically when `otel-collector-lerian.enabled=true`).
2. **Fallback**: `from: connection` — kicks in for apps that don't emit `k8s.pod.ip` (e.g. apps still on `lib-commons v2`). Requires the collector's `hostNetwork: true` to be honored by the cluster's Pod Security policy.

If your cluster's Pod Security Standards forbid `hostNetwork: true` you can still run the chart in a restricted mode by setting `opentelemetry-collector.hostNetwork: false` and ensuring **every** application emits the `k8s.pod.ip` resource attribute — the primary path is enough on its own for pod identity. With `hostNetwork: false` the OTLP ports are not open on the node IP, and the `midaz` chart sends telemetry to the node IP (`$(HOST_IP):4317`). Point every application at an OTLP endpoint that reaches the collector pod. Pod Security Standards that forbid `hostNetwork` also forbid `hostPort`, so also disable the Jaeger and Zipkin ports as shown in [Node ports](#node-ports). The `restricted` profile also needs `opentelemetry-collector.podSecurityContext` and `opentelemetry-collector.securityContext` set to values it accepts. The chart sets neither.

### Node ports

Because the pod runs with `hostNetwork: true`, every receiver and extension port binds on the node itself. With the default values the following ports must be free on every node:

| Port | Protocol | Used for | `hostPort` in the rendered DaemonSet |
| --- | --- | --- | --- |
| 4317 | TCP | OTLP gRPC | none (set to `0`) |
| 4318 | TCP | OTLP HTTP | none (set to `0`) |
| 13133 | TCP | health check (`/`) | none |
| 8887 | TCP | collector self metrics | none (not declared) |
| 6831 | UDP | Jaeger compact receiver (unused by any pipeline) | 6831 |
| 14250 | TCP | Jaeger gRPC receiver (unused by any pipeline) | 14250 |
| 14268 | TCP | Jaeger Thrift HTTP receiver (unused by any pipeline) | 14268 |
| 9411 | TCP | Zipkin receiver (unused by any pipeline) | 9411 |

The Jaeger and Zipkin receivers are not wired into any pipeline. To stop them from reserving node ports, disable the upstream ports and drop the receivers:

```yaml
opentelemetry-collector:
  ports:
    jaeger-compact:
      enabled: false
    jaeger-thrift:
      enabled: false
    jaeger-grpc:
      enabled: false
    zipkin:
      enabled: false
  config:
    receivers:
      jaeger: null
      zipkin: null
```

---

## Sensitive Data Masking

The chart masks part of the value of PII fields in JSON log bodies. A value is masked only when its field name and its format match a rule. Before the rules run, the first masking processor (`transform/mask_body_sensitive_data_replace_1`) removes every backslash from every string log body, PII or not. The rules cover:

- **Documents**: CPF, CNPJ, tax IDs, national registration numbers
- **Names**: Customer names, sender/recipient names
- **Emails**: email fields
- **Addresses**: Street addresses, shipping/billing addresses
- **Phone numbers**: Cell phones, landlines, contact numbers
- **PIX keys**: EVP, dict values, UUIDs

---

## RBAC Configuration

The chart automatically creates the necessary ClusterRole with permissions to:

- Read events, namespaces, nodes, pods, services, and resource quotas
- Read deployments, daemonsets, replicasets, and statefulsets
- Read jobs and cronjobs
- Read horizontal pod autoscalers
- Access kubelet stats and metrics (nodes/proxy, nodes/stats, nodes/metrics)

---

## Dependencies

| Dependency | Version | Repository |
| --- | --- | --- |
| opentelemetry-collector | 0.178.1 | https://open-telemetry.github.io/opentelemetry-helm-charts |

---

## Customizing the Client ID

To customize the client ID for multi-tenancy, update the `values.yaml`:

```yaml
opentelemetry-collector:
  config:
    processors:
      resource/add_client_id:
        attributes:
          - key: client.id
            value: "your-client-id"
            action: upsert
```

---

## Troubleshooting

Resource names follow the Helm release name. The commands below assume release `otel-collector-lerian` in namespace `midaz`; adapt the instance label and ServiceAccount name if yours differs. The rendered names are:

| Resource | Name |
| --- | --- |
| DaemonSet and ConfigMap | `otel-collector-lerian-opentelemetry-collector-agent` |
| ServiceAccount, ClusterRole, ClusterRoleBinding | `otel-collector-lerian-opentelemetry-collector` |
| Pod label | `app.kubernetes.io/name=opentelemetry-collector`, `app.kubernetes.io/instance=otel-collector-lerian` |

The chart creates no Service by default (set `opentelemetry-collector.service.enabled: true` to add one; it exposes the OTLP, Jaeger and Zipkin ports but not 8887).

### Viewing Collector Logs

```console
$ kubectl logs -l app.kubernetes.io/name=opentelemetry-collector,app.kubernetes.io/instance=otel-collector-lerian -n midaz
```

### Checking Collector Metrics

The collector exposes internal metrics on port 8887. There is no Service for it, so port-forward to a pod:

```console
$ POD=$(kubectl get pod -n midaz -l app.kubernetes.io/name=opentelemetry-collector,app.kubernetes.io/instance=otel-collector-lerian -o jsonpath='{.items[0].metadata.name}')
$ kubectl port-forward pod/$POD 8887:8887 -n midaz
$ curl http://localhost:8887/metrics
```

### Verifying RBAC Permissions

```console
$ kubectl auth can-i list pods --as=system:serviceaccount:midaz:otel-collector-lerian-opentelemetry-collector -n midaz
```
