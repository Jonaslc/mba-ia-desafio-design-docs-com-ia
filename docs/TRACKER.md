# Tracker de Rastreabilidade

Referência cruzada de todo o pacote de documentação. Cada linha liga um item registrado em PRD, RFC,
FDD ou ADR à sua origem: uma fala da reunião em `TRANSCRICAO.md` ou um arquivo do código existente.

| Campo | Valor |
| --- | --- |
| **Data** | 07/08/2026 |
| **Responsável** | Jonas Luersen Costa |
| **Documentos cobertos** | [PRD](PRD.md), [RFC](RFC.md), [FDD](FDD.md), [7 ADRs](adrs/README.md) |
| **Reunião de origem** | quinta-feira, 06/08/2026, 09:00 às 09:53 |

## Como ler

**Fonte** assume três valores:

| Fonte | Significado | Formato da Localização |
| --- | --- | --- |
| `TRANSCRICAO` | o item foi dito na reunião | `[hh:mm] Nome` do falante, conferido linha a linha |
| `CODIGO` | o item vem do código existente | caminho de arquivo real do repositório |
| `AUTOR` | o item é convenção ou derivação editorial deste pacote, **não foi dito na reunião** | descrição da convenção |

> **Desvio deliberado do formato.** O requisito 5 do enunciado define `Fonte` com dois valores,
> `TRANSCRICAO` e `CODIGO`. Oito itens dos documentos não são nem um nem outro: duas convenções de
> data, a prioridade dos requisitos funcionais, a classificação de probabilidade dos riscos e quatro
> derivações técnicas do FDD. Rotulá-los como `TRANSCRICAO` seria falso, e omiti-los esconderia
> justamente o que mais precisa de auditoria. Por isso a terceira fonte. As oito linhas estão somadas
> na seção "Cobertura", e a proporção de `TRANSCRICAO` exigida pelo critério de aceite é calculada
> sobre o total de itens, sem excluí-las do denominador.

As linhas `AUTOR` são o ponto mais importante deste tracker. Elas isolam o que o pacote decidiu por
conta própria daquilo que a reunião fechou. Cada uma vem sinalizada como derivação também no
documento onde aparece.

Caminhos marcados `(novo)` são propostos pela feature e não existem hoje no repositório. Todos os
demais caminhos citados foram conferidos e existem.

---

## PRD (`docs/PRD.md`)

| ID | Documento | Tipo | Conteúdo (resumo) | Fonte | Localização |
| --- | --- | --- | --- | --- | --- |
| PRD-CTX-01 | `docs/PRD.md` | Contexto | Três clientes B2B pediram formalmente a feature: Atlas Comercial, MaxDistribuição e Nova Cargo | TRANSCRICAO | `[09:00] Marcos` |
| PRD-CTX-02 | `docs/PRD.md` | Problema | Hoje o cliente descobre mudanças fazendo polling em `GET /orders`, integração lenta e cara | TRANSCRICAO | `[09:00] Marcos` |
| PRD-CTX-03 | `docs/PRD.md` | Restrição | Risco comercial: a Atlas pode migrar para o concorrente se a entrega não sair no trimestre | TRANSCRICAO | `[09:00] Marcos` |
| PRD-CTX-04 | `docs/PRD.md` | Problema | A transação de mudança de status não comporta chamada HTTP externa | TRANSCRICAO | `[09:04] Bruno` |
| PRD-CTX-05 | `docs/PRD.md` | Restrição | `changeStatus` roda inteiro dentro de `prisma.$transaction`, atualizando order e histórico | CODIGO | `src/modules/orders/order.service.ts` (linhas 126 e 131) |
| PRD-CTX-06 | `docs/PRD.md` | Problema | O cliente não tem como provar que a requisição veio da plataforma nem que o corpo não foi adulterado | TRANSCRICAO | `[09:19] Sofia` |
| PRD-CTX-07 | `docs/PRD.md` | Restrição | Escopo outbound apenas: a plataforma envia, não recebe eventos do cliente | TRANSCRICAO | `[09:02] Marcos` |
| PRD-CTX-08 | `docs/PRD.md` | Contexto | Cenário real: cliente já ficou 2 horas fora do ar em manutenção planejada | TRANSCRICAO | `[09:16] Diego` |
| PRD-CTX-09 | `docs/PRD.md` | Contexto | Cenário real: cliente já vazou a secret em log da aplicação dele | TRANSCRICAO | `[09:22] Diego` |
| PRD-CTX-10 | `docs/PRD.md` | Restrição | Time pequeno, sem apetite por infraestrutura nova | TRANSCRICAO | `[09:07] Larissa` |
| PRD-CTX-11 | `docs/PRD.md` | Contexto | A feature entra em sistema existente, sem mecanismo algum de notificação, evento ou fila | CODIGO | `src/routes/index.ts` |
| PRD-OBJ-01 | `docs/PRD.md` | Objetivo | Notificar em menos de 10 segundos no caminho feliz, eliminando o polling do cliente | TRANSCRICAO | `[09:02] Marcos` |
| PRD-OBJ-02 | `docs/PRD.md` | Objetivo | Atender os três clientes B2B que pediram a feature | TRANSCRICAO | `[09:00] Marcos` |
| PRD-OBJ-03 | `docs/PRD.md` | Objetivo | Não perder evento por indisponibilidade temporária: 5 tentativas cobrindo cerca de 15 horas | TRANSCRICAO | `[09:17] Diego` |
| PRD-OBJ-04 | `docs/PRD.md` | Objetivo | 100 por cento das entregas assinadas com HMAC-SHA256 | TRANSCRICAO | `[09:20] Sofia` |
| PRD-OBJ-05 | `docs/PRD.md` | Objetivo | Entregar em 3 sprints, com prazo comercial no fim de novembro | TRANSCRICAO | `[09:45] Marcos` |
| PRD-OBJ-06 | `docs/PRD.md` | Objetivo | Zero chamadas de rede dentro de `changeStatus` | TRANSCRICAO | `[09:06] Diego` |
| PRD-ESC-01 | `docs/PRD.md` | Fora de escopo | Alerta por e-mail quando o webhook do cliente falha: adiado para a próxima fase | TRANSCRICAO | `[09:37] Larissa` |
| PRD-ESC-02 | `docs/PRD.md` | Fora de escopo | Dashboard ou painel visual para o cliente: descartado, é projeto do time de frontend | TRANSCRICAO | `[09:40] Larissa` |
| PRD-ESC-03 | `docs/PRD.md` | Fora de escopo | Rate limiting de saída por cliente: em aberto, observar e decidir depois | TRANSCRICAO | `[09:39] Larissa` |
| PRD-ESC-04 | `docs/PRD.md` | Fora de escopo | Arquivamento das linhas já entregues da outbox | TRANSCRICAO | `[09:08] Diego` |
| PRD-ESC-05 | `docs/PRD.md` | Fora de escopo | Endurecimento das permissões do CRUD de configuração: adiado | TRANSCRICAO | `[09:37] Sofia` |
| PRD-ESC-06 | `docs/PRD.md` | Fora de escopo | Múltiplos workers em paralelo: problema do futuro | TRANSCRICAO | `[09:13] Diego` |
| PRD-ESC-07 | `docs/PRD.md` | Fora de escopo | Webhooks de entrada, do cliente para a plataforma | TRANSCRICAO | `[09:02] Marcos` |
| PRD-FR-01 | `docs/PRD.md` | Requisito Funcional | Notificar o cliente por HTTP quando o status de um pedido dele mudar | TRANSCRICAO | `[09:00] Marcos` |
| PRD-FR-02 | `docs/PRD.md` | Requisito Funcional | Cadastrar endpoint de webhook informando URL e status de interesse | TRANSCRICAO | `[09:31] Marcos` |
| PRD-FR-02a | `docs/PRD.md` | Requisito Funcional | A secret é gerada pela plataforma e devolvida na resposta da criação | TRANSCRICAO | `[09:31] Marcos` |
| PRD-FR-02b | `docs/PRD.md` | Restrição | O `customer_id` vem no body ou no path, não do JWT, que é do usuário operador | TRANSCRICAO | `[09:32] Larissa` |
| PRD-FR-02c | `docs/PRD.md` | Restrição | O `JwtPayload` tem apenas `sub`, `email` e `role`, o que confirma a correção acima pelo código | CODIGO | `src/middlewares/auth.middleware.ts` (linha 19) |
| PRD-FR-03 | `docs/PRD.md` | Requisito Funcional | Cada endpoint escolhe quais status de pedido quer receber | TRANSCRICAO | `[09:33] Bruno` |
| PRD-FR-03a | `docs/PRD.md` | Decisão | O filtro de status é aplicado na inserção da outbox, não no envio | TRANSCRICAO | `[09:34] Bruno` |
| PRD-FR-03b | `docs/PRD.md` | Restrição | O domínio de status assináveis é a máquina de estados existente do pedido | CODIGO | `src/modules/orders/order.status.ts` |
| PRD-FR-04 | `docs/PRD.md` | Requisito Funcional | Listar, editar e remover os webhooks de um customer | TRANSCRICAO | `[09:33] Bruno` |
| PRD-FR-05 | `docs/PRD.md` | Requisito Funcional | Rotacionar a secret, com a anterior válida por 24 horas em paralelo | TRANSCRICAO | `[09:21] Sofia` |
| PRD-FR-06 | `docs/PRD.md` | Requisito Funcional | Assinar cada entrega com HMAC-SHA256 sobre o corpo | TRANSCRICAO | `[09:20] Sofia` |
| PRD-FR-06a | `docs/PRD.md` | Requisito Funcional | Identificar a entrega por headers de evento, horário e cadastro de webhook | TRANSCRICAO | `[09:44] Diego` |
| PRD-FR-07 | `docs/PRD.md` | Requisito Funcional | Recusar cadastro ou edição de URL que não seja HTTPS | TRANSCRICAO | `[09:23] Sofia` |
| PRD-FR-08 | `docs/PRD.md` | Requisito Funcional | Retentar automaticamente entregas falhas, 5 tentativas com backoff 1m, 5m, 30m, 2h e 12h | TRANSCRICAO | `[09:17] Diego` |
| PRD-FR-09 | `docs/PRD.md` | Requisito Funcional | Persistir em fila de erro o evento que esgotar as tentativas, com payload, motivo e horário | TRANSCRICAO | `[09:18] Diego` |
| PRD-FR-10 | `docs/PRD.md` | Requisito Funcional | Reprocessar manualmente um evento da fila de erro, restrito à role `ADMIN` | TRANSCRICAO | `[09:35] Diego` |
| PRD-FR-10a | `docs/PRD.md` | Requisito Funcional | O replay registra em log quem executou, para auditoria | TRANSCRICAO | `[09:36] Sofia` |
| PRD-FR-11 | `docs/PRD.md` | Requisito Funcional | Consultar o histórico das últimas 100 entregas, com resultado, payload, resposta e tempo | TRANSCRICAO | `[09:34] Marcos` |
| PRD-FR-12 | `docs/PRD.md` | Requisito Funcional | Recusar evento cujo payload renderizado ultrapasse 64 KB | TRANSCRICAO | `[09:24] Diego` |
| PRD-FR-PRIO | `docs/PRD.md` | Trade-off | A prioridade alta, média ou baixa de cada requisito funcional. A reunião não priorizou nada; a ordem foi derivada da divisão de sprints de `[09:46] Larissa` | AUTOR | derivação editorial, sinalizada em bloco de citação na seção "Requisitos funcionais" |
| PRD-RNF-01 | `docs/PRD.md` | Requisito Não Funcional | Latência aceita pelo cliente para a notificação: abaixo de 10 segundos | TRANSCRICAO | `[09:02] Marcos` |
| PRD-RNF-02 | `docs/PRD.md` | Requisito Não Funcional | Intervalo de polling do worker: 2 segundos | TRANSCRICAO | `[09:09] Diego` |
| PRD-RNF-03 | `docs/PRD.md` | Trade-off | Latência mínima de 2 segundos no pior caso, aceita explicitamente | TRANSCRICAO | `[09:10] Larissa` |
| PRD-RNF-04 | `docs/PRD.md` | Requisito Não Funcional | Timeout de 10 segundos por tentativa de entrega | TRANSCRICAO | `[09:42] Diego` |
| PRD-RNF-05 | `docs/PRD.md` | Requisito Não Funcional | Sem meta de disponibilidade definida. O que a reunião fechou é o comportamento sob falha: evento commitado é entregue quando o worker voltar | TRANSCRICAO | `[09:06] Diego` |
| PRD-RNF-06 | `docs/PRD.md` | Requisito Não Funcional | Não existe status alterado sem evento correspondente registrado | TRANSCRICAO | `[09:40] Bruno` |
| PRD-RNF-07 | `docs/PRD.md` | Decisão | Garantia at-least-once: o cliente pode receber o mesmo evento mais de uma vez | TRANSCRICAO | `[09:24] Diego` |
| PRD-RNF-08 | `docs/PRD.md` | Requisito Não Funcional | O corpo entregue é o retrato do pedido no instante da transição | TRANSCRICAO | `[09:52] Larissa` |
| PRD-RNF-09 | `docs/PRD.md` | Restrição | Sem garantia de ordering global entre pedidos; a ordem vale por pedido e com worker único | TRANSCRICAO | `[09:12] Diego` |
| PRD-RNF-10 | `docs/PRD.md` | Contexto | Os clientes nunca pediram ordering global, apenas saber se cada pedido mudou | TRANSCRICAO | `[09:14] Marcos` |
| PRD-RNF-11 | `docs/PRD.md` | Requisito Não Funcional | Secret exclusiva por endpoint, nunca global da plataforma | TRANSCRICAO | `[09:21] Sofia` |
| PRD-RNF-12 | `docs/PRD.md` | Requisito Não Funcional | Transporte obrigatoriamente HTTPS | TRANSCRICAO | `[09:23] Sofia` |
| PRD-RNF-13 | `docs/PRD.md` | Requisito Não Funcional | O CRUD de configuração aceita qualquer role autenticada nesta entrega | TRANSCRICAO | `[09:37] Sofia` |
| PRD-RNF-14 | `docs/PRD.md` | Requisito Não Funcional | Logs estruturados pelo Pino já configurado, sem ferramenta nova | CODIGO | `src/shared/logger/index.ts` |
| PRD-RNF-15 | `docs/PRD.md` | Requisito Não Funcional | Nenhuma secret e nenhuma assinatura podem aparecer em log | TRANSCRICAO | `[09:22] Diego` |
| PRD-RNF-16 | `docs/PRD.md` | Requisito Não Funcional | Correlação do ciclo de vida do evento pelo identificador estável | TRANSCRICAO | `[09:25] Diego` |
| PRD-RNF-17 | `docs/PRD.md` | Requisito Não Funcional | Nenhum endpoint existente da API muda de contrato | CODIGO | `src/routes/index.ts` |
| PRD-RNF-18 | `docs/PRD.md` | Requisito Não Funcional | O `event_type` no corpo permite acrescentar tipos novos sem quebrar o consumidor | TRANSCRICAO | `[09:43] Diego` |
| PRD-RNF-19 | `docs/PRD.md` | Requisito Não Funcional | Toda operação de replay é auditável pelo autor registrado | TRANSCRICAO | `[09:36] Sofia` |
| PRD-RNF-20 | `docs/PRD.md` | Requisito Não Funcional | Acessibilidade não se aplica: a feature não tem interface, o cliente interage só por API | TRANSCRICAO | `[09:40] Marcos` |
| PRD-DEC-01 | `docs/PRD.md` | Decisão | Registrar o evento na mesma transação da mudança de status | TRANSCRICAO | `[09:06] Diego` |
| PRD-DEC-02 | `docs/PRD.md` | Decisão | Entrega por processo separado, verificando eventos a cada 2 segundos | TRANSCRICAO | `[09:11] Diego` |
| PRD-DEC-03 | `docs/PRD.md` | Decisão | 5 tentativas com backoff exponencial e fila de erro persistida | TRANSCRICAO | `[09:15] Diego` |
| PRD-DEC-04 | `docs/PRD.md` | Decisão | HMAC-SHA256 com secret por endpoint e rotação com convivência de 24 horas | TRANSCRICAO | `[09:21] Sofia` |
| PRD-DEC-05 | `docs/PRD.md` | Decisão | Entrega at-least-once com deduplicação pelo cliente | TRANSCRICAO | `[09:25] Diego` |
| PRD-DEC-06 | `docs/PRD.md` | Decisão | Reusar os padrões que a codebase já tem, sem introduzir padrão novo | TRANSCRICAO | `[09:30] Larissa` |
| PRD-DEC-07 | `docs/PRD.md` | Decisão | Gravar o corpo do evento no momento do registro, não no do envio | TRANSCRICAO | `[09:52] Larissa` |
| PRD-DEP-01 | `docs/PRD.md` | Dependência | Revisão de segurança de Sofia, mínimo 2 dias úteis, bloqueante para o deploy | TRANSCRICAO | `[09:46] Sofia` |
| PRD-DEP-02 | `docs/PRD.md` | Dependência | Marcos documenta no portal a necessidade de dedup pelo identificador do evento | TRANSCRICAO | `[09:26] Marcos` |
| PRD-DEP-03 | `docs/PRD.md` | Dependência | Marcos documenta no portal como integrar por API, já que não haverá painel | TRANSCRICAO | `[09:40] Marcos` |
| PRD-DEP-04 | `docs/PRD.md` | Dependência | Sessão de revisão do design com Bruno e Diego antes de começar a codar | TRANSCRICAO | `[09:50] Larissa` |
| PRD-DEP-05 | `docs/PRD.md` | Dependência | O cliente precisa expor um endpoint HTTPS para receber as notificações | TRANSCRICAO | `[09:23] Sofia` |
| PRD-DEP-06 | `docs/PRD.md` | Dependência | O ambiente precisa comportar um segundo processo, com o mesmo banco e a mesma stack | TRANSCRICAO | `[09:11] Diego` |
| PRD-DEP-07 | `docs/PRD.md` | Dependência | Instância própria de `PrismaClient` no worker, uma por processo | TRANSCRICAO | `[09:30] Bruno` |
| PRD-DEP-08 | `docs/PRD.md` | Dependência | Nenhuma infraestrutura nova, o que remove tempo de provisionamento | TRANSCRICAO | `[09:07] Diego` |
| PRD-RISCO-01 | `docs/PRD.md` | Risco | Cliente não implementa deduplicação e processa o mesmo evento duas vezes | TRANSCRICAO | `[09:25] Sofia` |
| PRD-RISCO-02 | `docs/PRD.md` | Risco | Vazamento da secret de um cliente, cenário já ocorrido na plataforma | TRANSCRICAO | `[09:22] Diego` |
| PRD-RISCO-03 | `docs/PRD.md` | Risco | A entrega não sair até o fim de novembro e a Atlas migrar para o concorrente | TRANSCRICAO | `[09:00] Marcos` |
| PRD-RISCO-04 | `docs/PRD.md` | Risco | Falha no módulo de webhooks bloqueia mudanças de status de pedidos | TRANSCRICAO | `[09:40] Bruno` |
| PRD-RISCO-05 | `docs/PRD.md` | Risco | Eventos acumulados na fila de erro passam despercebidos, sem alerta automático nesta fase | TRANSCRICAO | `[09:37] Larissa` |
| PRD-RISCO-06 | `docs/PRD.md` | Risco | Uma segunda instância do worker quebra a ordem por pedido | TRANSCRICAO | `[09:13] Diego` |
| PRD-RISCO-PROB | `docs/PRD.md` | Trade-off | A classificação de probabilidade e impacto de cada risco, e os planos de contingência. A reunião não discutiu plano B nenhum | AUTOR | derivação editorial; cada contingência usa apenas mecanismo fechado na reunião |
| PRD-AC-01 | `docs/PRD.md` | Critério de aceitação | 16 critérios de produto, observáveis pelo cliente, distintos dos critérios técnicos do FDD | TRANSCRICAO | `[09:31] Marcos` a `[09:52] Larissa` |
| PRD-TEST-01 | `docs/PRD.md` | Estratégia de teste | Testes ponta a ponta da integração no `order.service`, previstos na estimativa de sprints | TRANSCRICAO | `[09:46] Larissa` |
| PRD-TEST-02 | `docs/PRD.md` | Estratégia de teste | Testes de integração no padrão existente, com Vitest e Supertest | CODIGO | `tests/orders.test.ts` |
| PRD-TEST-03 | `docs/PRD.md` | Estratégia de teste | Helpers de fixture reaproveitados na suíte nova | CODIGO | `tests/helpers/factories.ts` |
| PRD-TEST-04 | `docs/PRD.md` | Estratégia de teste | Teste de autorização do replay, exercitando o `requireRole` existente | CODIGO | `src/middlewares/auth.middleware.ts` (linha 49) |
| PRD-TEST-05 | `docs/PRD.md` | Estratégia de teste | Revisão de segurança com foco em HMAC e geração de secret | TRANSCRICAO | `[09:46] Sofia` |
| PRD-TEST-06 | `docs/PRD.md` | Estratégia de teste | Ausência de teste de carga e de meta de throughput, registrada como ausência | TRANSCRICAO | `[09:38] Diego` |

---

## RFC (`docs/RFC.md`)

| ID | Documento | Tipo | Conteúdo (resumo) | Fonte | Localização |
| --- | --- | --- | --- | --- | --- |
| RFC-META-01 | `docs/RFC.md` | Contexto | Revisores do RFC: os cinco participantes da reunião, com os papéis declarados | TRANSCRICAO | cabeçalho de `TRANSCRICAO.md`, bloco "Participantes" |
| RFC-META-02 | `docs/RFC.md` | Contexto | Status "Em revisão", por causa da sessão de revisão marcada antes de codar | TRANSCRICAO | `[09:50] Larissa` |
| RFC-META-03 | `docs/RFC.md` | Restrição | Estimativa de 3 sprints, incluindo a revisão de segurança | TRANSCRICAO | `[09:47] Larissa` |
| RFC-META-04 | `docs/RFC.md` | Convenção | Data do documento, 07/08/2026, e a data de registro dos ADRs. A transcrição informa apenas "quinta-feira, 09:00", sem data absoluta | AUTOR | convenção do autor, registrada na seção 0.4 do planejamento |
| RFC-PROP-01 | `docs/RFC.md` | Proposta | Outbox no MySQL, inserção dentro da transação de `changeStatus` | TRANSCRICAO | `[09:06] Diego` |
| RFC-PROP-02 | `docs/RFC.md` | Proposta | Worker em processo separado, polling de 2 segundos, instância única | TRANSCRICAO | `[09:11] Diego` |
| RFC-PROP-03 | `docs/RFC.md` | Proposta | Retry com backoff e dead letter queue em tabela separada | TRANSCRICAO | `[09:18] Diego` |
| RFC-PROP-04 | `docs/RFC.md` | Proposta | Autenticidade por HMAC-SHA256, com secret por endpoint | TRANSCRICAO | `[09:20] Sofia` |
| RFC-PROP-05 | `docs/RFC.md` | Proposta | Entrega at-least-once com snapshot do payload | TRANSCRICAO | `[09:25] Diego` |
| RFC-PROP-06 | `docs/RFC.md` | Proposta | Aderência ao que já existe: módulo no padrão de cinco arquivos da codebase | CODIGO | `src/modules/customers/customer.service.ts` |
| RFC-PROP-07 | `docs/RFC.md` | Proposta | Os erros `WEBHOOK_*` estendem `AppError` e são serializados sem alterar o middleware | CODIGO | `src/middlewares/error.middleware.ts` |
| RFC-PROP-08 | `docs/RFC.md` | Restrição | Se a inserção do evento falhar, a transação inteira sofre rollback | TRANSCRICAO | `[09:40] Bruno` |
| RFC-ALT-01 | `docs/RFC.md` | Alternativa | Disparo HTTP síncrono dentro de `changeStatus`. Trade-off: acopla a transação de pedidos à disponibilidade de terceiro | TRANSCRICAO | `[09:04] Bruno` |
| RFC-ALT-01a | `docs/RFC.md` | Alternativa | Diego classificou o disparo síncrono como "fora de questão" | TRANSCRICAO | `[09:06] Diego` |
| RFC-ALT-02 | `docs/RFC.md` | Alternativa | Redis Streams ou fila externa. Trade-off: custo de operação para time pequeno, e a publicação não participa da transação | TRANSCRICAO | `[09:07] Diego` |
| RFC-ALT-03 | `docs/RFC.md` | Alternativa | Trigger de banco notificando o worker. Trade-off: MySQL não tem `LISTEN/NOTIFY` | TRANSCRICAO | `[09:09] Diego` |
| RFC-ALT-03a | `docs/RFC.md` | Alternativa | A trigger foi proposta por Bruno antes de ser descartada | TRANSCRICAO | `[09:09] Bruno` |
| RFC-ALT-04 | `docs/RFC.md` | Alternativa | Secret global da plataforma. Trade-off: um vazamento comprometeria todos os clientes | TRANSCRICAO | `[09:21] Sofia` |
| RFC-ALT-05 | `docs/RFC.md` | Alternativa | Garantia exactly-once. Trade-off: exigiria coordenação bilateral | TRANSCRICAO | `[09:25] Diego` |
| RFC-ALT-06 | `docs/RFC.md` | Alternativa | 3 tentativas em vez de 5. Trade-off: mataria o evento em cerca de 30 minutos | TRANSCRICAO | `[09:16] Bruno` |
| RFC-ALT-07 | `docs/RFC.md` | Alternativa | Retry indefinido. Trade-off: o evento fica pendurado para sempre se o cliente sumir | TRANSCRICAO | `[09:15] Diego` |
| RFC-ALT-08 | `docs/RFC.md` | Alternativa | Renderizar o payload no envio. Trade-off: entregaria evento inconsistente se o pedido mudar no intervalo | TRANSCRICAO | `[09:51] Bruno` |
| RFC-ABERTO-01 | `docs/RFC.md` | Questão em aberto | Rate limiting de saída por cliente: 50 pedidos em um minuto viram 50 chamadas | TRANSCRICAO | `[09:38] Diego` |
| RFC-ABERTO-01a | `docs/RFC.md` | Questão em aberto | Larissa registrou como "observar e decidir depois" | TRANSCRICAO | `[09:39] Larissa` |
| RFC-ABERTO-02 | `docs/RFC.md` | Questão em aberto | Escala do worker: com múltiplos workers a ordenação por pedido se perde | TRANSCRICAO | `[09:12] Diego` |
| RFC-ABERTO-02a | `docs/RFC.md` | Questão em aberto | Caminhos possíveis citados: particionamento por `order_id` ou lock pessimista, adiados | TRANSCRICAO | `[09:13] Diego` |
| RFC-ABERTO-03 | `docs/RFC.md` | Questão em aberto | Permissões do CRUD de configuração: "por enquanto sim, mais pra frente a gente pode endurecer" | TRANSCRICAO | `[09:37] Sofia` |
| RFC-ABERTO-03a | `docs/RFC.md` | Questão em aberto | A pergunta que originou o adiamento foi de Marcos | TRANSCRICAO | `[09:36] Marcos` |
| RFC-IMP-01 | `docs/RFC.md` | Impacto | `changeStatus` ganha uma escrita a mais e passa a poder falhar por causa do módulo | TRANSCRICAO | `[09:41] Bruno` |
| RFC-IMP-02 | `docs/RFC.md` | Impacto | Operação passa a ter um segundo processo para implantar, monitorar e reiniciar | TRANSCRICAO | `[09:11] Diego` |
| RFC-IMP-03 | `docs/RFC.md` | Impacto | Quatro tabelas novas e uma migration aditiva | CODIGO | `prisma/schema.prisma` |
| RFC-IMP-04 | `docs/RFC.md` | Impacto | Middlewares e logger sem alteração, exceto estender a lista de campos redigidos do Pino | CODIGO | `src/shared/logger/index.ts` (linhas 4 a 11) |
| RFC-RISCO-01 | `docs/RFC.md` | Risco | Os seis riscos do RFC são os mesmos do PRD, em nível de arquitetura | TRANSCRICAO | `[09:22] Diego` |

---

## FDD (`docs/FDD.md`)

| ID | Documento | Tipo | Conteúdo (resumo) | Fonte | Localização |
| --- | --- | --- | --- | --- | --- |
| FDD-CTX-01 | `docs/FDD.md` | Contexto | O problema técnico é de atomicidade, não de transporte HTTP | TRANSCRICAO | `[09:06] Diego` |
| FDD-CTX-02 | `docs/FDD.md` | Contexto | `changeStatus` na linha 126 roda dentro de `$transaction` na linha 131, atualizando a order na 158 e o histórico na 159 | CODIGO | `src/modules/orders/order.service.ts` |
| FDD-CTX-03 | `docs/FDD.md` | Restrição | O estoque é movimentado condicionalmente, só em `PENDING → PAID` e nos cancelamentos vindos de `PAID` ou `PROCESSING` | CODIGO | `src/modules/orders/order.status.ts` (linhas 29 a 37) |
| FDD-OT-01 | `docs/FDD.md` | Objetivo técnico | Oito objetivos técnicos, cada um com medida ou invariante verificável | TRANSCRICAO | `[09:06] Diego` |
| FDD-DADOS-01 | `docs/FDD.md` | Decisão | Tabela `webhook_endpoints` **(nova)**: url, secret, `customer_id` e estado ativo | TRANSCRICAO | `[09:21] Bruno` |
| FDD-DADOS-02 | `docs/FDD.md` | Decisão | Tabela `webhook_outbox` **(nova)**, com estados pendente, processando, falhou e entregue | TRANSCRICAO | `[09:08] Diego` |
| FDD-DADOS-03 | `docs/FDD.md` | Decisão | Índices da outbox em status e `created_at`, no mesmo padrão que `Order` já usa | CODIGO | `prisma/schema.prisma` |
| FDD-DADOS-04 | `docs/FDD.md` | Decisão | Tabela `webhook_deliveries` **(nova)**: sucesso, payload, response e tempo de resposta | TRANSCRICAO | `[09:34] Marcos` |
| FDD-DADOS-05 | `docs/FDD.md` | Decisão | Tabela `webhook_dead_letter` **(nova)**: payload, motivo da falha e timestamp | TRANSCRICAO | `[09:18] Diego` |
| FDD-DADOS-06 | `docs/FDD.md` | Decisão | PK em UUID, seguindo o padrão do projeto | TRANSCRICAO | `[09:51] Larissa` |
| FDD-DADOS-07 | `docs/FDD.md` | Restrição | A convenção de UUID vale para os seis modelos de domínio; `OrderNumberSequence` usa `Int` por ser singleton | CODIGO | `prisma/schema.prisma` (linha 134) |
| FDD-DADOS-08 | `docs/FDD.md` | Restrição | Campos do `Order` disponíveis para o payload: `id`, `orderNumber`, `customerId`, `status`, `totalCents` | CODIGO | `prisma/schema.prisma` (linhas 75 a 81) |
| FDD-FLUXO-01 | `docs/FDD.md` | Fluxo | Inserção na outbox dentro da transação, após o histórico de status | TRANSCRICAO | `[09:06] Diego` |
| FDD-FLUXO-02 | `docs/FDD.md` | Fluxo | Ciclo do worker: lê os pendentes mais antigos em batch a cada 2 segundos | TRANSCRICAO | `[09:09] Diego` |
| FDD-FLUXO-03 | `docs/FDD.md` | Fluxo | Falha de entrega e agendamento do próximo retry conforme a progressão de backoff | TRANSCRICAO | `[09:17] Diego` |
| FDD-FLUXO-04 | `docs/FDD.md` | Fluxo | Replay a partir da dead letter queue, recolocando o evento como pendente | TRANSCRICAO | `[09:18] Diego` |
| FDD-FLUXO-05 | `docs/FDD.md` | Fluxo | Rotação de secret com grace period de 24 horas | TRANSCRICAO | `[09:21] Sofia` |
| FDD-PARAM-01 | `docs/FDD.md` | Requisito Não Funcional | `WEBHOOK_POLL_INTERVAL_MS` com default 2000 | TRANSCRICAO | `[09:09] Diego` |
| FDD-PARAM-02 | `docs/FDD.md` | Requisito Não Funcional | `WEBHOOK_HTTP_TIMEOUT_MS` com default 10000 | TRANSCRICAO | `[09:42] Diego` |
| FDD-PARAM-03 | `docs/FDD.md` | Requisito Não Funcional | `WEBHOOK_MAX_ATTEMPTS` com default 5 | TRANSCRICAO | `[09:15] Diego` |
| FDD-PARAM-04 | `docs/FDD.md` | Requisito Não Funcional | `WEBHOOK_BACKOFF_SCHEDULE` com 60, 300, 1800, 7200 e 43200 segundos | TRANSCRICAO | `[09:17] Diego` |
| FDD-PARAM-05 | `docs/FDD.md` | Requisito Não Funcional | `WEBHOOK_MAX_PAYLOAD_BYTES` com default 65536 | TRANSCRICAO | `[09:24] Larissa` |
| FDD-PARAM-06 | `docs/FDD.md` | Requisito Não Funcional | `WEBHOOK_SECRET_GRACE_HOURS` com default 24 | TRANSCRICAO | `[09:21] Sofia` |
| FDD-PARAM-07 | `docs/FDD.md` | Requisito Não Funcional | `WEBHOOK_DELIVERY_HISTORY_LIMIT` com default 100 | TRANSCRICAO | `[09:34] Marcos` |
| FDD-PARAM-08 | `docs/FDD.md` | Requisito Não Funcional | `WEBHOOK_BATCH_SIZE` com default 50. A reunião disse apenas "batch pequeno", sem número | AUTOR | derivação do FDD, sinalizada na seção 4.4 |
| FDD-PAYLOAD-01 | `docs/FDD.md` | Contrato | Corpo do evento: `event_id`, `event_type`, timestamp ISO 8601, `order_id`, `order_number`, `from_status`, `to_status`, `customer_id` e `total_cents` | TRANSCRICAO | `[09:43] Diego` |
| FDD-PAYLOAD-02 | `docs/FDD.md` | Contrato | O corpo não inclui os itens do pedido; quem precisar chama `GET /orders/:id` depois | TRANSCRICAO | `[09:44] Bruno` |
| FDD-HEADER-01 | `docs/FDD.md` | Contrato | `X-Event-Id`: UUID do evento, gerado na inserção na outbox | TRANSCRICAO | `[09:25] Diego` |
| FDD-HEADER-02 | `docs/FDD.md` | Contrato | `X-Signature`: HMAC-SHA256 do corpo | TRANSCRICAO | `[09:20] Sofia` |
| FDD-HEADER-03 | `docs/FDD.md` | Contrato | `X-Timestamp`: horário do envio, permite detectar replay attack | TRANSCRICAO | `[09:44] Diego` |
| FDD-HEADER-04 | `docs/FDD.md` | Contrato | `X-Webhook-Id`: identifica qual cadastro disparou, para o cliente com vários | TRANSCRICAO | `[09:44] Sofia` |
| FDD-HEADER-05 | `docs/FDD.md` | Contrato | `Content-Type: application/json` | TRANSCRICAO | `[09:44] Diego` |
| FDD-HEADER-06 | `docs/FDD.md` | Trade-off | Formato de transporte das duas assinaturas durante o grace period. A reunião fechou o grace, não o formato | AUTOR | derivação do FDD, sinalizada na seção 5.2 |
| FDD-CONTRATO-01 | `docs/FDD.md` | Contrato | `POST /api/v1/webhooks`, cadastro com secret devolvida uma única vez | TRANSCRICAO | `[09:31] Marcos` |
| FDD-CONTRATO-02 | `docs/FDD.md` | Contrato | `GET /api/v1/webhooks?customer_id=`, listagem por customer, sem expor a secret | TRANSCRICAO | `[09:33] Bruno` |
| FDD-CONTRATO-03 | `docs/FDD.md` | Contrato | `PATCH /api/v1/webhooks/:id`, edição do cadastro | TRANSCRICAO | `[09:33] Bruno` |
| FDD-CONTRATO-04 | `docs/FDD.md` | Contrato | `DELETE /api/v1/webhooks/:id`, remoção do cadastro | TRANSCRICAO | `[09:33] Bruno` |
| FDD-CONTRATO-04a | `docs/FDD.md` | Trade-off | Efeito do `DELETE` sobre eventos ainda pendentes na outbox. A reunião não tratou do caso | AUTOR | derivação do FDD, sinalizada na seção 5.4 |
| FDD-CONTRATO-05 | `docs/FDD.md` | Contrato | `POST /api/v1/webhooks/:id/rotate-secret`, rotação com grace de 24 horas | TRANSCRICAO | `[09:21] Sofia` |
| FDD-CONTRATO-06 | `docs/FDD.md` | Contrato | `GET /api/v1/webhooks/:id/deliveries`, últimas 100 entregas | TRANSCRICAO | `[09:34] Marcos` |
| FDD-CONTRATO-07 | `docs/FDD.md` | Contrato | `POST /api/v1/admin/webhooks/dead-letter/:id/replay`, restrito a `ADMIN` | TRANSCRICAO | `[09:35] Diego` |
| FDD-CONTRATO-08 | `docs/FDD.md` | Contrato | `publishWebhookEvent(tx, order, fromStatus, toStatus)`, recebendo o `tx` client | TRANSCRICAO | `[09:41] Bruno` |
| FDD-ERRO-01 | `docs/FDD.md` | Restrição | Todos os códigos do módulo usam o prefixo `WEBHOOK_` | TRANSCRICAO | `[09:29] Larissa` |
| FDD-ERRO-02 | `docs/FDD.md` | Restrição | O padrão a seguir é o de `InvalidStatusTransitionError`, que passa o código como segundo argumento | CODIGO | `src/shared/errors/http-errors.ts` (linha 45) |
| FDD-ERRO-03 | `docs/FDD.md` | Contrato | `WEBHOOK_NOT_FOUND`, 404 | TRANSCRICAO | `[09:28] Bruno` |
| FDD-ERRO-04 | `docs/FDD.md` | Contrato | `WEBHOOK_INVALID_URL`, 422, URL sem HTTPS | TRANSCRICAO | `[09:23] Sofia` |
| FDD-ERRO-05 | `docs/FDD.md` | Contrato | `WEBHOOK_SECRET_REQUIRED`, erro interno do worker | TRANSCRICAO | `[09:19] Sofia` |
| FDD-ERRO-06 | `docs/FDD.md` | Contrato | `WEBHOOK_PAYLOAD_TOO_LARGE`, 422, payload acima de 64 KB | TRANSCRICAO | `[09:24] Diego` |
| FDD-ERRO-07 | `docs/FDD.md` | Contrato | `WEBHOOK_DELIVERY_TIMEOUT`, cliente não respondeu em 10 segundos | TRANSCRICAO | `[09:42] Diego` |
| FDD-ERRO-08 | `docs/FDD.md` | Contrato | `WEBHOOK_MAX_RETRIES_EXCEEDED`, quinta tentativa falhou | TRANSCRICAO | `[09:17] Diego` |
| FDD-ERRO-09 | `docs/FDD.md` | Contrato | `WEBHOOK_DEAD_LETTER_NOT_FOUND`, 404 no replay | TRANSCRICAO | `[09:35] Diego` |
| FDD-ERRO-10 | `docs/FDD.md` | Contrato | `WEBHOOK_ENDPOINT_INACTIVE`, 409, rotação em endpoint inativo | TRANSCRICAO | `[09:21] Bruno` |
| FDD-ERRO-11 | `docs/FDD.md` | Trade-off | Tensão entre a validação Zod de `[09:23] Sofia` e o código `WEBHOOK_INVALID_URL` de `[09:28] Bruno`, resolvida em duas camadas | CODIGO | `src/middlewares/validate.middleware.ts` |
| FDD-INV-01 | `docs/FDD.md` | Restrição | INV-01: não existe mudança de status commitada sem o evento inserido | TRANSCRICAO | `[09:40] Bruno` |
| FDD-INV-02 | `docs/FDD.md` | Restrição | INV-02: o `event_id` é imutável em todo o ciclo de vida, inclusive no replay | TRANSCRICAO | `[09:25] Diego` |
| FDD-INV-03 | `docs/FDD.md` | Restrição | INV-03: nenhum corpo sai da plataforma sem assinatura HMAC válida | TRANSCRICAO | `[09:19] Sofia` |
| FDD-INV-04 | `docs/FDD.md` | Restrição | INV-04: o corpo entregue é o snapshot do instante da transição | TRANSCRICAO | `[09:52] Larissa` |
| FDD-INV-05 | `docs/FDD.md` | Restrição | INV-05: um evento só é considerado entregue com resposta `2xx` | TRANSCRICAO | `[09:15] Diego` |
| FDD-RESIL-01 | `docs/FDD.md` | Trade-off | Circuit breaker é sugerido pelo prompt do curso, não foi discutido na reunião e ficou como exclusão explícita | AUTOR | derivação do FDD, sinalizada nas seções 3 e 6.3 |
| FDD-OBS-01 | `docs/FDD.md` | Requisito Não Funcional | Métrica de latência de entrega ponta a ponta, contra o teto de 10 segundos | TRANSCRICAO | `[09:02] Marcos` |
| FDD-OBS-02 | `docs/FDD.md` | Requisito Não Funcional | Métrica de duração da chamada HTTP, que isola a lentidão do cliente | TRANSCRICAO | `[09:42] Diego` |
| FDD-OBS-03 | `docs/FDD.md` | Requisito Não Funcional | Métrica de taxa de sucesso por endpoint, já que não há alerta por e-mail nesta fase | TRANSCRICAO | `[09:37] Larissa` |
| FDD-OBS-04 | `docs/FDD.md` | Requisito Não Funcional | Métricas de profundidade da outbox e de idade do evento pendente mais antigo | TRANSCRICAO | `[09:08] Diego` |
| FDD-OBS-05 | `docs/FDD.md` | Requisito Não Funcional | Métrica de tamanho da dead letter queue | TRANSCRICAO | `[09:18] Diego` |
| FDD-OBS-06 | `docs/FDD.md` | Requisito Não Funcional | Logs estruturados pelo Pino, com `base`, timestamp ISO e redação de campos sensíveis | CODIGO | `src/shared/logger/index.ts` |
| FDD-OBS-07 | `docs/FDD.md` | Requisito Não Funcional | Correlação por `event_id` em todo log do worker | TRANSCRICAO | `[09:25] Diego` |
| FDD-OBS-08 | `docs/FDD.md` | Requisito Não Funcional | Painéis e alertas internos do time de plataforma, não painel de cliente | TRANSCRICAO | `[09:40] Larissa` |
| FDD-DEP-01 | `docs/FDD.md` | Dependência | Nenhuma dependência nova; todas as versões são as já declaradas no projeto | CODIGO | `prisma/schema.prisma` |
| FDD-DEP-02 | `docs/FDD.md` | Dependência | O worker abre a própria instância de Prisma pelo factory existente | CODIGO | `src/config/database.ts` |
| FDD-COMPAT-01 | `docs/FDD.md` | Restrição | A migration é aditiva: quatro tabelas novas, sem alteração em tabela existente | CODIGO | `prisma/schema.prisma` |
| FDD-COMPAT-02 | `docs/FDD.md` | Restrição | A API sobe sem o worker; os eventos se acumulam e são entregues quando ele subir | TRANSCRICAO | `[09:11] Diego` |
| FDD-AC-01 | `docs/FDD.md` | Critério de aceite | 18 critérios técnicos verificáveis, com código de erro, status e verificação de banco | TRANSCRICAO | `[09:34] Bruno` |
| FDD-AC-02 | `docs/FDD.md` | Critério de aceite | A suíte existente de pedidos continua passando sem alteração | CODIGO | `tests/orders.test.ts` |
| FDD-INTEG-01 | `docs/FDD.md` | Integração | `order.service.ts`: `publishWebhookEvent` chamado dentro da transação, após o histórico | CODIGO | `src/modules/orders/order.service.ts` |
| FDD-INTEG-02 | `docs/FDD.md` | Integração | `order.status.ts`: define o domínio de `from_status` e `to_status` e os status assináveis | CODIGO | `src/modules/orders/order.status.ts` |
| FDD-INTEG-03 | `docs/FDD.md` | Integração | `http-errors.ts` e `app-error.ts`: classes base dos erros `WEBHOOK_*` | CODIGO | `src/shared/errors/app-error.ts` |
| FDD-INTEG-04 | `docs/FDD.md` | Integração | `error.middleware.ts`: absorve os erros novos sem nenhuma alteração | CODIGO | `src/middlewares/error.middleware.ts` |
| FDD-INTEG-05 | `docs/FDD.md` | Integração | `auth.middleware.ts`: `authenticate` nas rotas e `requireRole('ADMIN')` no replay | CODIGO | `src/middlewares/auth.middleware.ts` |
| FDD-INTEG-06 | `docs/FDD.md` | Integração | `logger/index.ts`: estender `redactPaths` para cobrir secret e assinatura | CODIGO | `src/shared/logger/index.ts` |
| FDD-INTEG-07 | `docs/FDD.md` | Integração | `server.ts`: molde do entry-point novo, com `bootstrap`, `SIGINT`, `SIGTERM` e `$disconnect` | CODIGO | `src/server.ts` |
| FDD-INTEG-08 | `docs/FDD.md` | Integração | `routes/index.ts`: registro do router de webhooks em `buildApiRouter` | CODIGO | `src/routes/index.ts` |
| FDD-INTEG-09 | `docs/FDD.md` | Integração | `customers/`: molde de módulo de cinco arquivos a espelhar | CODIGO | `src/modules/customers/customer.service.ts` |
| FDD-INTEG-10 | `docs/FDD.md` | Integração | `order.routes.ts`: padrão de rota com `router.use(authenticate)` e `validate` por rota | CODIGO | `src/modules/orders/order.routes.ts` |
| FDD-INTEG-11 | `docs/FDD.md` | Integração | `schema.prisma`: quatro modelos novos e uma migration | CODIGO | `prisma/schema.prisma` |
| FDD-INTEG-12 | `docs/FDD.md` | Integração | Módulo novo `src/modules/webhooks/` **(novo)**, no padrão de cinco arquivos | TRANSCRICAO | `[09:27] Bruno` |
| FDD-INTEG-13 | `docs/FDD.md` | Integração | Entry-point novo `src/worker.ts` **(novo)** e script `npm run worker` **(novo)** | TRANSCRICAO | `[09:11] Larissa` |
| FDD-INTEG-14 | `docs/FDD.md` | Integração | `tests/orders.test.ts`: referência de teste de não regressão da transação | CODIGO | `tests/orders.test.ts` |
| FDD-RISCO-01 | `docs/FDD.md` | Risco | Sete riscos técnicos, incluindo crescimento indefinido das tabelas sem rotina de arquivamento | TRANSCRICAO | `[09:08] Diego` |

---

## ADRs (`docs/adrs/`)

| ID | Documento | Tipo | Conteúdo (resumo) | Fonte | Localização |
| --- | --- | --- | --- | --- | --- |
| ADR-001 | `docs/adrs/ADR-001-outbox-no-mysql.md` | Decisão | Padrão Outbox no MySQL, inserção na mesma transação de `changeStatus` | TRANSCRICAO | `[09:06] Diego` |
| ADR-001a | `docs/adrs/ADR-001-outbox-no-mysql.md` | Decisão | Fechamento da decisão pela Tech Lead | TRANSCRICAO | `[09:08] Larissa` |
| ADR-002 | `docs/adrs/ADR-002-worker-separado-em-polling.md` | Decisão | Worker em processo separado, polling de 2 segundos | TRANSCRICAO | `[09:11] Diego` |
| ADR-002a | `docs/adrs/ADR-002-worker-separado-em-polling.md` | Decisão | Aceite explícito dos 2 segundos de latência mínima | TRANSCRICAO | `[09:10] Larissa` |
| ADR-003 | `docs/adrs/ADR-003-retry-com-backoff-e-dlq.md` | Decisão | Retry com backoff, 5 tentativas, e DLQ em tabela separada | TRANSCRICAO | `[09:17] Diego` |
| ADR-003a | `docs/adrs/ADR-003-retry-com-backoff-e-dlq.md` | Trade-off | Aceite da janela de aproximadamente 15 horas pelo PM | TRANSCRICAO | `[09:17] Marcos` |
| ADR-004 | `docs/adrs/ADR-004-hmac-sha256-secret-por-endpoint.md` | Decisão | HMAC-SHA256, secret por endpoint, rotação com grace de 24 horas | TRANSCRICAO | `[09:21] Sofia` |
| ADR-005 | `docs/adrs/ADR-005-at-least-once-com-x-event-id.md` | Decisão | Entrega at-least-once, com deduplicação pelo cliente via `X-Event-Id` | TRANSCRICAO | `[09:25] Diego` |
| ADR-005a | `docs/adrs/ADR-005-at-least-once-com-x-event-id.md` | Decisão | Fechamento da decisão pela Tech Lead | TRANSCRICAO | `[09:26] Larissa` |
| ADR-006 | `docs/adrs/ADR-006-reuso-dos-padroes-existentes.md` | Decisão | Reuso dos padrões existentes do projeto, sem infraestrutura própria do módulo | TRANSCRICAO | `[09:30] Larissa` |
| ADR-006a | `docs/adrs/ADR-006-reuso-dos-padroes-existentes.md` | Decisão | O ADR que referencia o código: 15 caminhos reais do repositório | CODIGO | `src/modules/customers/customer.service.ts` |
| ADR-007 | `docs/adrs/ADR-007-snapshot-do-payload-na-insercao.md` | Decisão | Snapshot do payload renderizado no momento da inserção na outbox | TRANSCRICAO | `[09:52] Larissa` |
| ADR-META | `docs/adrs/README.md` | Convenção | Status `Aceito` e data de registro 07/08/2026 10:55 nos sete ADRs. A transcrição não informa data absoluta | AUTOR | convenção do autor, registrada na seção 0.4 do planejamento |

---

## Itens da reunião deliberadamente ausentes dos documentos

Rastreabilidade também é registrar o que foi dito e **não** virou conteúdo. Estes itens existem na
transcrição e não aparecem nos documentos como requisito, decisão ou capacidade. A coluna
`Documento` indica onde cada um foi parar, quando foi para algum lugar.

| ID | Documento | Tipo | Conteúdo (resumo) | Fonte | Localização |
| --- | --- | --- | --- | --- | --- |
| NAO-01 | `docs/PRD.md` | Item corrigido na reunião | Afirmação de que o `customer_id` vem implícito do JWT, corrigida ainda na call. Vale a versão final de `[09:32] Larissa`, confirmada pelo código em `PRD-FR-02c` | TRANSCRICAO | `[09:31] Marcos` |
| NAO-02 | `docs/RFC.md` | Alternativa descartada | Redis Streams como transporte. Não é proposta ativa em documento nenhum, aparece só como alternativa no RFC e no ADR-001 | TRANSCRICAO | `[09:07] Diego` |
| NAO-03 | `docs/RFC.md` | Alternativa descartada | Trigger de banco para notificar o worker. Aparece só como alternativa | TRANSCRICAO | `[09:09] Diego` |
| NAO-04 | nenhum, por decisão | Ruído | Conversa lateral: atraso na entrada, saídas de participantes e despedidas. Sem impacto documental | TRANSCRICAO | `[09:05] Diego` |
| NAO-05 | `docs/PRD.md` | Dependência | Marcação de sessão de revisão do design doc. Virou dependência organizacional, não requisito de produto | TRANSCRICAO | `[09:50] Larissa` |

---

## Cobertura

São **232 itens rastreados**, distribuídos assim:

| Fonte | Linhas | Proporção |
| --- | --- | --- |
| `TRANSCRICAO` | 186 | 80 por cento |
| `CODIGO` | 38 | 16 por cento |
| `AUTOR` | 8 | 3 por cento |

Contra os critérios de aceite do desafio:

| Métrica | Meta | Resultado |
| --- | --- | --- |
| Itens dos documentos com linha correspondente | ≥ 80 por cento | cobertos todos os requisitos funcionais, requisitos não funcionais, decisões, alternativas, questões em aberto, contratos de endpoint, códigos de erro, invariantes, parâmetros, riscos, dependências e pontos de integração dos quatro documentos |
| Linhas com `Fonte = TRANSCRICAO` e timestamp válido | ≥ 70 por cento | 80 por cento |
| Linhas com `Fonte = CODIGO` e caminho existente | ≥ 5 | 38, todas conferidas pelo check 4 do `qa.sh` |
| Pares timestamp e falante conferidos contra a transcrição | 100 por cento | validado pelo check 5b do `qa.sh` |

As 8 linhas `AUTOR` são a medida mais direta de quanto deste pacote não veio da reunião: 2 convenções
de data, 1 de prioridade de requisito, 1 de classificação de risco e 4 derivações técnicas do FDD.
Nenhuma delas cria requisito, contrato ou capacidade da feature.

Os caminhos marcados **(novo)** são propostos pela feature e por isso constam da allowlist do
`qa.sh`. Todos os demais existem no repositório.

## Documentos relacionados

- [PRD](PRD.md), [RFC](RFC.md), [FDD](FDD.md) e os [7 ADRs](adrs/README.md)
- [Enunciado original do desafio](enunciado-original.md)
