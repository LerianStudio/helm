{{/*
==============================================================================
COLLECTION PIPELINE — rendered, not configured
==============================================================================
The processing chain is NOT part of the values surface. Consumers declare
semantic intent (profile, origin, destination, interval) and this template
derives the wiring.

Why the chain is closed: in this agent components form a graph through
`output` references, not an ordered list. Swapping two stages produces no
error — it produces telemetry without enrichment, silently. Three ordering
constraints in this file were each verified by deliberately breaking them.

Verified empirically against the pinned agent version (see the sanitisation
evidence in the pre-dev artefacts):

  - backreference notation is $1, never $$1. The wrong form emits the literal
    text with no error and output that looks masked
  - replace_pattern is an EDITOR function: its own statement, never nested in
    set(). Nesting fails at load
  - the regex engine has no lookahead or lookbehind. Using either fails at load
*/}}

{{/*
Per-node role: receives application telemetry pushed over the standard
protocol, sanitises it, and forwards it.
*/}}
{{- define "alloy-lerian.config.node" -}}
{{- $origin := include "alloy-lerian.originId" . -}}
{{- $authenticated := eq (include "alloy-lerian.destinationAuthenticated" .) "true" -}}
// Managed by the alloy-lerian chart. Do not edit in place: the chart renders
// this file from semantic parameters, and manual edits are lost on upgrade.

logging {
  level  = {{ include "alloy-lerian.logLevel" . | quote }}
  format = "logfmt"
}
{{ include "alloy-lerian.config.fleet" (dict "ctx" . "papel" "node") }}
{{ if eq (include "alloy-lerian.livedebugEnabled" .) "true" -}}
// Enabled only in the own profile. Streams raw pipeline payloads.
livedebugging {
  enabled = true
}
{{ end -}}
{{- if eq (include "alloy-lerian.fleetEnabled" .) "true" }}
// ============================================================================
// A CORRENTE DE COLETA VEM DO FLEET — este arquivo termina aqui.
// ============================================================================
//
// ⚠️ O agente NAO escolhe entre config local e remota: ele carrega as DUAS. Se
// este template rendesse a corrente completa, os dois receptores disputariam a
// porta 4318. MEDIDO em ambiente interno:
//
//   level=error "failed to start scheduled component"
//     component_id=otelcol.receiver.otlp.entrada
//     err="listen tcp 0.0.0.0:4318: bind: address already in use"
//
// Qual dos dois vence NAO e deterministico.
//
// Com o Fleet ligado (o padrao), este arquivo contem so o que NAO PODE vir de um
// modulo remoto:
//
//   logging    bloco de servico — "logging block not allowed inside a module"
//   remotecfg  idem, e alem disso e ELE que busca a configuracao; vindo do Fleet,
//              nao haveria como buscar coisa alguma
//
// ⚠️ CONSEQUENCIA A ASSUMIR: sem o Fleet este agente nao coleta NADA. Nao ha
// corrente local de reserva, e isso vale para os tres sinais. E por isso que
// `fleetManagement.enabled: false` e o procedimento de DR — desligar faz este
// template render a corrente completa outra vez. Ver docs/DR-SANITIZACAO.md.
{{- else }}

otelcol.receiver.otlp "entrada" {
  grpc {
    endpoint = "0.0.0.0:4317"
  }
  http {
    endpoint = "0.0.0.0:4318"
{{- if .Values.receiver.preserveLegacyTimeouts }}
    // Restores the pre-v1.18.0 behaviour of no timeout. Set only for an
    // application with long-lived connections that the new defaults cut.
    idle_timeout       = "0s"
    read_header_timeout = "0s"
    write_timeout       = "0s"
{{- end }}
  }

  output {
    metrics = [otelcol.processor.memory_limiter.admissao.input]
    logs    = [otelcol.processor.memory_limiter.admissao.input]
    traces  = [otelcol.processor.memory_limiter.admissao.input]
  }
}

// STAGE 1 — admission control. Must be first: it sheds load before anything
// downstream allocates for it.
otelcol.processor.memory_limiter "admissao" {
  check_interval         = "1s"
  limit_percentage       = 80
  spike_limit_percentage = 20

  output {
    metrics = [otelcol.processor.k8sattributes.contexto.input]
    logs    = [otelcol.processor.k8sattributes.contexto.input]
    traces  = [otelcol.processor.k8sattributes.contexto.input]
  }
}

// STAGE 2 — context enrichment. Must precede batching: the connection-based
// association path reads the peer address, which batching discards. Getting
// this wrong yields telemetry with no pod attribution and NO error.
//
// Two tiers, first match wins. The resource-attribute tier is preferred; the
// connection tier exists because not every application declares k8s.pod.ip.
otelcol.processor.k8sattributes "contexto" {
  pod_association {
    source {
      from = "resource_attribute"
      name = "k8s.pod.ip"
    }
  }
  pod_association {
    source {
      from = "connection"
    }
  }

  extract {
    metadata = [
      "k8s.namespace.name",
      "k8s.pod.name",
      "k8s.deployment.name",
      "k8s.container.name",
    ]
  }

  output {
    metrics = [otelcol.processor.transform.procedencia.input]
    logs    = [otelcol.processor.transform.procedencia.input]
    traces  = [otelcol.processor.transform.procedencia.input]
  }
}

// STAGE 3 — origin marking. Assigned once, at the edge. Reassigning downstream
// would mask the real origin.
//
// Note: this marks provenance, not identity. The credential authenticates the
// sender; the marker is self-declared, so an authenticated origin could claim
// another's identifier. Out of scope by decision, recorded as a known limit.
otelcol.processor.transform "procedencia" {
  error_mode = "ignore"

  trace_statements {
    context    = "resource"
    statements = [`set(attributes["client.id"], "` + sys.env("ALLOY_CLIENT_ID") + `")`]
  }
  // PARIDADE COM O AGENTE QUE SAI: o otel-collector-lerian remove este atributo
  // no pipeline de traces (transform/remove_sensitive_attributes). Sem isto, o
  // corpo INTEIRO da requisicao viaja no span — nao um campo, a requisicao toda.
  //
  // As regras de sanitizacao (_sanitizacao.tpl) sao TODAS log_statements e nao
  // alcancam span algum, entao este delete_key e a unica defesa do caminho de
  // trace. Nao substitui mascara por forma: remove a carga util por completo,
  // que e a postura correta para um payload de requisicao de instituicao
  // financeira.
  trace_statements {
    context    = "span"
    statements = [
      `delete_key(attributes, "app.request.payload")`,

      // ESPELHAMENTO SEMCONV — paridade com transform/normalize_http_semconv do
      // agente que sai. Precisa rodar ANTES do conector de spanmetrics, porque
      // as dimensoes sao lidas do span.
      //
      // POR QUE IMPORTA: 75 regras de alerta consultam `http_status_code` e
      // ZERO consultam `http_response_status_code`. Um servico ja migrado para
      // lib-observability emite so a forma canonica e SOME dessas 75 regras,
      // sem erro nenhum. MEDIDO 2026-10-06 em calls_total: cliente C (prd),
      // cliente A (prd) e cliente A (stg) tem apenas `http_status_code`; so cliente B (prd) e
      // cliente B (stg) tem as duas formas.
      //
      // `_OTHER` e excluido de proposito: e o valor que o SDK usa para metodo
      // HTTP nao reconhecido, e propagar isso para a forma antiga poluiria a
      // dimensao com um valor que nao existe no vocabulario legado.
      `set(attributes["http.method"], attributes["http.request.method"]) where attributes["http.method"] == nil and attributes["http.request.method"] != nil and attributes["http.request.method"] != "_OTHER"`,
      `set(attributes["http.request.method"], attributes["http.method"]) where attributes["http.request.method"] == nil and attributes["http.method"] != nil`,
      `set(attributes["http.status_code"], attributes["http.response.status_code"]) where attributes["http.status_code"] == nil and attributes["http.response.status_code"] != nil`,
      `set(attributes["http.response.status_code"], attributes["http.status_code"]) where attributes["http.response.status_code"] == nil and attributes["http.status_code"] != nil`,
    ]
  }
  metric_statements {
    context    = "resource"
    statements = [`set(attributes["client.id"], "` + sys.env("ALLOY_CLIENT_ID") + `")`]
  }
  log_statements {
    context    = "resource"
    statements = [`set(attributes["client.id"], "` + sys.env("ALLOY_CLIENT_ID") + `")`]
  }

  output {
    metrics = [otelcol.processor.filter.perimetro.input]
    logs    = [otelcol.processor.filter.perimetro.input]
    traces  = [otelcol.processor.filter.perimetro.input]
  }
}

// STAGE 4 — perimeter. Discards what is outside the observed scope, before
// sanitisation: no point sanitising what will be dropped.
otelcol.processor.filter "perimetro" {
  error_mode = "ignore"

{{- $nsInclude := include "alloy-lerian.namespaceInclude" . }}
{{- $nsExclude := include "alloy-lerian.namespaceExclude" . }}
{{- if $nsInclude }}
  metrics {
    datapoint = [
      `resource.attributes["k8s.namespace.name"] == nil or not IsMatch(resource.attributes["k8s.namespace.name"], {{ $nsInclude | quote }})`,
    ]
  }
  logs {
    log_record = [
      `resource.attributes["k8s.namespace.name"] == nil or not IsMatch(resource.attributes["k8s.namespace.name"], {{ $nsInclude | quote }})`,
    ]
  }
  traces {
    span = [
      `resource.attributes["k8s.namespace.name"] == nil or not IsMatch(resource.attributes["k8s.namespace.name"], {{ $nsInclude | quote }})`,
    ]
  }
{{- else if $nsExclude }}
  metrics {
    datapoint = [
      `IsMatch(resource.attributes["k8s.namespace.name"], {{ $nsExclude | quote }})`,
    ]
  }
  logs {
    log_record = [
      `IsMatch(resource.attributes["k8s.namespace.name"], {{ $nsExclude | quote }})`,
    ]
  }
  traces {
    span = [
      `IsMatch(resource.attributes["k8s.namespace.name"], {{ $nsExclude | quote }})`,
    ]
  }
{{- end }}

  output {
    metrics = [otelcol.processor.filter.ruido.input]
    logs    = [otelcol.processor.filter.ruido.input]
    traces  = [otelcol.processor.filter.ruido.input]
  }
}

// STAGE 5 — volume reduction at the edge. Health probe traffic carries no
// diagnostic value and its removal is also what the organisation's SRE
// standard requires of applications.
otelcol.processor.filter "ruido" {
  error_mode = "ignore"

  traces {
    span = [
      `IsMatch(attributes["http.route"], "^/(health|healthz|readyz|ready|livez|live|ping|metrics)$")`,
      `IsMatch(attributes["url.path"], "^/(health|healthz|readyz|ready|livez|live|ping|metrics)$")`,
    ]
  }
{{- if .Values.collection.dropDebugLogs }}
  logs {
    // Severity below INFO. Records with no severity are NOT dropped: absence
    // of the field is not evidence of low value.
    log_record = [
      `severity_number != SEVERITY_NUMBER_UNSPECIFIED and severity_number < SEVERITY_NUMBER_INFO`,
    ]
  }
{{- end }}

  output {
    metrics = [otelcol.processor.batch.agrupamento.input]
    logs    = [otelcol.processor.transform.sanitizacao.input]
{{- if .Values.spanMetrics.enabled }}
    // Traces fan out: the span itself continues to the destination unchanged,
    // AND feeds the RED derivation. The concentrator downstream sees no
    // difference in the trace stream.
    traces  = [
      otelcol.processor.batch.agrupamento_traces.input,
      otelcol.connector.spanmetrics.red.input,
    ]
{{- else }}
    traces  = [otelcol.processor.batch.agrupamento_traces.input]
{{- end }}
  }
}

{{- if .Values.spanMetrics.enabled }}

// RED DERIVATION — request rate, error rate and latency, counted from spans.
//
// POSITION IS A CORRECTNESS PROPERTY, not a preference. This reads the output
// of stage 5, so it counts exactly the spans that survive the perimeter and
// the noise filter. Placed before them it would count spans that the trace
// stream discards, and the metrics would report requests no trace can show —
// a divergence with no error to reveal it.
//
// ⚠️ THAT REASONING INVERTS IF TAIL SAMPLING IS EVER ADDED. Upstream is
// explicit that the connector must run BEFORE a sampling decision, because
// sampled-away spans still happened and the rate must count them. The two
// positions are not in conflict today: our stage 4 and 5 are deliberate
// exclusion (health probes, namespaces outside the perimeter), where the metric
// SHOULD exclude too — not sampling, where it must not. Adding a tail sampler
// downstream means moving this connector ahead of it.
//
// Feeds the batch stage rather than the exporter directly, so the derived
// metrics get the same batching as everything else.
otelcol.connector.spanmetrics "red" {
  histogram {
    explicit {
      buckets = [{{ range $i, $b := .Values.spanMetrics.buckets }}{{ if $i }}, {{ end }}{{ $b | quote }}{{ end }}]
    }
  }

{{- range .Values.spanMetrics.dimensions }}
  dimension {
    name = {{ . | quote }}
  }
{{- end }}

  namespace = {{ .Values.spanMetrics.namespace | quote }}

  // CUMULATIVE is what the destination chain expects. Delta would silently
  // change the meaning of every rate() in the existing dashboards.
  aggregation_temporality = "CUMULATIVE"

  metrics_expiration = {{ .Values.spanMetrics.expiration | quote }}

  // Explicit, because it is the write rate of these series and therefore a
  // cost parameter. The component default is not ours to inherit silently.
  metrics_flush_interval = {{ include "alloy-lerian.spanMetricsFlushInterval" . }}
{{- if gt (int .Values.spanMetrics.cardinalityLimit) 0 }}

  // Runaway guard. Past this many distinct dimension combinations, further ones
  // fold into a single entry labelled otel.metric.overflow="true" — visible at
  // the destination, not discarded in silence. It exists mainly because
  // span_name is an unavoidable dimension and a badly named span in one service
  // is enough to blow up cardinality.
  aggregation_cardinality_limit = {{ int .Values.spanMetrics.cardinalityLimit }}
{{- end }}

  output {
    metrics = [otelcol.processor.batch.agrupamento.input]
  }
}
{{- end }}

// STAGE 6 — SANITISATION. Regulated data never leaves the origin cluster
// unmasked. Logs only: this is where free-text bodies carry it.
//
// error_mode is "ignore" so a malformed rule cannot halt the pipeline — which
// is exactly why correctness cannot depend on this mechanism reporting failure.
// The delivery gate asserts each rule against a known input and expected
// output, and blocks release on mismatch.
{{ include "alloy-lerian.config.sanitizacao" (dict "nome" "sanitizacao" "saida" "otelcol.processor.batch.agrupamento.input") }}
// STAGE 7 — batching. Must be last: enrichment operates on individual records,
// and batching destroys the connection context stage 2 depends on.
otelcol.processor.batch "agrupamento" {
  timeout             = "5s"
  send_batch_size     = 2048
  send_batch_max_size = 2048

  output {
    metrics = [otelcol.exporter.otlphttp.destino.input]
    logs    = [otelcol.exporter.otlphttp.destino.input]
  }
}

// Traces wait 1s only: tail sampling at the destination decides seconds after
// the root span arrives, and spans that arrive later miss the decision.
otelcol.processor.batch "agrupamento_traces" {
  timeout             = "1s"
  send_batch_size     = 512
  send_batch_max_size = 1024

  output {
    traces = [otelcol.exporter.otlphttp.destino.input]
  }
}

// EXIT — to the central concentrator. Queue and retry are mandatory: without
// them any blip in the destination is definitive, unrecorded loss.
//
// Retry classification is by status code and is NOT symmetric: 429/502/503/504
// are retryable, everything else is permanent and discarded immediately. So a
// rejected credential (401/403) causes continuous silent loss, not a growing
// queue — which is why permanent discard is alerted separately.
otelcol.exporter.otlphttp "destino" {
  client {
    endpoint = {{ include "alloy-lerian.destinationEndpointRef" . }}
{{- if $authenticated }}
    headers = {
      "x-api-key" = sys.env("ALLOY_DESTINATION_CREDENTIAL"),
    }
{{- end }}
  }

  sending_queue {
    enabled       = true
{{- if .Values.destination.queue.size }}
    queue_size    = {{ .Values.destination.queue.size }}
{{- else }}
    // 12 MiB per signal, counted in bytes so an outage cannot outgrow the memory limit.
    sizer         = "bytes"
    queue_size    = 12582912
{{- end }}
    num_consumers = {{ .Values.destination.queue.consumers | default 10 }}
    // NAO bloquear no overflow: a contrapressao se propagaria as aplicacoes do
    // cliente, e isso nao cabe a nos impor. Telemetria e auxiliar; a transacao e
    // o negocio. Um coletor que trava o ledger porque o destino esta fora e uma
    // troca ruim.
    //
    // ⚠️ E O CUSTO DISSO, MEDIDO, precisa estar visivel: fila cheia significa
    // DESCARTE, e a aplicacao recebe 200 — ela considera entregue o que foi
    // jogado fora. Com uma fila de 1000 lotes e o destino fora:
    //
    //   1800 envios -> 300 respostas 200, 58 retries, 800 DESCARTES
    //   level=error "Exporting failed. Rejecting data." error="sending queue is full"
    //
    // Quanto a fila aguenta, com linha media de 909 bytes medida em producao:
    // ~17 min em ambiente interno, ~18 s em cliente A (prd), ~1,7 s em cliente B (prd).
    //
    // ⚠️ Logo a fila NAO e a protecao para cliente de alto volume. O que torna
    // essa perda percebida e o ALERTA de saturacao (`otelcol_exporter_queue_size`
    // sobre `_capacity`), nao o tamanho da fila. Sem ele o dado some em silencio.
    //
    // ⚠️ A mesma evidencia aparece no values, no comentario de `singletonSize`:
    // 256 eventos perdidos em cluster interno por fila cheia. Aumentar a fila adiou
    // aquele caso; nao resolveu a classe do problema.
    //
    // `destination.queue.blockOnOverflow: true` inverte para contrapressao. Use
    // apenas onde a aplicacao tolerar bloqueio — nao e o padrao por decisao.
    block_on_overflow = {{ if kindIs "invalid" .Values.destination.queue.blockOnOverflow }}false{{ else }}{{ .Values.destination.queue.blockOnOverflow }}{{ end }}
  }

  retry_on_failure {
    enabled          = true
    initial_interval = "5s"
    max_interval     = "30s"
    max_elapsed_time = {{ .Values.destination.retry.maxElapsedTime | default "5m" | quote }}
  }
}
{{- if (.Values.collection).containerUsage }}

// ===========================================================================
// CONTAINER USAGE — observed consumption, from the kubelet's own cAdvisor
// ===========================================================================
// This is REPLACEMENT of collection that already exists, not a new capability.
// The retiring agent reads it through `kubeletstats`, and the `container_*`
// families in the destination today come from there (MEASURED: 68, 72 and 44
// series in three internal environments). kube-state-metrics does
// NOT cover it: KSM describes an object's DECLARED state — the limit, the desired
// replica count — never the consumption observed against it.
//
// Belongs to the node role, not the singleton: each agent scrapes the kubelet of
// its OWN node. That is why replication is safe here and duplication is not a
// concern — a node's cAdvisor is only ever read by the agent on that node.
//
// RBAC needs nothing added: the upstream chart's ClusterRole already grants
// `nodes/metrics`, verified in the rendered output.
discovery.kubernetes "nos_para_cadvisor" {
  role = "node"
}

// Rewrites each node target into the API-server proxy path. Going through the
// API server rather than the kubelet port directly is deliberate: the kubelet
// port is frequently unreachable from a pod (firewall, read-only port disabled),
// and the proxy path works wherever the API server does.
discovery.relabel "alvo_cadvisor" {
  targets = discovery.kubernetes.nos_para_cadvisor.targets

  rule {
    action = "replace"
    target_label = "__address__"
    replacement  = "kubernetes.default.svc:443"
  }

  rule {
    source_labels = ["__meta_kubernetes_node_name"]
    regex         = "(.+)"
    action        = "replace"
    target_label  = "__metrics_path__"
    replacement   = "/api/v1/nodes/${1}/proxy/metrics/cadvisor"
  }
}

prometheus.scrape "consumo_container" {
{{- if (.Values.collection).containerUsageTarget }}
  // Explicit target: an environment that exposes cAdvisor by another route.
  targets = [{
    __address__ = {{ (.Values.collection).containerUsageTarget | quote }},
  }]
{{- else }}
  targets = discovery.relabel.alvo_cadvisor.output
  scheme  = "https"

  bearer_token_file = "/var/run/secrets/kubernetes.io/serviceaccount/token"

  tls_config {
    ca_file             = "/var/run/secrets/kubernetes.io/serviceaccount/ca.crt"
    insecure_skip_verify = false
  }
{{- end }}

  // Same 60s floor as everything else: cost at the destination is series x
  // writes per minute, and the retiring agent's 10s interval is precisely what
  // this migration exists to correct.
  scrape_interval = {{ include "alloy-lerian.interval" . | quote }}
  forward_to      = [prometheus.relabel.allowlist_consumo.receiver]
}

// ⚠️ ALLOWLIST, not full collection. MEASURED on an internal cluster: the endpoint exposes
// 78 families and 90,948 series; the {{ len ((.Values.collection).containerUsageAllowlist | default list) }} kept here are 4,893 — a 94.6% cut.
//
// The cut is by diagnostic value, not by volume. The expensive families answer
// nothing: container_tasks_state (5,255 series),
// container_blkio_device_usage_total (5,048), container_memory_failures_total
// (4,204). What matters is cheap.
//
// ⚠️ NO `container!=""` FILTER HERE, and that is a measured decision: cAdvisor
// reports filesystem and network at POD level, so container_fs_* and
// container_network_* carry no container name at all. Filtering on a container
// name would silently drop four of the sixteen families.
prometheus.relabel "allowlist_consumo" {
  rule {
    source_labels = ["__name__"]
    regex         = {{ join "|" ((.Values.collection).containerUsageAllowlist | default list) | quote }}
    action        = "keep"
  }
{{- $perfil := include "alloy-lerian.profile" . }}
{{- $excluir := join "|" ((.Values.collection).excludeNamespaces | default list) }}
{{- $somente := join "|" ((.Values.collection).onlyNamespaces | default list) }}
{{- if and (eq $perfil "client") (not $somente) }}
{{- fail "\n\nalloy-lerian: `profile: client` exige `collection.onlyNamespaces`.\n\nEm cluster do cliente o perímetro é POSITIVO: coletamos consumo APENAS dos\nnamespaces onde instalamos nossos produtos. Sem a lista, o filtro nao e aplicado\ne passamos a medir — e a PAGAR por — carga que nao e nossa.\n\n  collection:\n    onlyNamespaces:\n      - ^midaz$\n      - ^plugin-.*\n\nPara coletar o cluster inteiro deliberadamente, declare a intencao:\n\n  collection:\n    onlyNamespaces: [\".*\"]\n" }}
{{- end }}

  // ⚠️ PERÍMETRO DE NAMESPACE — a DIREÇÃO do filtro depende do perfil, e as duas
  // direções usam LISTAS DIFERENTES, não a mesma invertida.
  //
  //   own    -> `excludeNamespaces`, ação `drop`. São NOSSOS clusters: operamos
  //             tudo, menos o que é do provedor. Os namespaces de sistema
  //             (kube-proxy, CNI, coredns, csi) têm volume alto e responsabilidade
  //             da AWS; saúde de nó e de EKS vem por CloudWatch.
  //
  //   client -> `onlyNamespaces`, ação `keep`. É cluster DO CLIENTE: olhamos só os
  //             namespaces onde instalamos nossos produtos. Não é a lista de
  //             sistema invertida — é outro conjunto, o dos nossos serviços.
  //             Coletar namespace alheio é medir carga que não é nossa com o custo
  //             caindo na nossa conta.
  //
  // Perfil deste render: {{ $perfil }}.
  //
  // MEDIDO: o collector de um ambiente interno já dropava os namespaces de sistema e emitia
  // 488 séries `container_*`; outro, SEM o filtro, emitia 2.284 com número de
  // pods equivalente. A diferença é este filtro, não o tamanho do cluster.
{{- if and (eq $perfil "own") $excluir }}
  rule {
    source_labels = ["namespace"]
    regex         = {{ $excluir | quote }}
    action        = "drop"
  }
{{- else if and (eq $perfil "client") $somente }}
  // ⚠️ `keep` com ALTERNATIVA VAZIA — o `|^$` no fim não é descuido.
  //
  // MEDIDO em ambiente interno: 272 séries `container_*` têm `namespace` VAZIO. São os
  // agregados de nó e os sandboxes de pod que o cAdvisor reporta fora de qualquer
  // namespace — `container_cpu_usage_seconds_total` (18),
  // `container_network_*` (52 cada), `container_fs_*` (12 cada) e outras.
  //
  // Um `keep` sem essa alternativa as descartaria em SILÊNCIO, e com elas a
  // resposta para "quanto este nó está consumindo?" — que é o denominador da razão
  // uso/limite, não carga de ninguém.
  rule {
    source_labels = ["namespace"]
    regex         = {{ printf "%s|^$" $somente | quote }}
    action        = "keep"
  }
{{- end }}

  rule {
    target_label = "client_id"
    replacement  = sys.env("ALLOY_CLIENT_ID")
  }

  forward_to = [otelcol.receiver.prometheus.ponte_consumo.receiver]
}

// Bridge to OTLP: the destination speaks OTLP only, same as every other signal
// on this chain.
otelcol.receiver.prometheus "ponte_consumo" {
  output {
    metrics = [otelcol.exporter.otlphttp.destino.input]
  }
}
{{- end }}
{{- if (.Values.collection).selfMetrics }}
{{ include "alloy-lerian.config.selfMetrics" (dict "ctx" . "role" "node") }}
{{- end }}
{{- end }}
{{- end -}}


{{/*
==============================================================================
SELF METRICS — the agent's own queue, discards and failures
==============================================================================
Shared by both roles: each agent scrapes ITSELF on its own HTTP server port.
Nothing is exposed outside the pod and there is no target to configure.

⚠️ REPLACEMENT, not a new capability. The retiring agent has a `metrics/internal`
pipeline scraping localhost:8887, and the `otelcol_*` families in the destination
today come from it — MEASURED: 288 series in an internal environment. Dropping this collection
makes the loss invisible by construction: you stop seeing the very mechanism that
would report loss.

⚠️ BOTH PREFIXES, deliberately. Alloy embeds the OpenTelemetry Collector, so the
`otelcol.*` components in our chain report under the old prefix while native
components use `alloy_*`. Covering one side leaves half the chain unobserved.

Component names repeat across roles, and that is not a collision: the two roles
are separate processes with separate configuration files.
*/}}
{{- define "alloy-lerian.config.selfMetrics" -}}
prometheus.scrape "metricas_do_agente" {
  targets = [{
    __address__ = "127.0.0.1:12345",
  }]

  // Same 60s floor as every other collection: cost at the destination is series
  // x writes per minute, and these are the agent's own series.
  scrape_interval = {{ include "alloy-lerian.interval" .ctx | quote }}
  forward_to      = [prometheus.relabel.allowlist_agente.receiver]
}

prometheus.relabel "allowlist_agente" {
  rule {
    source_labels = ["__name__"]
    regex         = {{ join "|" ((.ctx.Values.collection).selfMetricsAllowlist | default list) | quote }}
    action        = "keep"
  }

  rule {
    target_label = "client_id"
    replacement  = sys.env("ALLOY_CLIENT_ID")
  }

  // Every agent scrapes itself at 127.0.0.1:12345, so without an identity all
  // agents of a client write one series. HOSTNAME is the node name (the pod
  // name is not in the sanitised env), and one node hosts one agent per role.
  rule {
    target_label = "instance"
    replacement  = sys.env("HOSTNAME") + {{ printf "-%s" .role | quote }}
  }

  forward_to = [otelcol.receiver.prometheus.ponte_agente.receiver]
}

otelcol.receiver.prometheus "ponte_agente" {
  output {
    metrics = [otelcol.exporter.otlphttp.destino.input]
  }
}
{{- end -}}


{{/*
Single-replica role: observes cluster-scope state.

Exactly one replica. More than one duplicates: the same events are written by
each instance with no attribute distinguishing the writers. The upstream
project's own reference chart keeps a dedicated singleton role for this reason.
*/}}
{{- define "alloy-lerian.config.singleton" -}}
{{- $origin := include "alloy-lerian.originId" . -}}
{{- $authenticated := eq (include "alloy-lerian.destinationAuthenticated" .) "true" -}}
{{- $interval := include "alloy-lerian.interval" . -}}
// Managed by the alloy-lerian chart. Single-replica role: cluster-scope state.

logging {
  level  = {{ include "alloy-lerian.logLevel" . | quote }}
  format = "logfmt"
}
{{ include "alloy-lerian.config.fleet" (dict "ctx" . "papel" "singleton") }}

{{- $alvoNo := include "alloy-lerian.nodeExporterTarget" . }}
{{ if and (.Values.collection).nodeInfrastructure $alvoNo -}}
// Metricas de NO, raspadas de um node-exporter — o agente nao monta /proc nem
// /sys e nao ganha privilegio nenhum. Mesmo padrao do chart guarda-chuva da
// Grafana, que separa instalar o exportador de coleta-lo.
//
// ALLOWLIST, nao coleta integral. MEDIDO em cluster interno: 3 nos produzem 612
// familias e 46.575 series — 11% de todas as series daquele cluster, e escala
// com o numero de nos. As 20 familias mais caras somam 25.482 series e a maioria
// nao responde pergunta nenhuma: node_cpu_scaling_governor sao 4.608 series de
// uma CONSTANTE, e node_cooling_device_*, node_softnet_* e node_cpu_frequency_*
// seguem o mesmo padrao.
//
// O criterio das 35 familias mantidas: responder saturacao e falha iminente —
// CPU, memoria, swap, filesystem (bytes E inodes E readonly), disco, rede com
// erros e descartes, carga, pressure stall, e estado de unidade systemd.
//
// Resultado medido: 46.575 -> 7.620 series (-83,6%).
prometheus.scrape "metricas_de_no" {
  targets = [{
    __address__ = {{ $alvoNo | quote }},
  }]
  scrape_interval = {{ $interval | quote }}
  forward_to      = [prometheus.relabel.allowlist_no.receiver]
}

// A allowlist. `keep` sobre __name__ descarta tudo que nao esta na lista, ANTES
// de sair do cluster — o corte na borda economiza CPU aqui, banda na rede e
// processamento no destino.
prometheus.relabel "allowlist_no" {
  rule {
    source_labels = ["__name__"]
    regex = "node_(cpu_seconds_total|memory_(MemTotal|MemAvailable|Cached|Buffers|SwapTotal|SwapFree)_bytes|filesystem_(size|avail)_bytes|filesystem_files(_free)?|filesystem_readonly|disk_(read|written)_bytes_total|disk_io_time(_weighted)?_seconds_total|network_(receive|transmit)_(bytes|errs|drop)_total|load(1|5|15)|uname_info|boot_time_seconds|time_seconds|context_switches_total|intr_total|vmstat_pgmajfault|pressure_(cpu|memory|io)_waiting_seconds_total|systemd_unit_state)"
    action = "keep"
  }

  // Dos 8 modos de CPU, 5 respondem alguma pergunta: idle (para calcular uso),
  // iowait (espera de disco), system e user (onde o tempo vai), steal
  // (contencao do hipervisor). irq, softirq e nice sao 2.304 series medidas que
  // ninguem consulta.
  rule {
    source_labels = ["__name__", "mode"]
    separator     = ";"
    regex         = "node_cpu_seconds_total;(irq|softirq|nice)"
    action        = "drop"
  }

  rule {
    target_label = "client_id"
    replacement  = sys.env("ALLOY_CLIENT_ID")
  }

  forward_to = [otelcol.receiver.prometheus.ponte_metricas.receiver]
}
{{ end -}}

{{- $alvoObjetos := include "alloy-lerian.clusterObjectTarget" . }}
{{ if $alvoObjetos -}}
// Cluster-object metrics, scraped from the dedicated producer. Single writer by
// construction: the producer runs one replica, so this scrape cannot duplicate
// regardless of how many agents exist.
//
// Interval is enforced at or above the 60s floor. Collecting faster than anyone
// queries wastes CPU here, bandwidth on the wire and processing at the
// destination — and the cost at the destination is series x writes per minute.
prometheus.scrape "objetos_de_cluster" {
  targets = [{
    __address__ = {{ $alvoObjetos | quote }},
  }]
  scrape_interval = {{ $interval | quote }}
  forward_to      = [prometheus.relabel.allowlist_objetos.receiver]
}

// Allowlist, then origin marking. `keep` on __name__ discards everything absent
// from the list BEFORE it reaches the destination, so the cost is never paid.
//
// ⚠️ WITHOUT this filter kube-state-metrics ships its FULL default set: 184
// families, 5.272 series measured in an internal environment on 2026-08-25. The allowlist keeps
// 46 families / 1.254 series — a 76% cut.
//
// The cut is by DIAGNOSTIC VALUE, not by volume. Two questions decide it:
//   1. does the family answer an operational question (why did it fall, why did it
//      restart, is it near the limit, did it saturate)?
//   2. is it STATE or INVENTORY? State changes and alerts; inventory only describes
//      what exists, and `kubectl` answers that better and for free.
//
// The removed families and where to see that information another way are documented
// in docs/metricas-removidas-ksm.md. WE COLLECT THE MINIMUM: enabling more is adding
// a name to `collection.clusterObjectAllowlist`, and the doc says what each one costs.
{{- $listaObjetos := (.Values.collection).clusterObjectAllowlist }}
{{- if not $listaObjetos }}
{{- fail "\nalloy-lerian: `collection.clusterObjectAllowlist` esta vazia, mas ha um produtor\nde objetos de cluster configurado.\n\nUma allowlist vazia gera `regex = \"\"` com `action = \"keep\"`, e isso descarta TODA\nmetrica de objeto de cluster — silenciosamente. Nenhum erro, componente saudavel,\ne a perda so aparece quando um painel fica vazio ou um alerta nunca dispara.\n\nDeclare as familias que este ambiente precisa, ou desligue o produtor:\n\n  kube-state-metrics:\n    enabled: false\n" }}
{{- end }}
prometheus.relabel "allowlist_objetos" {
  rule {
    source_labels = ["__name__"]
    regex         = "{{ join "|" $listaObjetos }}"
    action        = "keep"
  }

  // ⚠️ PERÍMETRO DE NAMESPACE — o mesmo dos eventos de cluster deste papel
  // (`namespaceInclude`). O kube-state-metrics descreve o cluster INTEIRO e não
  // recebe argumento de namespace; sem esta regra a allowlist acima filtra só a
  // FAMÍLIA, e cada pod, deployment e PVC do cliente sai do cluster dele.
  //
  // MEDIDO em cliente B (stg), em 2026-10-20, primeiro BYOC migrado: 1.109 séries
  // `kube_*`, das quais 647 (58%) eram de kube-system, observability e security
  // do cliente. O agente anterior entregava só os namespaces da Lerian.
  //
  // Filtrar AQUI, e não nos argumentos do kube-state-metrics, é o que cobre o
  // `clusterObjectTarget` apontado para uma instância que o cliente já roda —
  // essa não é configurável por nós.
  //
  // ⚠️ `|^$` no fim, como no consumo de contêiner: `kube_node_*` e
  // `kube_persistentvolume_*` são de ESCOPO DE CLUSTER e não têm `namespace`.
  // Estão na allowlist de propósito (74 séries no mesmo cliente), e um `keep`
  // sem a alternativa vazia as descartaria em silêncio.
  //
  // Só o `include` vira regra. O `exclude` do perfil `own` fica de fora: lá o
  // cluster é nosso, e aplicá-lo aqui tiraria os `kube_*` de kube-system dos
  // ambientes internos — mudança que esta correção não pediu nem mediu.
  // VERIFICADO: com os values de um ambiente interno o render sai idêntico ao
  // anterior, fora este comentário.
{{- $nsIncludeObj := include "alloy-lerian.namespaceInclude" . }}
{{- if $nsIncludeObj }}
  rule {
    source_labels = ["namespace"]
    regex         = {{ printf "%s|^$" $nsIncludeObj | quote }}
    action        = "keep"
  }
{{- end }}

  rule {
    target_label = "client_id"
    replacement  = sys.env("ALLOY_CLIENT_ID")
  }
  forward_to = [otelcol.receiver.prometheus.ponte_metricas.receiver]
}

// Bridge into OTLP. See the note on the exporter below for why this role does
// not speak the native protocols.
otelcol.receiver.prometheus "ponte_metricas" {
  output {
    metrics = [otelcol.exporter.otlphttp.destino.input]
  }
}
{{ end -}}

// Cluster lifecycle events. Watching all namespaces, so clustering would
// degrade to a single collecting node anyway — the singleton deployment is the
// explicit form of the same guarantee.
loki.source.kubernetes_events "eventos" {
  log_format = "logfmt"
  forward_to = [otelcol.receiver.loki.ponte_eventos.receiver]
}

otelcol.receiver.loki "ponte_eventos" {
  output {
    logs = [otelcol.processor.memory_limiter.admissao_eventos.input]
  }
}

// ADMISSION CONTROL — first in the event chain, for the same reason it is first
// in the node chain: it sheds load before anything downstream allocates for it.
//
// This role needed it MORE than the node role, not less. Measured on an internal cluster:
// loki.source.kubernetes_events replays the cluster's whole event history the
// moment it starts, and that burst already overran the exporter queue once. A
// deeper `queue_size` bounds the EXPORTER, not the process — a large enough
// history is absorbed in memory until the OOM killer decides for us.
otelcol.processor.memory_limiter "admissao_eventos" {
  check_interval         = "1s"
  limit_percentage       = 80
  spike_limit_percentage = 20

  output {
    logs = [otelcol.processor.transform.procedencia_eventos.input]
  }
}

// PERIMETER for events. Cluster events come from EVERY namespace, including the
// ones the client profile is meant to exclude — the source watches the whole
// cluster and takes no namespace argument. Without this, the perimeter that the
// node role enforces would simply not apply to this signal.
//
// Reads the same k8s.namespace.name the node role filters on. The Loki bridge
// promotes the source's labels to attributes, so the attribute is present on the
// LOG RECORD here rather than on the resource.
otelcol.processor.filter "perimetro_eventos" {
  error_mode = "ignore"

{{- $nsIncludeEv := include "alloy-lerian.namespaceInclude" . }}
{{- $nsExcludeEv := include "alloy-lerian.namespaceExclude" . }}
{{- if $nsIncludeEv }}
  logs {
    log_record = [
      `attributes["namespace"] == nil or not IsMatch(attributes["namespace"], {{ $nsIncludeEv | quote }})`,
    ]
  }
{{- else if $nsExcludeEv }}
  logs {
    log_record = [
      `IsMatch(attributes["namespace"], {{ $nsExcludeEv | quote }})`,
    ]
  }
{{- end }}

  output {
    logs = [otelcol.processor.transform.sanitizacao_eventos.input]
  }
}

// SANITISATION for events. Event messages are free text written by controllers,
// and they quote application payloads — a failed job's message can carry whatever
// the application put in it. The SAME rule set as the node role, rendered from
// one source: duplicating the rules would create two sets that can drift, and a
// drifted copy is worse than no copy because it still looks protected.

{{ include "alloy-lerian.config.sanitizacao" (dict "nome" "sanitizacao_eventos" "saida" "otelcol.exporter.otlphttp.destino.input") }}

// Events do not pass through the node role, so they need their own origin mark.
otelcol.processor.transform "procedencia_eventos" {
  error_mode = "ignore"
  log_statements {
    context = "resource"
    statements = [
      `set(attributes["client.id"], "` + sys.env("ALLOY_CLIENT_ID") + `")`,
    ]
  }
  output {
    logs = [otelcol.processor.filter.perimetro_eventos.input]
  }
}

// ⚠️ OTLP, NOT prometheus.remote_write and loki.write.
//
// The destination in this architecture is an OTLP COLLECTOR, not a storage
// backend. Measured on the real destination: its receivers are otlp, jaeger and
// a self-scrape — there is no prometheusremotewrite receiver and no Loki push
// endpoint. Exporting natively would POST to /api/v1/push and /loki/api/v1/push
// on a collector that serves neither path.
//
// The failure mode is what makes this worth a comment: cluster-object metrics
// and Kubernetes events would simply never arrive, while the agent stayed
// healthy and the node role kept delivering normally. Nothing would look broken.
//
// OTLP is also the contract every other hop already speaks, so the concentrator
// treats this role exactly like any other producer.
otelcol.exporter.otlphttp "destino" {
  client {
    endpoint = {{ include "alloy-lerian.destinationEndpointRef" . }}
{{- if $authenticated }}
    headers = {
      "x-api-key" = sys.env("ALLOY_DESTINATION_CREDENTIAL"),
    }
{{- end }}
  }

  // MEASURED on an internal cluster: without this block the exporter used its implicit
  // default and lost 256 event records at startup —
  // `enqueue_failed_log_records_total = 256`, "sending queue is full", zero HTTP
  // errors at any point. The destination never refused; the local queue filled.
  //
  // The cause is specific to this role: loki.source.kubernetes_events replays the
  // cluster's existing event history the moment it starts, so the first seconds
  // carry a burst that steady-state sizing does not cover. The node role never
  // sees this — applications push at their own pace.
  //
  // Deeper queue than the node role for that reason. Still bounded: a burst that
  // outlasts the queue should drop rather than grow without limit.
  sending_queue {
    enabled       = true
    queue_size    = {{ .Values.destination.queue.singletonSize | default 5000 }}
    num_consumers = {{ .Values.destination.queue.consumers | default 10 }}
    // Mesma razao do papel node: contrapressao nao e nossa para impor. E o mesmo
    // custo — fila cheia descarta em silencio, e o alerta de saturacao e o que
    // torna isso percebido. Ver o comentario extenso la.
    block_on_overflow = {{ if kindIs "invalid" .Values.destination.queue.blockOnOverflow }}false{{ else }}{{ .Values.destination.queue.blockOnOverflow }}{{ end }}
  }

  // The node role had retry and this one did not — an inconsistency, not a
  // decision. A transient failure at the destination would discard cluster-object
  // metrics outright while application telemetry survived the same outage.
  retry_on_failure {
    enabled          = true
    initial_interval = "5s"
    max_interval     = "30s"
    max_elapsed_time = {{ .Values.destination.retry.maxElapsedTime | default "5m" | quote }}
  }
}
{{- if (.Values.collection).selfMetrics }}
{{/*
This role needs it MORE than the node role, not less: it is the singleton that
replays the cluster's event history on startup, and it was here that a queue
overflow lost 256 records in the first seconds — measured on an internal cluster. Without
these metrics that loss is invisible.
*/}}
{{ include "alloy-lerian.config.selfMetrics" (dict "ctx" . "role" "singleton") }}
{{- end }}
{{- end -}}
