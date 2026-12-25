# Dimensionamento da fila — guia de operação

Para escolher `destination.queue.size` e os limites de memória ao configurar um
cliente. A tabela é calculada (aritmética), não medida numa queda real.

## Resumo executivo

**`destination.queue.size` conta bytes por sinal (logs, métricas, traces) no papel `node`. O padrão é 12582912 (12 MiB).** São da ordem de 10 mil linhas de log: a 10 linhas/s por pod, uns 17 min; a 50 linhas/s, uns 3 min.

⚠️ **Já define `size`? Recalcule antes de atualizar.** Até o chart 2.0.10 o número contava lotes. Com o Fleet desligado, o render recusa qualquer valor abaixo de 8388608 (8 MiB, o maior lote). `--reuse-values` mantém os padrões antigos, inclusive os 1000 lotes: use `--reset-then-reuse-values`. Se a instalação já gravou um `size` em lotes, passe também `--set destination.queue.size=12582912`.

## Por que a fila importa

Quando o destino fica indisponível, a fila é o que segura o log até ele voltar. Cheia,
o envio é **recusado na hora**: a aplicação recebe "unavailable" e o SDK tenta de novo em
segundo plano, por uns 10 s. Passado esse prazo, o dado se perde do lado da aplicação.

⚠️ Isso é deliberado: `blockOnOverflow: false`, porque bloquear seguraria o envio aberto e
telemetria não pode travar transação. O **alerta de saturação** continua obrigatório.

Por HTTP, o receptor recusa em definitivo um envio com corpo acima de `size` (no máximo
20 MiB), e só o log da aplicação mostra a recusa. O limite conta o corpo já descomprimido, e
um envio em JSON o atinge antes. Por gRPC o limite é 4 MiB.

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

Entre pela coluna **linhas/s por pod** = (linhas por hora ÷ nós ÷ 3600) e pelo tempo de
indisponibilidade que a fila deve absorver.

| `size` (bytes por sinal) | logs guardados a 10 / 25 / 50 linhas/s por pod | limite de memória |
|---|---|---|
| 12582912 (padrão) | 17 / 7 / 3 min | **512 Mi** (padrão) |
| 25165824 | 33 / 13 / 7 min | **768 Mi** |
| 50331648 | 67 / 27 / 13 min | **1280 Mi** |

### A fórmula, se precisar de um valor fora da tabela

    size   = linhas/s/pod x segundos_de_retencao x 1250    (bytes)
    limite = (3 x size x 3,6 + 140 MB) / 0,6               (3 filas: logs, métricas, traces)

O mesmo `size` vale para métricas e traces; a tabela conta as três filas cheias.

| fator | valor |
|---|---|
| tamanho de um registro de log | ~1,25 KB |
| memória por byte na fila | ~3,6 bytes |
| uso base do agente | ~140 MB |
| margem do `memory_limiter` | o agente recusa dados a partir de **60%** do limite (`limit` 80% menos `spike` 20%) |

⚠️ O divisor de 0,6 não é folga arbitrária. Sem ele o `memory_limiter` começaria a
recusar **antes** de a fila encher, e o dimensionamento não entregaria a retenção
prometida.

## Como aplicar

```yaml
destination:
  queue:
    size: 25165824        # bytes por sinal, da tabela
  retry:
    maxElapsedTime: 30m   # a retenção desejada
node:
  alloy:
    resources:
      requests:
        memory: 768Mi     # suba junto com o limite
      limits:
        memory: 768Mi     # da tabela
```

Sem mudar `retry.maxElapsedTime`, cada um dos 10 consumidores descarta o lote que está tentando após 5 min e pega outro: numa queda de 30 min parte dos logs some antes de a fila encher.

⚠️ **É DaemonSet: o request se multiplica por nó.** Um request de 1 Gi num cluster de
20 nós reserva 20 Gi da capacidade do cliente. Suba o request junto com o limite, só
quando a tabela pedir: acima do request, o pod é dos primeiros a sair num nó sem
memória, e a fila vai junto.

## Ressalvas que o número não captura

| | |
|---|---|
| **é média, não pico** | O volume por hora é média de uma hora. Um pico de 3× enche a fila em um terço do tempo. Dimensione pela hora de maior volume, não pela média do dia, e pelo nó mais carregado quando as aplicações rodam em poucos nós |
| **a fila é volátil** | reinício de pod perde a fila inteira. Persistência está fora de escopo — exigiria baixar o piso de estabilidade do agente globalmente |
| **não protege contra queda longa** | passando de `retry.maxElapsedTime` (5 min por padrão), descarta independentemente do tamanho da fila |

## O que torna isso verificável

O dimensionamento só é confiável se houver como saber que errou: um alerta de saturação
que compare `otelcol_exporter_queue_size` com `otelcol_exporter_queue_capacity` e avise
antes de a fila encher.

⚠️ Sem esse alerta, ninguém descobre que a fila está subdimensionada. No papel `node`,
`otelcol_exporter_enqueue_failed_*` conta envios **recusados** à aplicação, não
necessariamente perdidos; já a métrica que o próprio agente raspa ou deriva se perde quando
recusada. Ver o comentário de `singletonSize` no `values.yaml`.

## Nota sobre o Fleet

Com `fleetManagement.enabled: true` (o padrão), o exportador do papel `node`, com o `queue_size`, vem da configuração publicada no Fleet. Essa configuração é uma só para todos os clientes e é renderizada de `examples/values-cliente.yaml`. No `values.yaml` do cliente, `destination.queue.size` e `destination.retry.maxElapsedTime` só valem para o papel `node` com o Fleet desligado.
