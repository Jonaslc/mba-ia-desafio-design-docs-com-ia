# ADR-007: Snapshot do payload renderizado no momento da inserção na outbox

| Campo | Valor |
| --- | --- |
| **Status** | Aceito |
| **Data de registro** | 07/08/2026 10:55 |
| **Decisão tomada em** | reunião técnica de quinta-feira, 06/08/2026, 09:00 às 09:53, no bloco final `[09:51]` a `[09:52]` |
| **Levantada por** | Bruno (Engenheiro Pleno, time de Pedidos), `[09:51]` |
| **Fechada por** | Larissa (Tech Lead), `[09:52]`, com concordância de Diego e Bruno |
| **Participantes da discussão** | Larissa, Bruno, Diego |

> Esta é uma decisão secundária em volume de discussão, mas de efeito direto sobre a semântica do
> evento entregue ao cliente. Foi levantada por Bruno no encerramento da reunião, depois da saída de
> Marcos e Sofia, e fechada em dois minutos.

## Contexto

A [ADR-001](ADR-001-outbox-no-mysql.md) definiu que o evento é gravado em `webhook_outbox` dentro da
transação de `changeStatus`, e a [ADR-002](ADR-002-worker-separado-em-polling.md) definiu que o envio
acontece depois, em outro processo. Entre os dois momentos existe uma distância temporal que vai de
2 segundos no caso normal até aproximadamente 15 horas quando as cinco tentativas da
[ADR-003](ADR-003-retry-com-backoff-e-dlq.md) são consumidas, e mais que isso quando há replay
manual a partir da DLQ.

Bruno formulou a pergunta em `[09:51]`: o evento da outbox guarda o payload já renderizado, ou guarda
apenas o `order_id` e renderiza na hora do envio.

A pergunta importa porque o pedido continua mudando. Nesse intervalo o pedido pode ter passado por
outras transições, e a máquina de estados em `src/modules/orders/order.status.ts` permite cadeias
rápidas: `PENDING` para `PAID` para `PROCESSING` para `SHIPPED` para `DELIVERED`. Larissa citou
exatamente esse cenário de transições em sequência rápida ao discutir ordering em `[09:12]`.

## Decisão

O payload é **renderizado e gravado como snapshot no momento da inserção na outbox**, dentro da
mesma transação que muda o status.

Justificativa de Larissa em `[09:52]`: se o pedido mudar depois, o evento ainda reflete o estado de
quando o status mudou. Diego concordou no mesmo minuto ("snapshot na inserção") e Bruno fechou.

Conteúdo do snapshot, conforme especificado por Diego em `[09:43]`: JSON com `event_id`, `event_type`
(por exemplo `order.status_changed`), timestamp em ISO 8601, `order_id`, `order_number`,
`from_status`, `to_status`, `customer_id` e campos básicos da order como `total_cents`.

**Os items do pedido não entram no payload**, para não inflar. O cliente que precisar do detalhe
consulta `GET /orders/:id` depois (`[09:43]` Diego, aprovado por Bruno em `[09:44]`).

Os campos citados foram conferidos contra o modelo `Order` em `prisma/schema.prisma`: `id`,
`orderNumber`, `customerId`, `status` e `totalCents` existem, e o payload proposto é compatível com o
schema. Os valores de `from_status` e `to_status` pertencem ao enum `OrderStatus` e são exatamente os
que `src/modules/orders/order.status.ts` valida por `canTransition`.

Consequência de modelagem: a linha da outbox carrega o corpo do evento, e não uma referência a ele.
Isso justifica o limite de 64 KB por payload discutido em `[09:23]` e `[09:24]`, que passa a ser
também um limite de tamanho de linha da tabela.

## Alternativas Consideradas

### 1. Guardar apenas o `order_id` e renderizar no momento do envio

Foi a alternativa explicitamente levantada por Bruno em `[09:51]`.

**Descartada** por Larissa em `[09:52]`: se o pedido mudar depois, o evento não refletiria o estado
de quando o status mudou. Larissa classificou o resultado como "caso esquisito".

O problema é concreto. Um evento de `PAID` que só é entregue depois de o pedido já ter chegado a
`SHIPPED` traria, na renderização tardia, `from_status` e `to_status` de uma transição antiga
misturados a campos da order no estado atual. O cliente receberia um evento internamente
inconsistente, e a inconsistência seria silenciosa.

Há um argumento a favor da alternativa que não foi levantado na reunião e que fica registrado aqui
por honestidade: renderizar no envio mantém a linha da outbox pequena e evita duplicação de dados
entre a tabela de pedidos e a de eventos. O grupo não pesou esse ponto, e a decisão foi tomada
apenas sobre o critério de correção semântica.

### 2. Guardar o snapshot em tabela de payloads separada, referenciada pela outbox

Não discutida na reunião. Registrada apenas para explicitar que a decisão de `[09:52]` foi entre
snapshot na linha e renderização tardia, sem uma terceira opção de normalização, e que uma tabela
adicional contrariaria o objetivo de manter a leitura da outbox enxuta que motivou a DLQ separada na
[ADR-003](ADR-003-retry-com-backoff-e-dlq.md).

## Consequências

### Positivas

- **O evento é fiel ao momento em que a transição ocorreu**, independentemente de quanto tempo levar
  para ser entregue. É a propriedade que Larissa pediu em `[09:52]`.
- **Retry e replay são idempotentes quanto ao conteúdo.** Todas as tentativas da política de 5
  tentativas e qualquer replay da DLQ entregam exatamente o mesmo corpo, o que combina com o
  `X-Event-Id` estável da [ADR-005](ADR-005-at-least-once-com-x-event-id.md) e torna a deduplicação do
  lado do cliente inequívoca.
- **A assinatura HMAC é estável.** Como o corpo não muda entre tentativas, a assinatura da
  [ADR-004](ADR-004-hmac-sha256-secret-por-endpoint.md) é calculada sobre um conteúdo fixo, salvo
  quando a secret é rotacionada no intervalo.
- **O worker não depende das tabelas de pedidos.** O envio lê apenas a outbox, sem join com `Order`,
  o que reduz o acoplamento e a carga de leitura do processo de entrega.
- **Evidência preservada para debug.** O que foi enviado fica gravado, o que sustenta o histórico de
  entregas de `GET /webhooks/:id/deliveries` (`[09:34]` Marcos) e o conteúdo da DLQ.

### Negativas

- **Duplicação de dados.** Os campos da order são copiados para a linha do evento. Uma correção
  posterior no pedido, por exemplo em `total_cents`, não se propaga para eventos ainda não entregues,
  e o cliente recebe o valor antigo. Esse é o comportamento desejado para transições, mas indesejado
  para correções de dado, e a modelagem não distingue os dois casos.
- **Crescimento da tabela por linha, e não por referência.** Combinada com o fato de o arquivamento
  das linhas entregues estar fora do escopo desta feature (`[09:08]` Diego), a outbox acumula corpos
  de evento completos, e não ponteiros.
- **Evolução do formato do payload fica congelada por evento.** Uma mudança no formato só vale para
  eventos inseridos depois dela. Eventos já na outbox ou na DLQ continuam com o formato antigo, e um
  replay de DLQ pode entregar ao cliente um payload em formato antigo muito tempo depois.
- **Evento entregue com atraso pode confundir o cliente.** O cliente recebe uma transição correta
  porém possivelmente já superada. Isso é consequência direta da fidelidade ao passado, e a mitigação
  disponível é o `X-Timestamp` da [ADR-004](ADR-004-hmac-sha256-secret-por-endpoint.md), que permite
  ao cliente perceber a defasagem.
- **O limite de 64 KB passa a ser restrição de escrita na transação de pedidos.** O payload é montado
  dentro da transação de `changeStatus`, então um evento acima do limite falha nesse ponto, e não no
  worker.

### Trade-off aceito

Aceita-se **duplicar dados do pedido, congelar o formato por evento e fazer a outbox crescer em
volume**, em troca de **eventos semanticamente corretos em relação ao instante da transição, com
corpo e assinatura estáveis entre tentativas**. O grupo decidiu sobre o critério de correção,
priorizando não entregar ao cliente um evento internamente inconsistente.

## Decisões relacionadas

- [ADR-001: Padrão Outbox no MySQL](ADR-001-outbox-no-mysql.md)
- [ADR-003: Retry com backoff exponencial e DLQ em tabela separada](ADR-003-retry-com-backoff-e-dlq.md)
- [ADR-004: Assinatura HMAC-SHA256 com secret por endpoint](ADR-004-hmac-sha256-secret-por-endpoint.md)
- [ADR-005: Garantia at-least-once com `X-Event-Id`](ADR-005-at-least-once-com-x-event-id.md)

## Referências

- `TRANSCRICAO.md`: `[09:08]`, `[09:12]`, `[09:23]`, `[09:24]`, `[09:34]`, `[09:43]`, `[09:44]`,
  `[09:51]`, `[09:52]`
- `src/modules/orders/order.status.ts`: máquina de estados que define os valores válidos de
  `from_status` e `to_status`
- `src/modules/orders/order.service.ts`: transação de `changeStatus`, onde o snapshot é montado
- `prisma/schema.prisma`: modelo `Order`, que contém os campos usados no payload
