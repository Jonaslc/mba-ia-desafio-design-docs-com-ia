# FDD: Sistema de Webhooks de Notificação de Pedidos

| Campo | Valor |
| --- | --- |
| **Versão** | 1.0 |
| **Data** | 07/08/2026 |
| **Responsável técnico** | Jonas Luersen Costa |
| **Origem das decisões** | reunião técnica de quinta-feira, 06/08/2026, 09:00 às 09:53, registrada em `TRANSCRICAO.md` |
| **Documentos relacionados** | [RFC](RFC.md), [PRD](PRD.md), [ADRs](adrs/README.md), [Tracker](TRACKER.md) |

> **Como ler este documento.** O RFC responde "o que propomos e por quê". Os ADRs registram cada
> decisão fechada. Este FDD responde "como construir", em nível acionável para um desenvolvedor
> abrir o editor.
>
> **Convenções.** Caminhos marcados **(novo)** não existem hoje no repositório e são propostos por
> esta feature. Todo valor numérico, contrato e regra tem âncora `[hh:mm] Nome` na transcrição ou
> caminho de arquivo real. Onde este documento **deriva** algo que a reunião não fechou, a derivação
> é sinalizada como tal.

---

## 1. Contexto e motivação técnica

O Order Management System não tem nenhum mecanismo de notificação externa, evento ou fila. A única
forma de um cliente B2B descobrir que o status de um pedido mudou é consultar `GET /orders`
repetidamente, o que Marcos descreveu como integração lenta e cara para o cliente (`[09:00]`).

O problema técnico não é de transporte HTTP, é de **atomicidade**. Em
`src/modules/orders/order.service.ts`, o método `changeStatus` (linha 126) roda inteiro dentro de
`this.prisma.$transaction` (linha 131): valida a existência da order, bloqueia transição para o mesmo
status, valida a transição por `canTransition`, debita ou repõe estoque quando aplicável, atualiza a
order (linha 158) e insere em `orderStatusHistory` (linha 159).

Acrescentar uma chamada HTTP nesse bloco significa colocar a disponibilidade de um sistema de
terceiro dentro de uma transação de banco. Bruno descreveu as duas consequências em `[09:04]`:
qualquer cliente lento trava mudanças de status de outros pedidos, e a falha do cliente não tem
tratamento possível, porque dar rollback numa transição de pedido por causa de uma notificação
externa não é aceitável.

A solução adotada é o **padrão Outbox** ([ADR-001](adrs/ADR-001-outbox-no-mysql.md)): a transação que
muda o status também insere o evento em uma tabela de saída, e um **worker em processo separado**
([ADR-002](adrs/ADR-002-worker-separado-em-polling.md)) faz as chamadas HTTP fora do caminho crítico.

### Atores

| Ator | Papel no fluxo |
| --- | --- |
| Usuário operador da API | autenticado por JWT, muda o status do pedido e administra os cadastros de webhook |
| Processo da API (`src/server.ts`) | insere o evento na outbox dentro da transação e expõe o CRUD de configuração |
| Processo do worker (`src/worker.ts` **(novo)**) | lê a outbox por polling, assina e entrega, agenda retry e move para a DLQ |
| Endpoint HTTP do cliente B2B | recebe o `POST` assinado e responde `2xx` ou falha |
| Usuário com role `ADMIN` | reprocessa manualmente eventos da dead letter queue (`[09:36]` Sofia e Larissa) |

### Limites do escopo técnico

O fluxo é **outbound apenas**: a plataforma envia para o cliente e não recebe nada dele além da
resposta HTTP da própria entrega (`[09:02]` Marcos). Não há endpoint de recebimento de webhook, e o
sistema não consome eventos externos.

---

## 2. Objetivos técnicos

Cada objetivo vem com a medida ou o invariante que permite verificá-lo. Objetivo sem forma de
verificação não entra nesta lista.

| # | Objetivo | Medida ou invariante | Origem |
| --- | --- | --- | --- |
| OT-01 | Nunca existir status alterado sem evento correspondente registrado | a inserção na outbox roda dentro de `prisma.$transaction`; falha na inserção provoca rollback da mudança de status | `[09:06]` Diego, `[09:40]` Bruno |
| OT-02 | Não aumentar a superfície de falha da transação de pedidos por causa de terceiros | nenhuma chamada de rede dentro de `changeStatus`; a única escrita acrescentada é local ao MySQL | `[09:04]` Bruno, `[09:06]` Diego |
| OT-03 | Entregar dentro do teto declarado pelo cliente no caminho feliz | espera máxima de 2 segundos pelo próximo ciclo de polling, dentro do limite de 10 segundos declarado como "tempo real" | `[09:02]` Marcos, `[09:09]` Diego, `[09:10]` Larissa |
| OT-04 | Sobreviver a indisponibilidade prolongada do cliente sem perder o evento | 5 tentativas com backoff 1m, 5m, 30m, 2h e 12h, cobrindo aproximadamente 15 horas, e DLQ persistida depois disso | `[09:17]` Diego |
| OT-05 | Permitir que o cliente comprove origem e integridade de cada requisição | todo envio carrega `X-Signature` com HMAC-SHA256 do corpo, calculado com a secret daquele endpoint | `[09:20]`, `[09:21]` Sofia |
| OT-06 | Tornar a duplicata detectável pelo cliente | o `X-Event-Id` é o mesmo em todas as tentativas do mesmo evento, inclusive no replay da DLQ | `[09:25]` Diego |
| OT-07 | O evento refletir o estado do pedido no instante da transição | o corpo é renderizado e gravado na inserção, não no envio | `[09:52]` Larissa |
| OT-08 | Não introduzir padrão novo na codebase | o módulo usa a mesma divisão de arquivos de `src/modules/customers/`, os erros estendem `AppError` e são serializados por `src/middlewares/error.middleware.ts` sem alteração | `[09:27]` a `[09:30]` |

---

## 3. Escopo e exclusões

### Incluído nesta entrega

1. Quatro tabelas novas no MySQL: `webhook_endpoints`, `webhook_outbox`, `webhook_deliveries` e
   `webhook_dead_letter`, mais a migration correspondente **(nova)**.
2. Módulo `src/modules/webhooks/` **(novo)**, no padrão de cinco arquivos da codebase (`[09:27]` Bruno).
3. Função `publishWebhookEvent(tx, order, fromStatus, toStatus)` chamada de dentro da transação de
   `changeStatus` (`[09:41]` Bruno, aceita por Diego no mesmo minuto).
4. Entry-point `src/worker.ts` **(novo)** e script `npm run worker` **(novo)** (`[09:11]` Larissa).
5. Sete endpoints HTTP: CRUD de configuração, rotação de secret, histórico de entregas e replay
   administrativo da DLQ.
6. Assinatura HMAC-SHA256 com secret por endpoint e rotação com grace period de 24 horas
   (`[09:20]` a `[09:22]` Sofia).
7. Retry com backoff, DLQ e replay manual (`[09:15]` a `[09:18]` Diego).
8. Métricas, logs estruturados via Pino e correlação por `event_id`.

### Excluído

Todos os itens abaixo foram **descartados ou adiados na própria reunião**. Nenhum deles é
funcionalidade prevista.

| Item | Situação | Origem |
| --- | --- | --- |
| Alerta por e-mail ao cliente quando o webhook dele falha | adiado para a próxima fase, depois de medir o impacto | `[09:37]` Larissa |
| Dashboard ou painel visual para o cliente | descartado desta entrega, é projeto do time de frontend | `[09:40]` Larissa |
| Rate limiting de saída por cliente | em aberto, "observar e decidir depois" | `[09:39]` Larissa |
| Arquivamento das linhas já entregues da outbox | fora do escopo desta feature | `[09:08]` Diego |
| Endurecimento das permissões do CRUD de configuração | adiado, por enquanto qualquer role autenticada | `[09:37]` Sofia |
| Múltiplos workers em paralelo | futuro, "problema do futuro, não agora" | `[09:13]` Diego |
| Webhooks de entrada, do cliente para a plataforma | fora de escopo por definição | `[09:02]` Marcos |
| Circuit breaker por endpoint do cliente | não discutido na reunião; a resiliência prevista é timeout, retry com backoff e DLQ | seção 6.3 |

---

## 4. Modelo de dados e fluxos detalhados

### 4.1 Modelo de dados

Quatro modelos novos em `prisma/schema.prisma`. As convenções seguem o que já existe no arquivo:
PK `String @id @default(uuid()) @db.Char(36)` como nos seis modelos de domínio, `createdAt` com
`@default(now())`, `updatedAt` com `@updatedAt`, `@@map` em snake_case e índices declarados com
`@@index`. A PK em UUID foi confirmada por Larissa em `[09:51]`.

#### `webhook_endpoints` (modelo `WebhookEndpoint`) **(novo)**

Bruno enumerou o conteúdo desta tabela em `[09:21]`: url, secret, `customer_id` e estado ativo.

| Campo | Tipo | Notas | Origem |
| --- | --- | --- | --- |
| `id` | `String @id @default(uuid()) @db.Char(36)` | vai no header `X-Webhook-Id` | `[09:44]` Sofia |
| `customerId` | `String @db.Char(36)` | **não vem do JWT**, chega no body ou no path | `[09:32]` Bruno, `[09:32]` Larissa |
| `url` | `String @db.VarChar(500)` | obrigatoriamente `https` | `[09:23]` Sofia |
| `secret` | `String @db.VarChar(64)` | gerada pela plataforma, nunca informada pelo cliente | `[09:31]` Marcos |
| `previousSecret` | `String? @db.VarChar(64)` | preenchida na rotação | `[09:21]` Sofia |
| `previousSecretExpiresAt` | `DateTime?` | `rotatedAt + 24h` | `[09:21]` Sofia |
| `subscribedStatuses` | `Json` | lista de `OrderStatus` que este endpoint quer receber | `[09:33]` Marcos e Bruno |
| `active` | `Boolean @default(true)` | endpoint inativo não recebe entrega | `[09:21]` Bruno |
| `createdAt` / `updatedAt` | `DateTime` | convenção de `prisma/schema.prisma` | `prisma/schema.prisma` |

Índices: `@@index([customerId])` e `@@index([active])`, seguindo o padrão de `Order`, que já indexa
`customerId`, `status` e `createdAt`.

#### `webhook_outbox` (modelo `WebhookOutbox`) **(novo)**

| Campo | Tipo | Notas | Origem |
| --- | --- | --- | --- |
| `id` | `String @id @default(uuid()) @db.Char(36)` | **é o `event_id`**, gerado na inserção e enviado em `X-Event-Id` | `[09:25]` Diego, `[09:51]` Larissa |
| `webhookEndpointId` | `String @db.Char(36)` | uma linha por par evento e endpoint | `[09:44]` Sofia |
| `orderId` | `String @db.Char(36)` | referência ao pedido de origem | `[09:43]` Diego |
| `eventType` | `String @db.VarChar(50)` | `order.status_changed` | `[09:43]` Diego |
| `fromStatus` / `toStatus` | `OrderStatus?` / `OrderStatus` | reusa o enum existente; `fromStatus` é opcional como em `OrderStatusHistory` | `src/modules/orders/order.status.ts` |
| `payload` | `Json` | snapshot renderizado na inserção | `[09:52]` Larissa |
| `status` | `WebhookEventStatus` | `PENDING`, `PROCESSING`, `DELIVERED`, `FAILED` | `[09:08]` Diego |
| `attemptCount` | `Int @default(0)` | usado para escolher o próximo intervalo de backoff | `[09:17]` Diego |
| `nextAttemptAt` | `DateTime @default(now())` | o worker só lê linhas com `nextAttemptAt <= now()` | derivado de `[09:15]` e `[09:17]` |
| `lastError` | `String? @db.VarChar(500)` | último motivo de falha | `[09:18]` Diego |
| `createdAt` / `updatedAt` | `DateTime` | `createdAt` define a ordem de leitura | `[09:08]`, `[09:12]` Diego |

Índices: `@@index([status, nextAttemptAt])` e `@@index([createdAt])`.

> **Derivação sinalizada.** Diego pediu índice "no campo de status e em `created_at`" (`[09:08]`).
> O índice composto com `nextAttemptAt` é refinamento deste FDD: a query do worker filtra por status
> **e** por agendamento do retry, e um índice só de status varreria as linhas que ainda estão em
> espera de backoff.

#### `webhook_deliveries` (modelo `WebhookDelivery`) **(novo)**

Marcos definiu o conteúdo em `[09:34]`: sucesso ou falha, payload, response e tempo de resposta.

| Campo | Tipo | Notas |
| --- | --- | --- |
| `id` | `String @id @default(uuid()) @db.Char(36)` | uma linha por tentativa, não por evento |
| `webhookEndpointId` | `String @db.Char(36)` | usado pelo filtro de `GET /webhooks/:id/deliveries` |
| `eventId` | `String @db.Char(36)` | igual a `webhook_outbox.id`, é a chave de correlação |
| `attemptNumber` | `Int` | 1 a 5 |
| `success` | `Boolean` | resposta com status `2xx` |
| `requestPayload` | `Json` | exatamente o corpo enviado |
| `responseStatus` | `Int?` | nulo quando houve timeout ou erro de conexão |
| `responseBody` | `String? @db.Text` | truncado, ver seção 7.2 |
| `durationMs` | `Int` | tempo de resposta pedido em `[09:34]` |
| `errorCode` | `String? @db.VarChar(50)` | código `WEBHOOK_*` da falha, ver seção 6 |
| `createdAt` | `DateTime @default(now())` | ordenação do histórico |

Índice: `@@index([webhookEndpointId, createdAt])`, que serve diretamente a consulta das últimas 100
entregas.

#### `webhook_dead_letter` (modelo `WebhookDeadLetter`) **(novo)**

Diego definiu em `[09:18]`: payload, motivo da falha e timestamp, em tabela separada para manter
limpa a leitura da outbox principal e servir de evidência para debug e reprocessamento.

| Campo | Tipo | Notas | Origem |
| --- | --- | --- | --- |
| `id` | `String @id @default(uuid()) @db.Char(36)` | é o `:id` do endpoint de replay | `[09:35]` Diego |
| `eventId` | `String @unique @db.Char(36)` | aponta para a linha da outbox, que continua existindo | `[09:18]` Diego |
| `webhookEndpointId` | `String @db.Char(36)` | endpoint que esgotou as tentativas | `[09:18]` Diego |
| `payload` | `Json` | o mesmo snapshot, copiado | `[09:18]` Diego |
| `failureReason` | `String @db.VarChar(500)` | motivo da última falha | `[09:18]` Diego |
| `attemptCount` | `Int` | sempre 5 na criação | `[09:17]` Diego |
| `createdAt` | `DateTime @default(now())` | timestamp pedido por Diego | `[09:18]` Diego |
| `replayedAt` | `DateTime?` | preenchido no replay | derivado de `[09:36]` Sofia |
| `replayedByUserId` | `String? @db.Char(36)` | quem executou o replay | derivado de `[09:36]` Sofia |

> **Derivação sinalizada.** Sofia exigiu em `[09:36]` que o endpoint de admin "logue quem fez o
> replay, para auditoria". O log é obrigatório e está na seção 7.2. As duas colunas acima são
> acréscimo deste FDD para tornar a auditoria consultável por SQL, e não apenas por busca em log.

#### Máquina de estados do evento na outbox

Os quatro estados são exatamente os que Diego enumerou em `[09:08]`.

```mermaid
stateDiagram-v2
    [*] --> PENDING: inserção na transação de changeStatus
    PENDING --> PROCESSING: worker seleciona o lote
    PROCESSING --> DELIVERED: resposta 2xx
    PROCESSING --> PENDING: falha e attemptCount < 5, nextAttemptAt = agora + backoff
    PROCESSING --> FAILED: falha e attemptCount = 5, copia para webhook_dead_letter
    PENDING --> FAILED: endpoint removido, sem cópia para a DLQ
    FAILED --> PENDING: replay manual por ADMIN, attemptCount volta a 0
    DELIVERED --> [*]
```

A linha da outbox **não é apagada** ao ir para a dead letter. Isso preserva a unicidade do
`event_id` e permite que o replay reuse a mesma linha, o que sustenta o invariante OT-06: o
`X-Event-Id` continua o mesmo depois do replay, e o cliente que já processou aquele evento consegue
deduplicar. A leitura da outbox continua limpa porque a query do worker filtra por
`status = PENDING`, atendendo ao motivo dado por Diego em `[09:18]`.

### 4.2 Fluxo principal: da transição do pedido à entrega

```mermaid
sequenceDiagram
    autonumber
    participant OP as Operador
    participant API as API (order.service)
    participant DB as MySQL
    participant W as Worker (processo separado)
    participant C as Endpoint do cliente

    OP->>API: PATCH /api/v1/orders/:id/status
    activate API
    Note over API,DB: prisma.$transaction
    API->>DB: update orders + insert order_status_history
    API->>DB: publishWebhookEvent(tx, order, from, to)
    DB-->>API: commit
    deactivate API
    API-->>OP: 200 OK

    loop a cada 2 segundos
        W->>DB: select PENDING com nextAttemptAt <= now, ordenado por createdAt
        DB-->>W: lote de eventos
        W->>DB: update status = PROCESSING
        W->>W: calcula HMAC-SHA256 do corpo
        W->>C: POST url, 5 headers, timeout de 10s
        alt resposta 2xx
            C-->>W: 200
            W->>DB: insert webhook_deliveries (success) + status = DELIVERED
        else falha, timeout ou status diferente de 2xx
            C-->>W: erro
            W->>DB: insert webhook_deliveries (failure)
            W->>DB: attemptCount++ e reagenda ou move para a DLQ
        end
    end
```

#### Passo a passo da inserção na outbox

Executado inteiramente dentro da transação já existente em `src/modules/orders/order.service.ts`.

1. `changeStatus` conclui a parte que já existe hoje: validação da transição por `canTransition`,
   ajuste condicional de estoque, `tx.order.update` (linha 158) e `tx.orderStatusHistory.create`
   (linha 159).
2. Ainda dentro do callback da transação, chama
   `publishWebhookEvent(tx, order, fromStatus, toStatus)` (`[09:41]` Bruno).
3. A função consulta `webhook_endpoints` onde `customerId = order.customerId`, `active = true` e
   `subscribedStatuses` contém `toStatus`.
4. **Se a lista vier vazia, nada é inserido e a função retorna zero.** O filtro é aplicado na
   inserção e não no envio, exatamente como Bruno propôs e Diego concordou em `[09:34]`: se nenhum
   webhook do customer quer aquele status, a linha nem chega a existir.
5. Para cada endpoint da lista, renderiza o payload (seção 5.1) e insere uma linha em
   `webhook_outbox` com `status = PENDING`, `attemptCount = 0` e `nextAttemptAt = now()`.
6. Se o payload renderizado ultrapassar 64 KB, a função lança `WebhookPayloadTooLargeError`
   (`[09:24]` Diego e Larissa). Ver a consequência disso na seção 6.2.
7. Qualquer exceção lançada aqui propaga e provoca **rollback de toda a transação**, incluindo a
   mudança de status. É consequência intencional: "não pode ter caso de status mudar e evento não
   sair" (`[09:40]` Bruno), reforçado por Diego em `[09:41]`.

#### Passo a passo do ciclo do worker

Um único processo, uma única instância (`[09:12]` Diego).

1. A cada 2 segundos (`[09:09]` Diego), seleciona de `webhook_outbox` as linhas com
   `status = PENDING` e `nextAttemptAt <= now()`, ordenadas por `createdAt` crescente, limitadas ao
   tamanho do lote. Ler pelos mais antigos é o que dá a ordenação por `order_id` descrita por Diego
   em `[09:12]`.
2. Marca o lote como `PROCESSING`.
3. Para cada evento: carrega o `webhook_endpoints` correspondente, serializa o `payload` gravado e
   calcula a assinatura (seção 5.2).
4. Executa `POST` na `url` do endpoint com os cinco headers da seção 5.2 e timeout de 10 segundos
   (`[09:42]` Diego).
5. Grava uma linha em `webhook_deliveries` com o resultado, o corpo enviado, o status e o corpo da
   resposta e a duração.
6. Resposta `2xx` marca o evento como `DELIVERED`. Qualquer outro desfecho entra no fluxo de falha.

### 4.3 Fluxos alternativos e de exceção

#### Falha de entrega e agendamento do retry

Contam como falha: status HTTP fora da faixa `2xx`, erro de conexão e estouro do timeout de 10
segundos (`[09:42]` Diego).

| `attemptCount` após a falha | Próxima ação | Espera até a próxima tentativa |
| --- | --- | --- |
| 1 | volta para `PENDING` | 1 minuto |
| 2 | volta para `PENDING` | 5 minutos |
| 3 | volta para `PENDING` | 30 minutos |
| 4 | volta para `PENDING` | 2 horas |
| 5 | volta para `PENDING` | 12 horas |
| 5 tentativas executadas e a última falhou | `FAILED` e cópia para `webhook_dead_letter` | não há nova tentativa automática |

A progressão é literal de `[09:17]` Diego, e a janela total é de aproximadamente 15 horas entre a
primeira falha e a última tentativa, aceita por Marcos no mesmo minuto.

#### Replay a partir da dead letter queue

1. `POST /api/v1/admin/webhooks/dead-letter/:id/replay` com JWT de role `ADMIN`, validado pelo
   `requireRole` existente em `src/middlewares/auth.middleware.ts` (linha 49), conforme fechado em
   `[09:36]` por Sofia e Larissa.
2. Carrega a linha de `webhook_dead_letter`. Se não existir, retorna `WEBHOOK_DEAD_LETTER_NOT_FOUND`.
3. Atualiza a linha original da outbox: `status = PENDING`, `attemptCount = 0`,
   `nextAttemptAt = now()`. É o "recoloca na outbox como pendente" de `[09:18]` Diego.
4. Preenche `replayedAt` e `replayedByUserId` e emite o log `webhook_dead_letter_replayed` com o id
   do usuário, atendendo à exigência de auditoria de `[09:36]` Sofia.
5. O evento volta ao ciclo normal do worker no próximo polling, **com o mesmo `event_id`**.

#### Rotação de secret com grace period

1. `POST /api/v1/webhooks/:id/rotate-secret` gera uma secret nova.
2. A secret atual passa para `previousSecret`, com `previousSecretExpiresAt = now() + 24h`.
3. **Durante as 24 horas seguintes, cada entrega leva duas assinaturas** no header `X-Signature`,
   separadas por vírgula: a calculada com a secret nova e a calculada com a anterior. O cliente
   valida contra qualquer uma das duas, o que é a leitura literal de "a antiga fica válida por 24
   horas em paralelo" (`[09:21]` Sofia).
4. Expirado o prazo, `previousSecret` e `previousSecretExpiresAt` são zerados e o header volta a
   carregar uma assinatura só. "Depois disso, a antiga morre" (`[09:21]` Sofia).

> **Derivação sinalizada.** A reunião fechou o comportamento (duas secrets válidas em paralelo por
> 24 horas) mas não o formato de transporte das duas assinaturas. O header com dois valores
> separados por vírgula é escolha deste FDD. A alternativa seria um header adicional identificando a
> versão da secret, que não foi discutida.

### 4.4 Parâmetros configuráveis

Todos entram como variáveis de ambiente validadas na extensão de `src/config/env.ts`, que hoje já
valida `PORT`, `LOG_LEVEL`, `DATABASE_URL`, `JWT_SECRET` e `JWT_EXPIRES_IN` com Zod.

| Parâmetro | Default | Origem do valor |
| --- | --- | --- |
| `WEBHOOK_POLL_INTERVAL_MS` | `2000` | `[09:09]` Diego |
| `WEBHOOK_HTTP_TIMEOUT_MS` | `10000` | `[09:42]` Diego |
| `WEBHOOK_MAX_ATTEMPTS` | `5` | `[09:15]` e `[09:17]` Diego |
| `WEBHOOK_BACKOFF_SCHEDULE` | `60,300,1800,7200,43200` (segundos) | `[09:17]` Diego |
| `WEBHOOK_MAX_PAYLOAD_BYTES` | `65536` | `[09:24]` Diego e Larissa |
| `WEBHOOK_SECRET_GRACE_HOURS` | `24` | `[09:21]` Sofia |
| `WEBHOOK_DELIVERY_HISTORY_LIMIT` | `100` | `[09:34]` Marcos |
| `WEBHOOK_BATCH_SIZE` | `50` | **proposto por este FDD.** A reunião definiu apenas "batch pequeno" (`[09:08]` Diego), sem número |

---

## 5. Contratos públicos

O prefixo `/api/v1` é o que `src/app.ts` já monta em `app.use('/api/v1', buildApiRouter(controllers))`.
Todas as rotas do módulo passam por `authenticate`, aplicado ao router inteiro, no mesmo padrão de
`src/modules/orders/order.routes.ts`, e por `validate` de `src/middlewares/validate.middleware.ts`.

Autorização, conforme fechado na reunião: o CRUD de configuração aceita qualquer role autenticada por
enquanto (`[09:37]` Sofia), e apenas o replay da DLQ exige `ADMIN` (`[09:36]` Larissa).

### 5.1 Contrato de saída: o evento entregue ao cliente

Este é o contrato mais importante do módulo, porque é o único que atravessa a fronteira da
plataforma.

**Requisição enviada pelo worker**

```
POST https://cliente.exemplo.com.br/webhooks/pedidos
Content-Type: application/json
X-Event-Id: 8f1c2a5e-3d47-4a19-9b02-6c7e5f8d1a03
X-Webhook-Id: 1b9d4c77-2f0a-4b6e-8c31-9a5d7e2f4b18
X-Signature: sha256=6b3a1f...c92d
X-Timestamp: 2026-08-07T13:42:11.482Z
```

```json
{
  "event_id": "8f1c2a5e-3d47-4a19-9b02-6c7e5f8d1a03",
  "event_type": "order.status_changed",
  "timestamp": "2026-08-07T13:42:11.482Z",
  "order_id": "3c9a7b21-5e84-4f13-a6d0-8b2c1e9f7d45",
  "order_number": "ORD-000431",
  "from_status": "PAID",
  "to_status": "PROCESSING",
  "customer_id": "d4e8f012-7a3b-4c95-b1e6-2f8a0d5c3719",
  "total_cents": 189900
}
```

A lista de campos é literal de `[09:43]` Diego. Todos existem no modelo `Order` de
`prisma/schema.prisma`: `id`, `orderNumber`, `customerId`, `status` e `totalCents`. O formato de
`order_number` é o gerado hoje em `src/modules/orders/order.service.ts` linha 253,
`ORD-` seguido de seis dígitos.

**Os `items` do pedido não são enviados**, para não inflar o payload. O cliente que precisar do
detalhe consulta `GET /orders/:id` depois (`[09:43]` Diego, confirmado por Bruno em `[09:44]`).

**Resposta esperada do cliente**

| Faixa | Interpretação |
| --- | --- |
| `2xx` | entrega bem sucedida, evento marcado como `DELIVERED` |
| qualquer outra | falha, entra no fluxo de retry da seção 4.3 |
| sem resposta em 10 segundos | falha por timeout (`[09:42]` Diego) |

O corpo da resposta não é interpretado, apenas registrado em `webhook_deliveries.responseBody` para
o histórico pedido em `[09:34]`.

### 5.2 Semântica dos headers de entrega

Conjunto fechado em `[09:44]` e `[09:45]`. São cinco headers, e não apenas a assinatura mencionada
por Sofia em `[09:20]`.

| Header | Conteúdo | Para que serve | Origem |
| --- | --- | --- | --- |
| `X-Event-Id` | UUID do evento, igual a `webhook_outbox.id` | deduplicação do lado do cliente, estável entre tentativas e replays | `[09:25]`, `[09:44]` Diego |
| `X-Signature` | `sha256=<hex>`, HMAC-SHA256 do corpo bruto com a secret do endpoint | prova de origem e de integridade | `[09:20]` Sofia, `[09:44]` Diego |
| `X-Timestamp` | instante do envio, ISO 8601 | permite ao cliente detectar replay attack | `[09:44]` Diego |
| `X-Webhook-Id` | `webhook_endpoints.id` | cliente com vários cadastros identifica qual disparou | `[09:44]` Sofia, aceito `[09:45]` Diego |
| `Content-Type` | `application/json` | formato do corpo | `[09:44]` Diego |

A assinatura é calculada sobre **o corpo exatamente como serializado e enviado**, byte a byte. Durante
o grace period de rotação o header carrega dois valores separados por vírgula
(`sha256=<nova>,sha256=<anterior>`), conforme a seção 4.3.

### 5.3 Contrato interno: `publishWebhookEvent`

```ts
// src/modules/webhooks/webhook.publisher.ts (novo)
export async function publishWebhookEvent(
  tx: Prisma.TransactionClient,
  order: Order,
  fromStatus: OrderStatus,
  toStatus: OrderStatus,
): Promise<number>; // quantidade de eventos inseridos, zero quando nenhum endpoint assina o status
```

Assinatura proposta por Bruno em `[09:41]` e aceita por Diego no mesmo minuto: uma função que recebe
o `tx` client da transação em curso, em vez de injetar um repository inteiro no `OrderService`.

### 5.4 Endpoints HTTP

#### 1. `POST /api/v1/webhooks`

Cadastra um endpoint de webhook. A secret é gerada pela plataforma e devolvida **apenas nesta
resposta** (`[09:31]` Marcos).

Requisição:

```json
{
  "customer_id": "d4e8f012-7a3b-4c95-b1e6-2f8a0d5c3719",
  "url": "https://cliente.exemplo.com.br/webhooks/pedidos",
  "subscribed_statuses": ["SHIPPED", "DELIVERED"]
}
```

Resposta `201 Created`:

```json
{
  "id": "1b9d4c77-2f0a-4b6e-8c31-9a5d7e2f4b18",
  "customer_id": "d4e8f012-7a3b-4c95-b1e6-2f8a0d5c3719",
  "url": "https://cliente.exemplo.com.br/webhooks/pedidos",
  "subscribed_statuses": ["SHIPPED", "DELIVERED"],
  "secret": "whsec_9f3a71c48b2e5d06a1f7c39b84e2d5a0",
  "active": true,
  "created_at": "2026-08-07T13:40:02.115Z"
}
```

| Status | Quando |
| --- | --- |
| `201` | cadastro criado |
| `400` | corpo reprovado pelo schema Zod, código `VALIDATION_ERROR` |
| `401` | sem JWT válido |
| `422` | `WEBHOOK_INVALID_URL`, quando a URL não é `https` |

O `customer_id` vem **no corpo**, não do JWT. O token do sistema é do usuário operador e não carrega
`customer_id`, o que Bruno apontou e Larissa fechou em `[09:32]`. O código confirma: o
`JwtPayload` de `src/middlewares/auth.middleware.ts` (linha 19) tem apenas `sub`, `email` e `role`.

Os valores aceitos em `subscribed_statuses` são os do enum `OrderStatus` de `prisma/schema.prisma`,
cujas transições válidas estão em `src/modules/orders/order.status.ts`.

#### 2. `GET /api/v1/webhooks?customer_id=<uuid>`

Lista os webhooks de um customer (`[09:33]` Bruno).

Requisição, sem corpo:

```http
GET /api/v1/webhooks?customer_id=d4e8f012-7a3b-4c95-b1e6-2f8a0d5c3719 HTTP/1.1
Authorization: Bearer <jwt>
```

Resposta `200 OK`:

```json
{
  "data": [
    {
      "id": "1b9d4c77-2f0a-4b6e-8c31-9a5d7e2f4b18",
      "customer_id": "d4e8f012-7a3b-4c95-b1e6-2f8a0d5c3719",
      "url": "https://cliente.exemplo.com.br/webhooks/pedidos",
      "subscribed_statuses": ["SHIPPED", "DELIVERED"],
      "active": true,
      "secret_rotated_at": null,
      "created_at": "2026-08-07T13:40:02.115Z"
    }
  ]
}
```

A `secret` **nunca aparece** em listagem ou consulta, apenas na criação e na rotação.

| Status | Quando |
| --- | --- |
| `200` | lista devolvida, possivelmente vazia |
| `400` | `customer_id` ausente ou fora do formato UUID |
| `401` | sem JWT válido |

#### 3. `PATCH /api/v1/webhooks/:id`

Edita url, lista de status assinados ou estado ativo (`[09:33]` Bruno).

Requisição:

```json
{
  "subscribed_statuses": ["PAID", "SHIPPED", "DELIVERED"],
  "active": false
}
```

Resposta `200 OK`:

```json
{
  "id": "1b9d4c77-2f0a-4b6e-8c31-9a5d7e2f4b18",
  "customer_id": "d4e8f012-7a3b-4c95-b1e6-2f8a0d5c3719",
  "url": "https://cliente.exemplo.com.br/webhooks/pedidos",
  "subscribed_statuses": ["PAID", "SHIPPED", "DELIVERED"],
  "active": false,
  "secret_rotated_at": null,
  "updated_at": "2026-08-07T14:02:47.331Z"
}
```

Todos os campos são opcionais no corpo, e a `secret` não é editável: ela só muda pela rotação do item
5. Um endpoint com `active = false` continua cadastrado e deixa de receber entregas.

| Status | Quando |
| --- | --- |
| `200` | atualizado |
| `404` | `WEBHOOK_NOT_FOUND` |
| `422` | `WEBHOOK_INVALID_URL`, se a nova URL não for `https` |

#### 4. `DELETE /api/v1/webhooks/:id`

Remove o cadastro (`[09:33]` Bruno).

Requisição, sem corpo:

```http
DELETE /api/v1/webhooks/1b9d4c77-2f0a-4b6e-8c31-9a5d7e2f4b18 HTTP/1.1
Authorization: Bearer <jwt>
```

Responde `204 No Content` sem corpo, ou `404` com `WEBHOOK_NOT_FOUND`.

> **Derivação sinalizada.** A reunião pediu o `DELETE` mas não discutiu o efeito dele sobre eventos
> que já estão na outbox. Resolução adotada, com o motivo:
>
> - o cadastro é removido de fato, e com ele a secret. Sem secret não há como assinar, e INV-03
>   proíbe enviar sem assinatura;
> - os eventos daquele endpoint ainda pendentes passam para `FAILED` com
>   `lastError = 'webhook endpoint deleted'` e **não** são copiados para a dead letter queue, porque
>   não existe destino para onde reprocessá-los;
> - as linhas de `webhook_outbox`, `webhook_deliveries` e `webhook_dead_letter` **permanecem** como
>   histórico. É por isso que `webhookEndpointId` é coluna simples nessas três tabelas, sem
>   `@relation` com `onDelete: Cascade`, ao contrário do que `OrderItem` faz com `Order` em
>   `prisma/schema.prisma`. O histórico de entregas precisa sobreviver à remoção do cadastro.
>
> Um cliente que queira apenas interromper as entregas sem perder o cadastro usa
> `PATCH` com `active = false`.

#### 5. `POST /api/v1/webhooks/:id/rotate-secret`

Gera uma secret nova e coloca a anterior em grace period de 24 horas (`[09:21]` Sofia).

Requisição, sem corpo:

```http
POST /api/v1/webhooks/1b9d4c77-2f0a-4b6e-8c31-9a5d7e2f4b18/rotate-secret HTTP/1.1
Authorization: Bearer <jwt>
```

Resposta `200 OK`:

```json
{
  "id": "1b9d4c77-2f0a-4b6e-8c31-9a5d7e2f4b18",
  "secret": "whsec_0c72e5a19d3f486b8a04e7c25f1b93d6",
  "previous_secret_expires_at": "2026-08-08T13:55:40.220Z"
}
```

| Status | Quando |
| --- | --- |
| `200` | secret rotacionada, a anterior vale até `previous_secret_expires_at` |
| `404` | `WEBHOOK_NOT_FOUND` |
| `409` | `WEBHOOK_ENDPOINT_INACTIVE`, rotação em endpoint desativado |

#### 6. `GET /api/v1/webhooks/:id/deliveries`

Histórico das últimas 100 entregas, com sucesso ou falha, payload, resposta e tempo de resposta
(`[09:34]` Marcos).

Requisição, sem corpo:

```http
GET /api/v1/webhooks/1b9d4c77-2f0a-4b6e-8c31-9a5d7e2f4b18/deliveries HTTP/1.1
Authorization: Bearer <jwt>
```

Resposta `200 OK`:

```json
{
  "data": [
    {
      "event_id": "8f1c2a5e-3d47-4a19-9b02-6c7e5f8d1a03",
      "attempt_number": 2,
      "success": true,
      "response_status": 200,
      "response_body": "{\"received\":true}",
      "duration_ms": 412,
      "error_code": null,
      "created_at": "2026-08-07T13:47:19.004Z"
    },
    {
      "event_id": "8f1c2a5e-3d47-4a19-9b02-6c7e5f8d1a03",
      "attempt_number": 1,
      "success": false,
      "response_status": null,
      "response_body": null,
      "duration_ms": 10000,
      "error_code": "WEBHOOK_DELIVERY_TIMEOUT",
      "created_at": "2026-08-07T13:42:21.489Z"
    }
  ]
}
```

| Status | Quando |
| --- | --- |
| `200` | histórico devolvido, ordenado do mais recente para o mais antigo, limitado a 100 |
| `404` | `WEBHOOK_NOT_FOUND` |

#### 7. `POST /api/v1/admin/webhooks/dead-letter/:id/replay`

Reprocessa manualmente um evento da DLQ. Rota proposta literalmente por Diego em `[09:35]`.
**Exige role `ADMIN`**, via `requireRole('ADMIN')` de `src/middlewares/auth.middleware.ts` linha 49
(`[09:36]` Sofia e Larissa).

Requisição, sem corpo:

```http
POST /api/v1/admin/webhooks/dead-letter/8f1c2a5e-3d47-4a19-9b02-6c7e5f8d1a03/replay HTTP/1.1
Authorization: Bearer <jwt de usuário com role ADMIN>
```

Resposta `202 Accepted`:

```json
{
  "event_id": "8f1c2a5e-3d47-4a19-9b02-6c7e5f8d1a03",
  "webhook_id": "1b9d4c77-2f0a-4b6e-8c31-9a5d7e2f4b18",
  "status": "PENDING",
  "replayed_at": "2026-08-07T14:10:33.702Z",
  "replayed_by_user_id": "a70b3c85-1e29-4d67-b0f4-3c8e6a2d9f51"
}
```

| Status | Quando |
| --- | --- |
| `202` | evento recolocado na outbox como pendente, será entregue no próximo ciclo |
| `403` | `FORBIDDEN`, role diferente de `ADMIN`, tratado pelo `requireRole` existente |
| `404` | `WEBHOOK_DEAD_LETTER_NOT_FOUND` |

O status `202` e não `200` porque a operação apenas reenfileira: a entrega em si acontece depois, no
worker.

---

## 6. Erros, exceções e fallback

### 6.1 Matriz de erros

Todos os códigos usam o prefixo `WEBHOOK_`, conforme Bruno propôs em `[09:28]` e Larissa fechou em
`[09:29]`. Todas as classes estendem as classes de `src/shared/errors/http-errors.ts`, que por sua
vez estendem `AppError` de `src/shared/errors/app-error.ts`, passando o código como segundo
argumento, exatamente como `InvalidStatusTransitionError` faz na linha 45 daquele arquivo.

| Código | HTTP | Classe base | Condição | Tratamento | Origem |
| --- | --- | --- | --- | --- | --- |
| `WEBHOOK_NOT_FOUND` | 404 | `AppError` | id de webhook inexistente em `PATCH`, `DELETE`, `rotate-secret` ou `deliveries` | resposta de erro serializada pelo error middleware | `[09:28]` Bruno |
| `WEBHOOK_INVALID_URL` | 422 | `UnprocessableEntityError` | URL cadastrada não usa `https` | cadastro ou edição recusado | `[09:23]` Sofia, `[09:28]` Bruno |
| `WEBHOOK_SECRET_REQUIRED` | não aplicável, erro interno do worker | `AppError` | endpoint sem secret ativa no momento do envio | worker não envia sem assinatura, registra a tentativa como falha e agenda retry | `[09:28]` Bruno, invariante de `[09:19]` Sofia |
| `WEBHOOK_PAYLOAD_TOO_LARGE` | 422 | `UnprocessableEntityError` | payload renderizado acima de 64 KB | ver seção 6.2 | `[09:23]` Sofia, `[09:24]` Diego e Larissa |
| `WEBHOOK_DELIVERY_TIMEOUT` | não aplicável, erro interno do worker | `AppError` | cliente não respondeu em 10 segundos | tratado como falha, agenda retry, gravado em `webhook_deliveries.errorCode` | `[09:42]` Diego |
| `WEBHOOK_MAX_RETRIES_EXCEEDED` | não aplicável, erro interno do worker | `AppError` | quinta tentativa falhou | evento vai para `FAILED` e é copiado para `webhook_dead_letter` | `[09:15]`, `[09:17]` Diego |
| `WEBHOOK_DEAD_LETTER_NOT_FOUND` | 404 | `AppError` | replay de um id inexistente na DLQ | resposta de erro | `[09:35]` Diego |
| `WEBHOOK_ENDPOINT_INACTIVE` | 409 | `ConflictError` | rotação de secret em endpoint com `active = false` | operação recusada; no worker, endpoint inativo não recebe entrega | `[09:21]` Bruno |

Os três códigos marcados como "erro interno do worker" não chegam a virar resposta HTTP para
ninguém, porque o worker não atende requisições. Eles existem como classe de erro para padronizar o
motivo da falha em `webhook_deliveries.errorCode`, em `webhook_dead_letter.failureReason` e nos logs.

> **Tensão resolvida por este FDD.** Sofia classificou a exigência de `https` como "nem decisão
> arquitetural, é só uma validação no schema Zod" (`[09:23]`), enquanto Bruno listou
> `WEBHOOK_INVALID_URL` entre os códigos do módulo (`[09:28]`). Os dois caminhos produzem códigos
> diferentes: uma reprovação no Zod vira `400 VALIDATION_ERROR` pelo `validate.middleware.ts`,
> não `WEBHOOK_INVALID_URL`. A resolução adotada mantém as duas coisas: o schema Zod valida que o
> campo é uma URL bem formada, e o service verifica o protocolo e lança
> `WebhookInvalidUrlError` com código `WEBHOOK_INVALID_URL` e status 422. Assim a regra de prefixo
> fechada por Larissa em `[09:29]` continua valendo para uma condição de negócio do módulo.

### 6.2 Invariantes

| # | Invariante | Consequência prática | Origem |
| --- | --- | --- | --- |
| INV-01 | Não existe mudança de status commitada sem o evento correspondente inserido | falha na inserção da outbox provoca rollback da mudança de status. Isso inclui `WEBHOOK_PAYLOAD_TOO_LARGE`: um pedido cujo payload estoure 64 KB tem a transição recusada com 422 | `[09:40]` Bruno, `[09:41]` Diego |
| INV-02 | O `event_id` é imutável durante todo o ciclo de vida do evento | vale para as 5 tentativas e para o replay da DLQ, que reusa a mesma linha da outbox | `[09:25]` Diego |
| INV-03 | Nenhum corpo sai da plataforma sem assinatura HMAC válida | sem secret utilizável, o worker registra falha em vez de enviar sem assinar | `[09:19]`, `[09:20]` Sofia |
| INV-04 | O corpo entregue é o snapshot do instante da transição | mudanças posteriores no pedido não alteram eventos já enfileirados | `[09:52]` Larissa |
| INV-05 | Um evento só é considerado entregue com resposta `2xx` | qualquer outro desfecho entra no ciclo de retry | `[09:15]`, `[09:42]` Diego |

INV-01 tem um efeito colateral que precisa estar visível para quem for implementar: **o limite de 64
KB deixa de ser apenas um erro do módulo de webhooks e passa a bloquear a transição de status do
pedido**. Dado o payload da seção 5.1, que não inclui os `items`, o cenário é improvável, e foi
exatamente esse o argumento de Diego ao propor o teto: "nenhum evento nosso vai chegar perto disso"
(`[09:24]`). A alternativa seria descartar silenciosamente o evento, o que viola INV-01.

### 6.3 Estratégias de resiliência

| Estratégia | Implementação | Origem |
| --- | --- | --- |
| Timeout | 10 segundos por tentativa, com abortamento da requisição | `[09:42]` Diego |
| Retries | 5 tentativas no total, contando a primeira | `[09:15]`, `[09:17]` Diego |
| Backoff | exponencial não uniforme: 1m, 5m, 30m, 2h, 12h | `[09:17]` Diego |
| Isolamento de falha | worker em processo separado, uma falha de entrega não afeta a API | `[09:11]` Diego |
| Fallback | dead letter queue persistida com replay manual por `ADMIN` | `[09:18]` Diego, `[09:36]` Larissa |
| Shutdown gracioso | ao receber `SIGINT` ou `SIGTERM`, o worker termina o lote corrente, devolve para `PENDING` o que não processou e chama `prisma.$disconnect()`, no padrão de `src/server.ts` | derivado de `src/server.ts` |

**Circuit breaker não faz parte desta entrega.** O prompt de FDD do curso o sugere como estratégia
padrão, mas nada na reunião o discutiu, e adicioná-lo aqui seria criar requisito sem origem. O
comportamento equivalente para um cliente persistentemente fora do ar é dado pela combinação de
backoff crescente e DLQ.

**Não há fallback de canal.** Notificar o cliente por outro meio quando o webhook falha depende do
alerta por e-mail, que Larissa adiou explicitamente para a próxima fase em `[09:37]`.

---

## 7. Observabilidade

### 7.1 Métricas

| Métrica | Tipo | Como é obtida | Por que existe |
| --- | --- | --- | --- |
| Latência de entrega ponta a ponta | histograma | `webhook_deliveries.createdAt` menos `webhook_outbox.createdAt` da entrega bem sucedida | verifica o objetivo OT-03, o teto de 10 segundos de `[09:02]` |
| Duração da chamada HTTP | histograma | `webhook_deliveries.durationMs` | isola a lentidão do cliente da lentidão do worker, e alimenta a discussão de timeout de `[09:42]` |
| Taxa de sucesso por endpoint | proporção | `webhook_deliveries.success` agrupado por `webhookEndpointId` | identifica o cliente com integração quebrada, já que não há alerta por e-mail nesta fase (`[09:37]`) |
| Profundidade da outbox | medidor | contagem de `webhook_outbox` com `status = PENDING` e `nextAttemptAt <= now()` | detecta worker parado ou lote insuficiente |
| Idade do evento pendente mais antigo | medidor | `now()` menos o menor `createdAt` entre os pendentes elegíveis | é o sinal que denuncia atraso antes que o cliente reclame |
| Tamanho da dead letter queue | medidor | contagem de `webhook_dead_letter` sem `replayedAt` | sem esta métrica, evento morto passa despercebido, ver risco R-05 |
| Tentativas por evento entregue | distribuição | `webhook_deliveries.attemptNumber` da entrega bem sucedida | mostra se a progressão de backoff de `[09:17]` está calibrada |
| Duração do ciclo de polling | histograma | tempo de cada iteração do loop de 2 segundos | um ciclo que passa de 2 segundos indica lote grande demais |

### 7.2 Logs

O logger é o Pino já configurado em `src/shared/logger/index.ts`, sem nenhuma biblioteca nova
(`[09:29]` Bruno). O worker reusa a mesma função `createLogger()`, alterando apenas o campo `base`
de `service` para distinguir os dois processos nos logs agregados.

O padrão de evento nomeado como último argumento segue o que o código já faz em `src/server.ts`
(`server_started`, `shutdown_initiated`) e em `src/middlewares/request-logger.middleware.ts`
(`http_request`).

| Evento | Nível | Campos | Origem |
| --- | --- | --- | --- |
| `webhook_event_enqueued` | `info` | `eventId`, `webhookId`, `orderId`, `toStatus`, `requestId` | `[09:06]` Diego |
| `webhook_delivery_attempt` | `info` | `eventId`, `webhookId`, `attemptNumber`, `responseStatus`, `durationMs` | `[09:34]` Marcos |
| `webhook_delivery_failed` | `warn` | `eventId`, `attemptNumber`, `errorCode`, `nextAttemptAt` | `[09:15]` Diego |
| `webhook_moved_to_dead_letter` | `error` | `eventId`, `webhookId`, `failureReason`, `attemptCount` | `[09:18]` Diego |
| `webhook_dead_letter_replayed` | `warn` | `deadLetterId`, `eventId`, `replayedByUserId` | `[09:36]` Sofia |
| `webhook_secret_rotated` | `info` | `webhookId`, `previousSecretExpiresAt`, sem nenhuma secret no corpo do log | `[09:21]`, `[09:22]` |

**Proteção de dado sensível.** A lista `redactPaths` de `src/shared/logger/index.ts` (linhas 4 a 11)
cobre hoje `authorization`, `cookie`, `password`, `passwordHash`, `token` e `accessToken`, e **não
cobre a secret do webhook**. Como Diego relatou em `[09:22]` que já houve cliente que vazou secret em
log de aplicação, a lista precisa ganhar `*.secret`, `*.previousSecret` e
`req.headers["x-signature"]`. Isso é ponto de integração, detalhado na seção 11.

O `responseBody` gravado em `webhook_deliveries` é truncado antes de qualquer log, porque é conteúdo
de terceiro e não tem tamanho garantido.

### 7.3 Tracing e correlação

Não há APM nem tracing distribuído no projeto, e nada disso foi discutido na reunião. Adotar
OpenTelemetry aqui seria decisão sem origem. A correlação é feita por campo, com dois
identificadores que já existem ou passam a existir:

| Identificador | Escopo | Origem |
| --- | --- | --- |
| `requestId` | vida da requisição HTTP na API. Gerado ou reaproveitado do header `X-Request-Id` em `src/middlewares/request-logger.middleware.ts` e exposto na resposta | código existente |
| `eventId` | vida inteira do evento, da inserção na outbox até a entrega ou a DLQ, atravessando os dois processos | `[09:25]` Diego |

O `requestId` da chamada que mudou o status é gravado junto ao log `webhook_event_enqueued`, o que
liga a requisição do operador aos eventos que ela gerou. Do lado do worker, o `eventId` é o campo de
correlação em todos os logs, em `webhook_deliveries`, em `webhook_dead_letter` e no header
`X-Event-Id` que o cliente recebe. Uma investigação de "o cliente diz que não recebeu" se resolve
com uma busca por `eventId`, do log da API até a resposta do endpoint dele.

### 7.4 Painéis e alertas mínimos

Os painéis abaixo são **internos, do time de plataforma**, construídos sobre as métricas da seção
7.1. Não têm relação com o painel visual para o cliente, que Larissa descartou desta entrega em
`[09:40]`: o cliente enxerga o próprio histórico apenas por `GET /webhooks/:id/deliveries`.

| Painel ou alerta | Condição sugerida |
| --- | --- |
| Profundidade da outbox | alertar quando a idade do pendente mais antigo elegível passar de 60 segundos, o que indica worker parado |
| Dead letter queue | alertar em qualquer inserção nova, já que não existe aviso automático para o cliente nesta fase (`[09:37]`, `[09:40]`) |
| Taxa de sucesso por endpoint | painel por cliente, para sustentar a conversa comercial antes que o cliente reclame |
| Heartbeat do worker | ausência do log de ciclo por mais de 30 segundos indica processo derrubado |

Os limiares acima são propostos por este FDD. A reunião não definiu valores de alerta.

---

## 8. Dependências e compatibilidade

### 8.1 Dependências

Nenhuma dependência nova é necessária. Todas as versões abaixo são as declaradas em `package.json`.

| Componente | Versão mínima | Observações |
| --- | --- | --- |
| Node.js | `>=20` (campo `engines`) | o `fetch` nativo e `AbortSignal.timeout` cobrem a chamada com timeout de 10 segundos sem cliente HTTP novo |
| `node:crypto` | nativo do runtime | `createHmac('sha256', secret)` implementa a assinatura de `[09:20]` e a geração de secret aleatória |
| `@prisma/client` e `prisma` | `5.22.0` | modelos novos e uma migration; o worker abre a própria instância via `createPrismaClient()` de `src/config/database.ts` |
| MySQL | o mesmo banco já usado | nenhuma instância nova, é o argumento central contra Redis de `[09:07]` |
| `express` | `4.21.1` | apenas as rotas novas do módulo |
| `zod` | `3.23.8` | schemas do módulo, no padrão de `src/middlewares/validate.middleware.ts` |
| `pino` | `9.5.0` | logs dos dois processos |
| `jsonwebtoken` | `9.0.2` | reuso do `authenticate` e do `requireRole` existentes |
| `uuid` | `11.0.3` | já é dependência direta, usada em `src/middlewares/request-logger.middleware.ts` |
| `vitest` | `2.1.4` | testes, no padrão de `tests/orders.test.ts` |

A ausência de infraestrutura nova é requisito e não coincidência: Larissa e Diego descartaram Redis
Streams em `[09:07]` justamente pelo custo de operação para um time pequeno.

### 8.2 Compatibilidade

| Garantia | Detalhe |
| --- | --- |
| Contrato HTTP existente | nenhum endpoint atual muda de assinatura, de payload ou de status code. O módulo só acrescenta rotas sob `/api/v1/webhooks` e `/api/v1/admin/webhooks` |
| Comportamento de `changeStatus` | a resposta e os erros do endpoint `PATCH /orders/:id/status` continuam iguais no caminho feliz. A única mudança observável é a possibilidade de falha nova, coberta por INV-01 |
| Middlewares | `src/middlewares/error.middleware.ts` e `src/middlewares/auth.middleware.ts` não sofrem alteração |
| Banco | a migration é aditiva: quatro tabelas novas e um enum novo, sem alteração em tabela existente |
| Implantação | a API pode subir sem o worker. Nesse cenário os eventos se acumulam como `PENDING` e são entregues quando o worker subir, sem perda |
| Versionamento do payload do evento | o campo `event_type` já carrega o tipo (`order.status_changed`), o que permite acrescentar tipos novos no futuro sem quebrar o consumidor atual (`[09:43]` Diego) |

---

## 9. Critérios de aceite técnicos

### Funcionais

1. Uma transição de status de um pedido cujo customer tem endpoint ativo assinando aquele status
   gera exatamente uma linha em `webhook_outbox` por endpoint que assina, dentro da mesma transação.
2. Uma transição cujo status **não** é assinado por nenhum endpoint do customer não gera nenhuma
   linha na outbox (`[09:34]` Bruno).
3. Forçar erro na inserção da outbox provoca rollback: a order permanece com o status anterior e
   nenhuma linha nova aparece em `order_status_history` (INV-01, `[09:40]` Bruno).
4. `POST /api/v1/webhooks` com URL `http` responde 422 com código `WEBHOOK_INVALID_URL`.
5. A secret é devolvida na criação e na rotação, e não aparece em `GET /api/v1/webhooks`.
6. `GET /api/v1/webhooks/:id/deliveries` devolve no máximo 100 registros, do mais recente para o mais
   antigo (`[09:34]` Marcos).
7. `POST /api/v1/admin/webhooks/dead-letter/:id/replay` com JWT de role `OPERATOR` responde 403, e com
   role `ADMIN` responde 202 (`[09:36]` Sofia).

### Entrega, assinatura e resiliência

8. O `X-Signature` recebido pelo cliente confere com `HMAC-SHA256(corpo, secret)` calculado
   independentemente com a secret devolvida no cadastro (`[09:20]` Sofia).
9. Durante o grace period de 24 horas após a rotação, o header carrega as duas assinaturas, e ambas
   conferem. Depois de expirado, carrega apenas a nova (`[09:21]` Sofia).
10. Endpoint que responde com atraso maior que 10 segundos gera uma linha em `webhook_deliveries` com
    `errorCode = WEBHOOK_DELIVERY_TIMEOUT` e `durationMs` próximo de 10000 (`[09:42]` Diego).
11. Endpoint que falha de forma persistente produz exatamente 5 linhas em `webhook_deliveries`, com
    os intervalos 1m, 5m, 30m, 2h e 12h entre as tentativas, e depois uma linha em
    `webhook_dead_letter` (`[09:17]` Diego).
12. O `X-Event-Id` é idêntico nas 5 tentativas e também na entrega gerada por replay (INV-02,
    `[09:25]` Diego).
13. Um evento entregue em uma tentativa posterior carrega o payload gravado na inserção, mesmo que o
    pedido tenha mudado no intervalo (INV-04, `[09:52]` Larissa).
14. Três transições em sequência no mesmo pedido chegam ao cliente na ordem de `createdAt`, com o
    worker rodando em instância única (`[09:12]` Diego).

### Observabilidade e não regressão

15. Nenhum log contém secret, assinatura ou o valor bruto do header `X-Signature`, verificado após a
    extensão de `redactPaths` (`[09:22]` Diego).
16. Todo log do worker carrega `eventId`, permitindo reconstruir o ciclo de vida completo de um
    evento por uma única busca.
17. A suíte existente em `tests/orders.test.ts` continua passando sem alteração, o que comprova que a
    extensão de `changeStatus` não mudou o comportamento atual.
18. A API sobe e responde normalmente com o worker parado, e os eventos acumulados são entregues
    quando o worker é iniciado.

---

## 10. Riscos e mitigação

### R-01. Falha do módulo de webhooks bloqueia mudança de status

- **Probabilidade:** baixa
- **Impacto:** alto, a operação de pedidos para
- **Origem:** consequência direta de INV-01 (`[09:40]` Bruno, `[09:41]` Diego)
- **Mitigação:**
  - manter a lógica de `publishWebhookEvent` mínima: uma consulta e N inserções, sem chamada de rede
    e sem processamento pesado;
  - o filtro por status assinado (`[09:34]`) faz a função virar uma consulta e nenhuma escrita no
    caso mais comum;
  - critério de aceite 3 cobre o caminho de rollback, e o 17 cobre a não regressão.
- **Plano de contingência:** desativar todos os endpoints (`active = false`) reduz a operação a uma
  consulta por transição, sem exigir deploy.

### R-02. Vazamento de secret de webhook

- **Probabilidade:** média, já aconteceu antes (`[09:22]` Diego)
- **Impacto:** alto, um terceiro passa a conseguir forjar eventos aceitos pelo cliente
- **Mitigação:**
  - secret por endpoint, e não global, o que limita o raio a um cliente (`[09:21]` Sofia);
  - rotação pela API com grace de 24 horas, que permite recuperação sem indisponibilidade;
  - extensão de `redactPaths` em `src/shared/logger/index.ts`, hoje sem cobertura para secret;
  - secret nunca devolvida em listagem ou consulta, apenas na criação e na rotação.
- **Plano de contingência:** rotação imediata e desativação do endpoint até o cliente confirmar a
  troca. A revisão de segurança de no mínimo dois dias úteis reservada por Sofia em `[09:46]` cobre
  especificamente HMAC e geração de secret.

### R-03. Segunda instância do worker quebra a ordenação

- **Probabilidade:** média, é uma decisão operacional que o código não impede
- **Impacto:** médio, o cliente recebe transições fora de ordem
- **Origem:** `[09:12]` e `[09:13]` Diego, registrado como limitação conhecida por Larissa
- **Mitigação:**
  - documentar a restrição de instância única no procedimento de implantação;
  - a métrica de tentativas e a de duração do ciclo indicam quando o lote está grande demais, que é o
    gatilho típico para alguém querer escalar horizontalmente.
- **Plano de contingência:** aumentar `WEBHOOK_BATCH_SIZE` antes de considerar uma segunda instância.
  Escalar de verdade exige particionamento por `order_id` ou lock pessimista, tratado como questão em
  aberto no [RFC](RFC.md).

### R-04. Cliente não implementa deduplicação

- **Probabilidade:** média
- **Impacto:** alto para o cliente, que processa o mesmo evento duas vezes
- **Origem:** consequência assumida do at-least-once (`[09:24]` Diego), com a ressalva de Sofia em
  `[09:25]` de que joga responsabilidade para o outro lado
- **Mitigação:**
  - `X-Event-Id` estável em todas as tentativas e no replay (INV-02);
  - documentação destacada no portal do desenvolvedor, assumida por Marcos em `[09:26]`.
- **Plano de contingência:** o histórico de `GET /webhooks/:id/deliveries` permite reconstruir com o
  cliente exatamente quais entregas foram repetidas e quando.

### R-05. Eventos acumulados na DLQ passam despercebidos

- **Probabilidade:** média
- **Impacto:** médio, o cliente fica sem o evento e ninguém percebe
- **Origem:** não há alerta por e-mail nesta fase (`[09:37]` Larissa) nem painel visual (`[09:40]`
  Larissa)
- **Mitigação:**
  - métrica de tamanho da DLQ e alerta em qualquer inserção nova (seção 7.4);
  - log em nível `error` no `webhook_moved_to_dead_letter`, que é o nível mais alto usado no fluxo.
- **Plano de contingência:** replay em lote pelo endpoint de admin depois que o cliente confirmar que
  voltou.

### R-06. Crescimento indefinido de `webhook_outbox` e `webhook_deliveries`

- **Probabilidade:** alta no médio prazo
- **Impacto:** baixo no curto prazo, médio depois de meses de operação
- **Origem:** o arquivamento das linhas entregues foi declarado fora do escopo desta feature por
  Diego em `[09:08]`
- **Mitigação:**
  - os índices `@@index([status, nextAttemptAt])` e `@@index([webhookEndpointId, createdAt])` mantêm
    as duas consultas quentes independentes do volume histórico;
  - a métrica de duração do ciclo de polling é o indicador que denuncia degradação.
- **Plano de contingência:** a rotina de arquivamento mencionada por Diego em `[09:08]` entra como
  item de backlog, não desta entrega.

### R-07. Ausência de rate limiting de saída

- **Probabilidade:** média
- **Impacto:** médio, um cliente com 50 transições em um minuto recebe 50 chamadas
- **Origem:** levantado por Diego em `[09:38]` e registrado por Larissa em `[09:39]` como "observar e
  decidir depois"
- **Mitigação:**
  - a métrica de taxa de sucesso por endpoint denuncia o cliente que começa a recusar chamadas por
    excesso de volume;
  - o backoff já funciona como freio reativo, porque o cliente que rejeita passa a ser tentado com
    intervalo crescente.
- **Plano de contingência:** nenhum previsto para esta entrega, é questão em aberto no [RFC](RFC.md).

---

## 11. Integração com o sistema existente

Seção obrigatória deste desafio. Cada item nomeia um caminho **real e conferido** do repositório e
descreve como o módulo de webhooks se acopla a ele. Caminhos marcados **(novo)** são propostos.

### 11.1 `src/modules/orders/order.service.ts`

**A alteração crítica**, nas palavras de Bruno em `[09:40]`.

O método `changeStatus` começa na linha 126 e roda inteiro dentro de
`this.prisma.$transaction(async (tx) => { ... })`, aberto na linha 131. A sequência atual dentro da
transação é: `findUnique` da order (136), bloqueio de transição para o mesmo status (140), validação
por `canTransition` (147), débito ou reposição condicional de estoque (151 a 156),
`tx.order.update` (158), `tx.orderStatusHistory.create` (159) e recarga da order para retorno (169).

A extensão acrescenta **uma chamada, logo após `tx.orderStatusHistory.create` e antes da recarga**:

```ts
await publishWebhookEvent(tx, order, from, to);
```

Três detalhes que a implementação precisa respeitar:

1. **O `tx` é passado adiante, não um repository.** Foi a proposta de Bruno em `[09:41]`, aceita por
   Diego no mesmo minuto, justamente para não injetar um repository inteiro no `OrderService`.
2. **A chamada fica dentro do callback da transação.** Fora dele, a garantia de atomicidade some, que
   é o ponto de Diego em `[09:41]`.
3. **O ajuste de estoque é condicional e continua sendo.** `shouldDebitStock` só é verdadeiro na
   transição `PENDING` para `PAID`, e `shouldReplenishStock` só quando o destino é `CANCELLED` vindo
   de `PAID` ou `PROCESSING`. A descrição de Bruno em `[09:04]`, de que a transação "decrementa
   `stock_quantity`", é uma simplificação da fala; o comportamento real está em
   `src/modules/orders/order.status.ts`.

### 11.2 `src/modules/orders/order.status.ts`

Define a máquina de estados e exporta `canTransition`, `allowedTransitions`, `isTerminal`,
`shouldDebitStock` e `shouldReplenishStock`.

O módulo de webhooks **consome** este arquivo em dois pontos, sem alterá-lo:

- o conjunto de valores aceitos em `subscribed_statuses` é o mesmo enum `OrderStatus` usado aqui, o
  que garante que um endpoint não assine um status inexistente;
- os campos `from_status` e `to_status` do payload só assumem pares que `canTransition` aprova, o que
  torna o contrato de saída um espelho fiel da máquina de estados.

### 11.3 `src/shared/errors/http-errors.ts` e `src/shared/errors/app-error.ts`

`AppError` carrega `statusCode`, `errorCode` e `details` opcional. As classes de
`http-errors.ts` estendem `AppError` e aceitam o código como segundo argumento, padrão visível em
`ConflictError` e explorado por `InvalidStatusTransitionError` na linha 45 e por
`InsufficientStockError` na linha 55.

Os erros do módulo seguem exatamente esse molde, como Bruno pediu em `[09:28]`:

```ts
// src/modules/webhooks/webhook.errors.ts (novo)
export class WebhookNotFoundError extends AppError {
  constructor() {
    super('Webhook not found', 404, 'WEBHOOK_NOT_FOUND');
  }
}

export class WebhookInvalidUrlError extends UnprocessableEntityError {
  constructor(url: string) {
    super('Webhook URL must use https', 'WEBHOOK_INVALID_URL', { url });
  }
}
```

Nenhuma alteração em `http-errors.ts`: as classes novas ficam no módulo, e o arquivo compartilhado só
é importado.

### 11.4 `src/middlewares/error.middleware.ts`

Trata, nesta ordem: `AppError` na linha 15, serializando `{ error: { code, message, details? } }`,
`ZodError` na linha 26 virando 400 `VALIDATION_ERROR`, `PrismaClientKnownRequestError` para `P2002`
(409) e `P2025` (404), e por fim 500 genérico com log via Pino.

**Consequência para a implementação: este arquivo não muda.** Todo erro `WEBHOOK_*` que estenda
`AppError` é serializado automaticamente no formato que a API já usa. É literalmente o que Bruno
afirmou em `[09:29]`, e foi conferido no arquivo.

### 11.5 `src/middlewares/auth.middleware.ts`

| Export | Linha | Uso na feature |
| --- | --- | --- |
| `authenticate` | 27 | aplicado ao router inteiro do módulo, no padrão de `src/modules/orders/order.routes.ts` |
| `requireRole(...roles)` | 49 | `requireRole('ADMIN')` na rota de replay da DLQ, decidido em `[09:36]` |
| `AuthUser` | 6 | `{ id, email, role }`, é a fonte do `replayedByUserId` da auditoria |

**Este arquivo também não muda.** E é ele que sustenta a correção da armadilha de `[09:31]`: o
`JwtPayload` da linha 19 tem apenas `sub`, `email` e `role`, e `req.user` é montado com
`{ id, email, role }` na linha 42. Não existe `customer_id` no token, o que confirma pelo código a
correção feita por Bruno e fechada por Larissa em `[09:32]`.

O enum `UserRole` de `prisma/schema.prisma` tem apenas `ADMIN` e `OPERATOR`, o que torna
`requireRole('ADMIN')` suficiente para a exigência de Sofia em `[09:36]`.

### 11.6 `src/shared/logger/index.ts`

Pino configurado com nível vindo de `env.LOG_LEVEL`, `base: { service: 'order-management-api', env }`,
timestamp ISO, `pino-pretty` em desenvolvimento e `redact.paths` nas linhas 4 a 11.

Duas integrações, e esta é a **única alteração necessária em arquivo compartilhado existente**:

1. O worker chama `createLogger()` com `base.service` próprio, para separar os dois processos nos
   logs agregados. A função já é exportada, então isso não exige mudança.
2. A lista `redactPaths` precisa ganhar `*.secret`, `*.previousSecret` e
   `req.headers["x-signature"]`. Hoje ela cobre `authorization`, `cookie`, `password`,
   `passwordHash`, `token` e `accessToken`, nenhum dos quais alcança a secret do webhook. O motivo é
   concreto: Diego relatou em `[09:22]` que já houve cliente que vazou secret em log de aplicação.

### 11.7 `src/config/database.ts` e `src/server.ts`

`src/config/database.ts` exporta a instância compartilhada `prisma` **e** a função
`createPrismaClient()`. Isso significa que a decisão de `[09:30]` (Bruno: `PrismaClient` é por
processo, mesmo banco, mesma `DATABASE_URL`, instância nova) é atendida **sem alterar o arquivo**: o
worker chama `createPrismaClient()`.

`src/server.ts` tem 27 linhas e é o modelo direto de `src/worker.ts` **(novo)**: `bootstrap()` async,
log com evento nomeado, handlers de `SIGINT` e `SIGTERM` chamando `prisma.$disconnect()`, e `.catch`
final com `logger.fatal`. Larissa propôs exatamente esse paralelo em `[09:11]`. O worker troca
`app.listen` por um loop de polling e o shutdown ganha a devolução do lote em processamento para
`PENDING`.

### 11.8 `src/routes/index.ts`

`buildApiRouter(controllers)` registra hoje `/auth`, `/users`, `/customers`, `/products` e `/orders`,
e declara o type `Controllers`. A integração acrescenta duas linhas de registro
(`/webhooks` e `/admin/webhooks`) e a entrada correspondente em `Controllers`.

O prefixo `/api/v1` é aplicado em `src/app.ts`, que também instancia os controllers em
`buildControllers`. O módulo de webhooks entra ali no mesmo padrão de repository, service e
controller usado pelos cinco módulos atuais.

### 11.9 `src/modules/customers/` como molde do módulo novo

O diretório contém `customer.controller.ts`, `customer.service.ts`, `customer.repository.ts`,
`customer.routes.ts` e `customer.schemas.ts`. É a estrutura que Bruno descreveu em `[09:27]` e que
`src/modules/webhooks/` **(novo)** espelha, com dois arquivos a mais, específicos desta feature:

| Arquivo proposto | Papel |
| --- | --- |
| `src/modules/webhooks/webhook.controller.ts` **(novo)** | handlers das 7 rotas |
| `src/modules/webhooks/webhook.service.ts` **(novo)** | regras de cadastro, rotação de secret e replay |
| `src/modules/webhooks/webhook.repository.ts` **(novo)** | acesso às quatro tabelas |
| `src/modules/webhooks/webhook.routes.ts` **(novo)** | `router.use(authenticate)` e `validate` por rota |
| `src/modules/webhooks/webhook.schemas.ts` **(novo)** | schemas Zod de body, params e query |
| `src/modules/webhooks/webhook.publisher.ts` **(novo)** | `publishWebhookEvent(tx, ...)`, chamado de dentro da transação (`[09:41]`) |
| `src/modules/webhooks/webhook.worker.ts` **(novo)** | ciclo de polling, assinatura, entrega e retry (`[09:28]` Bruno) |

### 11.10 `prisma/schema.prisma` e `prisma/migrations/`

Os quatro modelos da seção 4.1 entram no schema, mais o enum `WebhookEventStatus` com os quatro
estados de `[09:08]`. As convenções seguidas são as já presentes no arquivo: PK UUID em `@db.Char(36)`
como nos seis modelos de domínio, `@@map` em snake_case e `@@index` explícito.

> **Precisão que o código impõe.** A frase de Larissa em `[09:51]`, "tudo é uuid", vale para as
> entidades de domínio. `OrderNumberSequence` usa `Int @id @default(1)` (linha 134) por ser tabela
> singleton de contador. As tabelas novas são entidades, então seguem o padrão UUID.

Existe hoje uma única migration, `20260519182739_init`. As tabelas novas exigem uma migration
adicional **(nova)**, gerada por `npm run db:migrate`, que já existe em `package.json`.

### 11.11 `package.json`

Ganha o script `worker` **(novo)**, proposto por Larissa em `[09:11]`, no padrão dos scripts `dev` e
`start` que já existem:

```json
"worker": "tsx watch --env-file=.env src/worker.ts",
"worker:start": "node --env-file=.env dist/worker.js"
```

Nenhuma dependência nova entra, conforme a seção 8.1.

### 11.12 `tests/orders.test.ts`

Serve de molde para os testes do módulo, com `tests/helpers/factories.ts` e `tests/setup.ts`. O
arquivo **não é alterado**, e o critério de aceite 17 exige que ele continue passando: é a prova de
que a extensão de `changeStatus` não mudou o comportamento existente.
