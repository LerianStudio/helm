# Dimensionamento da fila — guia de operação

Para escolher `destination.queue.size` e os limites de memória ao configurar um
cliente. Todos os números vêm de medição em produção, não de estimativa.

## Resumo executivo

**Sem `destination.queue.size`, o papel `node` guarda 12 MiB por sinal (logs, métricas, traces), contados em bytes.** São da ordem de 10 mil linhas de log: a 10 linhas/s por pod, uns 15 min; a 100 linhas/s, menos de 2 min.

Este guia existe para reter mais que isso. Um número em `size` troca a unidade para **lotes**. Até ~25 linhas/s por pod, a fila de 30 min cabe no limite padrão (512 Mi).

⚠️ **Já define `size`? Recalcule antes de atualizar.** Até o chart 2.0.10 um lote fechava em 200 ms; agora fecha em 5 s e guarda até 25 vezes mais linhas. `--reuse-values` mantém o padrão antigo de 1000 lotes: use `--reset-then-reuse-values`.

## Por que a fila importa

Quando o destino fica indisponível, a fila é o que segura o log até ele voltar. Cheia,
o comportamento é **descarte**, e a aplicação recebe `200` — ela considera entregue o
que foi jogado fora.

⚠️ Isso é deliberado: `blockOnOverflow: false`, porque contrapressão chegaria às
aplicações do cliente e telemetria não pode travar transação. O custo é a perda ser
silenciosa, e é por isso que o **alerta de saturação** é obrigatório, não opcional.

## Os três números que você precisa

    1. linhas de log por hora do cliente     (na Grafana Cloud, ver abaixo)
    2. número de nós                          (é DaemonSet: a fila é POR POD)
    3. quanto tempo de indisponibilidade quer absorver

⚠️ **O erro mais fácil aqui é esquecer o item 2.** O volume do cliente se reparte entre
os nós. Calcular como se fosse um pod só superdimensiona por um fator igual ao número
de nós.

### Como obter

```promql
# linhas/h — no datasource de LOGS (Loki)
sum(count_over_time({client_id="<cliente>"} [1h]))

# nós — no datasource de MÉTRICAS
max(k8s_daemonset_desired_scheduled_nodes{client_id="<cliente>"})
# vocabulário novo (pós-Alloy):
max(kube_daemonset_status_desired_number_scheduled{client_id="<cliente>"})

# ⚠️ Se as duas acima não retornarem nada — acontece: nem todo cliente envia
# métrica de DaemonSet — conte os nós distintos vistos nos contêineres:
count(count by (k8s_node_name) (k8s_container_ready{client_id="<cliente>"}))
```

## A tabela

Entre pela coluna **linhas/s por pod** = (linhas por hora ÷ nós ÷ 3600).

| linhas/s/pod | linhas em 30 min | `size` (lotes) | RAM da fila | limite | request |
|---|---|---|---|---|---|
| até 10 | 18.000 | 360 | 50 MiB | **512 Mi** (padrão) | 256 Mi |
| até 25 | 45.000 | 360 | 125 MiB | **512 Mi** | 256 Mi |
| até 50 | 90.000 | 360 | 250 MiB | **768 Mi** | 768 Mi |
| até 100 | 180.000 | 360 | 499 MiB | **1280 Mi** | 1280 Mi |

Acima de 100 linhas/s, prefira reter menos tempo: 30 min custariam gigabytes por nó.
O arredondamento do limite deixa de 40 a 130 MiB para métricas e traces.

### A fórmula, se precisar de um valor fora da tabela

    linhas     = linhas/s/pod x segundos_de_retencao
    size       = segundos_de_retencao / 5     (até ~200 linhas/s/pod)
    size       = linhas / 1024                (acima disso)
    RAM        = linhas x 909 bytes x 3,2
    limite     = (RAM + 140 MB) / 0,6

`size` conta lotes, não linhas: o papel `node` fecha um lote de logs a cada 5 s ou 1024 linhas, o que vier primeiro. ⚠️ Não use o número de linhas como `size`: a fila nunca encheria, o alerta de saturação ficaria mudo e o `memory_limiter` recusaria dados de todos os sinais.

O mesmo `size` vale para métricas e traces. Traces fecham um lote por segundo (até 512 spans/s), então 360 lotes guardam uns 6 min deles. A fórmula cobre só os logs: para os outros sinais, some itens/s x segundos x bytes por item x 3,2. O tamanho do item está em `otelcol_processor_batch_batch_send_size_bytes`, no `/metrics` do agente.

Os quatro fatores são medidos:

| fator | valor | de onde |
|---|---|---|
| tamanho médio da linha | **909 bytes** | média medida em produção |
| memória por byte na fila | **3,2×** | pior caso do teste de carga com o destino fora |
| uso base do agente | **~140 MB** | pods estáveis |
| margem do `memory_limiter` | **60%** | o agente recusa dados a partir de 60% do limite (`limit` 80% menos `spike` 20%) |

⚠️ O divisor de 0,6 não é folga arbitrária. Sem ele o `memory_limiter` começaria a
descartar **antes** de a fila encher, e o dimensionamento não entregaria a retenção
prometida.

## Como aplicar

```yaml
destination:
  queue:
    size: 360             # calculado pela tabela
  retry:
    maxElapsedTime: 30m   # a retenção desejada
node:
  alloy:
    resources:
      requests:
        memory: 256Mi     # os dois valores da tabela
      limits:
        memory: 512Mi
```

Sem mudar `retry.maxElapsedTime`, cada um dos 10 consumidores descarta seu lote após 5 min e pega outro: numa queda de 30 min somem uns 5 min de logs, com a fila longe de encher.

⚠️ **É DaemonSet: o request se multiplica por nó.** Um request de 1 Gi num cluster de
20 nós reserva 20 Gi da capacidade do cliente. Suba o request junto com o limite, só
quando a tabela pedir: acima do request, o pod é dos primeiros a sair num nó sem
memória, e a fila vai junto.

## Ressalvas que o número não captura

| | |
|---|---|
| **é média, não pico** | O volume por hora é média de uma hora. Um pico de 3× triplica a RAM da fila, e o agente recusa dados de todos os sinais antes de ela encher. Dimensione pela hora de maior volume, não pela média do dia |
| **a fila é volátil** | reinício de pod perde a fila inteira. Persistência está fora de escopo — exigiria baixar o piso de estabilidade do agente globalmente |
| **não protege contra queda longa** | passando de `retry.maxElapsedTime` (5 min por padrão), descarta independentemente do tamanho da fila |
| **um lote grande demais some inteiro** | sem `size`, a fila recusa um lote acima de 12 MiB (1024 linhas com média de 12 KB), mesmo vazia e com o destino no ar. Aparece só em `otelcol_exporter_enqueue_failed_*`, não no alerta de saturação |

## O que torna isso verificável

O dimensionamento só é confiável se houver como saber que errou: um alerta de saturação
que compare `otelcol_exporter_queue_size` com `otelcol_exporter_queue_capacity` e avise
antes de a fila encher.

⚠️ Sem esse alerta, um `queue_size` subdimensionado descarta em silêncio e ninguém
descobre. Ver o comentário de `singletonSize` no `values.yaml`.

## Nota sobre o Fleet

Com `fleetManagement.enabled: true` (o padrão), o exportador do papel `node`, com o `queue_size`, vem da configuração publicada no Fleet. Essa configuração é uma só para todos os clientes e é renderizada de `examples/values-cliente.yaml`. Um `destination.queue.size` no `values.yaml` do cliente só vale com o Fleet desligado.
