# Catálogo de Decisões e Requisitos

> Artefato da Fase 0. Extração literal de `TRANSCRICAO.md`, sem interpretação.
> **Regra:** todo item tem timestamp e falante. Item sem âncora não entra aqui nem nos documentos.
> Os IDs desta tabela são reaproveitados no `TRACKER.md` (Fase 5).

Reunião: quinta-feira, 09:00 às 09:53. Participantes: Larissa (Tech Lead), Marcos (PM),
Bruno (Eng. Pleno, Pedidos), Diego (Eng. Sênior, Plataforma), Sofia (Eng. Segurança).

---

## 1. Decisões fechadas

Decisão fechada = houve acordo explícito na call, normalmente selado por Larissa.

| ID | Decisão | Quem fechou | Origem |
| --- | --- | --- | --- |
| D-01 | Padrão Outbox no MySQL: o evento é inserido em `webhook_outbox` dentro da mesma transação que atualiza a order e o histórico | Larissa | `[09:06]` Diego, fechado `[09:08]` Larissa |
| D-02 | Disparo síncrono no service de orders está descartado | Diego | `[09:04]` Bruno, `[09:06]` Diego |
| D-03 | Worker lê a outbox por polling em loop a cada 2 segundos, buscando os pendentes mais antigos | Larissa | `[09:09]` Diego, fechado `[09:10]` Larissa |
| D-04 | Worker roda como processo separado da API, não na mesma instância | Diego | `[09:11]` Diego |
| D-05 | Worker usa o mesmo banco e a mesma stack, com instância própria de `PrismaClient` (uma por processo) | Bruno | `[09:11]` Diego, `[09:30]` Bruno |
| D-06 | Ordering garantido apenas por `order_id` e apenas enquanto for single worker. Sem garantia de ordering global | Larissa | `[09:12]` Diego, fechado `[09:13]` Larissa |
| D-07 | Retry com backoff exponencial, 5 tentativas, progressão 1m / 5m / 30m / 2h / 12h | Larissa | `[09:15]`, `[09:17]` Diego, fechado `[09:17]` Larissa |
| D-08 | Após a 5ª falha o evento vai para DLQ persistida em tabela separada `webhook_dead_letter`, com payload, motivo da falha e timestamp | Diego | `[09:18]` Diego |
| D-09 | Reprocessamento da DLQ é manual, via endpoint admin, e recoloca o evento na outbox como pendente | Diego | `[09:18]` Diego, `[09:35]` Larissa |
| D-10 | Assinatura HMAC-SHA256 sobre o corpo do request, enviada em header | Sofia | `[09:20]` Sofia, fechado `[09:22]` Sofia |
| D-11 | Secret única por endpoint de webhook, não global da plataforma | Sofia | `[09:21]` Sofia |
| D-12 | Secret é rotacionável; ao rotacionar, a antiga permanece válida por 24 horas em paralelo (grace period) e depois expira | Sofia | `[09:21]`, `[09:22]` Sofia |
| D-13 | Garantia de entrega at-least-once. O cliente pode receber o mesmo evento mais de uma vez | Diego | `[09:24]` Diego, fechado `[09:26]` Larissa |
| D-14 | Deduplicação é responsabilidade do cliente, via `X-Event-Id` (UUID gerado na inserção na outbox) | Diego | `[09:25]` Diego, fechado `[09:26]` Larissa |
| D-15 | Reuso máximo dos padrões existentes: `AppError`, Pino, error middleware, padrão de módulos, padrão de schemas Zod, padrão de códigos de erro | Larissa | `[09:30]` Larissa |
| D-16 | Webhooks vira um módulo em `src/modules/webhooks` com a mesma estrutura dos demais (controller, service, repository, routes, schemas) | Bruno | `[09:27]` Bruno, confirmado `[09:28]` Diego |
| D-17 | Entry-point separado `src/worker.ts`, com a lógica de processamento dentro do módulo (`webhook.worker.ts` ou `webhook.processor.ts`) | Bruno | `[09:11]` Larissa, `[09:28]` Bruno |
| D-18 | Todos os códigos de erro do módulo usam o prefixo `WEBHOOK_` | Larissa | `[09:28]` Bruno, fechado `[09:29]` Larissa |
| D-19 | O filtro de status é aplicado na inserção da outbox, não no momento do envio. Se nenhum webhook do customer quer aquele status, o evento nem é inserido | Bruno | `[09:34]` Bruno, concordado `[09:34]` Diego |
| D-20 | O endpoint de replay da DLQ exige role `ADMIN` e reaproveita o `requireRole` existente | Larissa | `[09:36]` Sofia, fechado `[09:36]` Larissa |
| D-21 | O replay registra em log quem executou, para auditoria | Sofia | `[09:36]` Sofia |
| D-22 | O CRUD de configuração de webhook aceita qualquer role autenticada por enquanto | Sofia | `[09:37]` Sofia |
| D-23 | `customer_id` **não** vem do JWT. Vem no body ou no path, porque o JWT é do usuário operador do sistema | Larissa | `[09:32]` Bruno, fechado `[09:32]` Larissa |
| D-24 | Timeout de 10 segundos por tentativa de entrega. Estouro é tratado como falha e agenda retry | Diego | `[09:42]` Diego |
| D-25 | Payload gravado como snapshot renderizado no momento da inserção na outbox, não montado no envio | Larissa | `[09:52]` Larissa, concordado `[09:52]` Diego e Bruno |
| D-26 | PK da outbox é UUID, seguindo o padrão do resto do projeto | Larissa | `[09:51]` Larissa |
| D-27 | Escopo é outbound apenas. O sistema envia para o cliente, não recebe | Marcos | `[09:02]` Sofia pergunta, `[09:02]` Marcos responde |

⚠️ **D-23 é a armadilha nº 1.** Em `[09:31]` Marcos afirma o contrário ("Customer_id implícito do
JWT"). Bruno contesta em `[09:32]` e Larissa fecha no mesmo minuto. **Vale a versão final.**
Confirmado pelo código: o payload do JWT em `src/middlewares/auth.middleware.ts` tem apenas
`sub`, `email` e `role`.

---

## 2. Requisitos funcionais

| ID | Requisito | Origem |
| --- | --- | --- |
| RF-01 | Cadastrar endpoint de webhook via POST, informando URL e a lista de status que deseja receber | `[09:31]` Marcos |
| RF-02 | A secret é gerada pela plataforma e devolvida na resposta da criação | `[09:31]` Marcos |
| RF-03 | Editar um webhook cadastrado (PATCH) | `[09:33]` Bruno |
| RF-04 | Remover um webhook cadastrado (DELETE) | `[09:33]` Bruno |
| RF-05 | Listar os webhooks de um customer (GET) | `[09:33]` Bruno |
| RF-06 | Cada endpoint escolhe quais status quer ouvir (filtro de eventos por endpoint) | `[09:33]` Bruno, `[09:33]` Marcos |
| RF-07 | Rotacionar a secret de um endpoint, com a anterior válida por 24h | `[09:21]` Sofia |
| RF-08 | Consultar histórico das últimas 100 entregas de um webhook, com sucesso/falha, payload, response e tempo de resposta, via `GET /webhooks/:id/deliveries` | `[09:34]` Marcos |
| RF-09 | Reprocessar manualmente um evento da DLQ via `POST /admin/webhooks/dead-letter/:id/replay`, restrito a ADMIN | `[09:35]` Diego, `[09:36]` Larissa |
| RF-10 | Notificar o cliente por HTTP quando o status de um pedido dele mudar | `[09:00]` Marcos |
| RF-11 | Retentar automaticamente entregas falhas conforme a política de backoff | `[09:15]` Diego |
| RF-12 | Recusar cadastro de URL que não seja HTTPS, com erro de validação | `[09:23]` Sofia |
| RF-13 | Recusar envio de evento cujo payload ultrapasse 64 KB, com erro | `[09:23]` Sofia, `[09:24]` Diego e Larissa |

---

## 3. Requisitos não funcionais e restrições

| ID | Item | Valor | Origem |
| --- | --- | --- | --- |
| RNF-01 | Latência máxima aceita pelo cliente para a notificação | abaixo de 10 segundos | `[09:02]` Marcos |
| RNF-02 | Intervalo de polling do worker | 2 segundos | `[09:09]` Diego |
| RNF-03 | Latência mínima introduzida pelo polling, no pior caso | 2 segundos, aceita explicitamente | `[09:10]` Larissa |
| RNF-04 | Timeout do HTTP call de entrega | 10 segundos | `[09:42]` Diego |
| RNF-05 | Número de tentativas | 5 | `[09:15]`, `[09:17]` |
| RNF-06 | Janela total entre a primeira falha e a última tentativa | aproximadamente 15 horas | `[09:17]` Diego |
| RNF-07 | Tamanho máximo do payload | 64 KB, erro se ultrapassar | `[09:24]` Diego e Larissa |
| RNF-08 | Transporte | HTTPS obrigatório, validado no schema Zod | `[09:23]` Sofia |
| RNF-09 | Algoritmo de assinatura | HMAC-SHA256 | `[09:20]` Sofia |
| RNF-10 | Grace period da secret antiga após rotação | 24 horas | `[09:21]` Sofia |
| RNF-11 | Leitura da outbox pelo worker | batch pequeno, só os pendentes, ordenados pelos mais antigos | `[09:08]`, `[09:09]` Diego |
| RNF-12 | Índices da outbox | campo de status e `created_at` | `[09:08]` Diego |
| RNF-13 | Estados do evento na outbox | pendente, processando, falhou, entregue | `[09:08]` Diego |
| RNF-14 | Estimativa de esforço | 3 sprints, incluindo a revisão de segurança | `[09:46]`, `[09:47]` Larissa |
| RNF-15 | Revisão de segurança antes do deploy | mínimo 2 dias úteis, conduzida por Sofia | `[09:46]` Sofia |
| RNF-16 | Prazo comercial | fim de novembro | `[09:45]` Marcos |

---

## 4. Contrato de saída (detalhes técnicos fechados)

### 4.1 Payload do evento, `[09:43]` Diego

Formato JSON contendo: `event_id`, `event_type` (ex.: `order.status_changed`), timestamp em
ISO 8601, `order_id`, `order_number`, `from_status`, `to_status`, `customer_id` e campos básicos da
order como `total_cents`.

**Não envia os items do pedido**, para não inflar. Cliente que precisar de detalhe chama
`GET /orders/:id` depois. Confirmado por Bruno em `[09:44]`.

### 4.2 Headers do request de entrega

| Header | Conteúdo | Origem |
| --- | --- | --- |
| `X-Event-Id` | UUID do evento, gerado na inserção na outbox | `[09:25]`, `[09:44]` Diego |
| `X-Signature` | HMAC-SHA256 do corpo | `[09:20]` Sofia, `[09:44]` Diego |
| `X-Timestamp` | Timestamp do envio, permite ao cliente detectar replay attack | `[09:44]` Diego |
| `X-Webhook-Id` | ID do cadastro de webhook, para o cliente que tem vários saber qual disparou | `[09:44]` Sofia, aceito `[09:45]` Diego |
| `Content-Type` | `application/json` | `[09:44]` Diego |

⚠️ **Armadilha nº 2.** Em `[09:20]` Sofia menciona apenas `X-Signature`. O conjunto completo só
fecha em `[09:44]`–`[09:45]`. São 5 headers, não 1.

### 4.3 Tabela de configuração do webhook, `[09:21]` Bruno e Sofia

Armazena `url`, `secret`, `customer_id` e estado ativo.

---

## 5. Justificativas registradas (úteis para a seção Contexto dos ADRs)

| Item | Justificativa dita na reunião | Origem |
| --- | --- | --- |
| Contra o síncrono | A transação de mudança de status já é pesada: atualiza a order, insere no histórico e decrementa estoque. Um HTTP call no meio travaria mudanças de status de outros pedidos | `[09:04]` Bruno |
| Contra o síncrono | Se o cliente estiver fora do ar, não há como dar rollback na mudança de status | `[09:04]` Bruno |
| A favor do outbox | Se a transação commitou, o evento foi registrado; se deu rollback, o evento some junto. Não há inconsistência possível | `[09:06]` Diego |
| Contra Redis Streams | Exigiria subir mais infraestrutura, e o time é pequeno. Redis Cluster para isso é overengineering | `[09:07]` Larissa e Diego |
| Contra trigger de banco | MySQL não tem LISTEN/NOTIFY como o Postgres. Trigger só executa SQL, não notifica processo externo | `[09:09]` Diego |
| A favor de 5 tentativas | 3 é pouco: retentaria três vezes em 30 minutos e mataria o evento. Já houve cliente com indisponibilidade de 2 horas em manutenção planejada | `[09:16]` Diego |
| Contra retry indefinido | Evento fica pendurado para sempre se o cliente sumiu | `[09:15]` Diego |
| A favor da DLQ em tabela separada | Mantém limpa a leitura da outbox principal e serve de evidência para debug e reprocessamento | `[09:18]` Diego |
| A favor de secret por endpoint | Se vazar uma, não vaza tudo | `[09:21]` Sofia |
| A favor da rotação | Já houve cliente que vazou a secret em log de aplicação | `[09:22]` Diego |
| A favor do at-least-once | Exactly-once exigiria coordenação dos dois lados e fica muito mais complexo. At-least-once com event_id resolve 99% dos casos. É o que Stripe e GitHub fazem | `[09:25]` Diego |
| A favor do snapshot do payload | Se o pedido mudar depois, o evento ainda reflete o estado de quando o status mudou | `[09:52]` Larissa |
| A favor do worker em processo separado | Se a API reinicia, perde o worker | `[09:11]` Diego |

---

## 6. Contexto de negócio

| ID | Item | Origem |
| --- | --- | --- |
| NEG-01 | Pedido formal de três clientes B2B: Atlas Comercial, MaxDistribuição e Nova Cargo | `[09:00]` Marcos |
| NEG-02 | Hoje os clientes fazem polling em `GET /orders`, o que deixa a integração lenta e cara para eles | `[09:00]` Marcos |
| NEG-03 | A Atlas sinalizou que pode migrar para o concorrente se a entrega não sair até o fim do trimestre | `[09:00]` Marcos |
| NEG-04 | Os clientes nunca pediram garantia de ordering global, apenas saber se cada pedido mudou | `[09:14]` Marcos |
| NEG-05 | Marcos documentará no portal do desenvolvedor a necessidade de dedup pelo `event_id` | `[09:26]` Marcos |
| NEG-06 | Marcos documentará no portal como integrar via API, já que não haverá painel | `[09:40]` Marcos |
