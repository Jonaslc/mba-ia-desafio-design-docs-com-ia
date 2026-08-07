# Planejamento de Execução — Desafio "Da Reunião ao Documento"

> Documento de trabalho (não é entregável). Serve de roteiro de execução e de matéria-prima
> para a seção "Workflow adotado" do `README.md` final.
>
> **Este documento é autossuficiente.** Foi escrito para ser retomado por um agente sem nenhum
> contexto prévio da conversa que o originou. Comece pela seção 0.

---

## 0. Retomada a frio — leia primeiro

### 0.1 Onde estão as coisas

| O quê | Caminho absoluto |
| --- | --- |
| Repositório de trabalho (cwd) | `/home/sankhya/Desenvolvimento/cursor/ws_mba/mba-ia-desafio-design-docs-com-ia` |
| Enunciado completo + critérios de aceite | `docs/enunciado-original.md` |
| Transcrição da reunião (fonte primária) | `TRANSCRICAO.md` |
| Material do curso (templates e prompts) | `/home/sankhya/Desenvolvimento/cursor/ws_mba/Design Docs/Design Docs/` |
| Marketplace de plugins | `/home/sankhya/Desenvolvimento/cursor/ws_mba/claude-mkt-place` |

⚠️ O material do curso tem **pasta aninhada de mesmo nome** e arquivos com hash do Notion no fim.
**Os prompts do professor são ponto de partida obrigatório para o PRD e o FDD** — caminhos exatos e
adaptações necessárias na **seção 3.0**.

⚠️ **Não existe template de RFC no material do curso** — só uma linha de definição na "Classificação
geral de documentos". O formato do RFC deve ser derivado da lista de seções obrigatórias do
requisito 2 do enunciado, não de um template do curso.

### 0.2 Regras invioláveis

1. **Não alterar `src/`, `prisma/`, `tests/` nem configurações.** A entrega é puramente documental.
2. **Não alterar `TRANSCRICAO.md`.**
3. **Nada entra em documento sem origem rastreável** — timestamp `[hh:mm] Nome` da transcrição ou
   caminho de arquivo real. Sem âncora, corta.
4. **Todos os documentos em português do Brasil** (o enunciado e a transcrição são PT-BR; os plugins
   de ADR geram em inglês por padrão — passar `--language=pt-BR` ou traduzir).
5. **Itens descartados na reunião não viram requisito.** Ver seção 3.2.

### 0.3 Participantes da reunião (revisores do RFC)

| Nome | Papel |
| --- | --- |
| Larissa | Tech Lead (conduziu a reunião) |
| Marcos | Product Manager |
| Bruno | Engenheiro Pleno, time de Pedidos |
| Diego | Engenheiro Sênior, time de Plataforma |
| Sofia | Engenheira de Segurança |

### 0.4 Datas — convenção definida pelo autor

A transcrição informa apenas "**Data:** quinta-feira, 09:00", **sem data absoluta**. O autor definiu
a convenção abaixo. Usar exatamente estes valores em todos os documentos:

| Campo | Valor | Natureza |
| --- | --- | --- |
| **Data de registro dos ADRs** | `07/08/2026 10:55` | convenção do autor |
| **Data do RFC** | `07/08/2026` | convenção do autor |
| Data da reunião | `quinta-feira, 06/08/2026` | derivada: dia anterior, coerente com "quinta-feira" |
| Horário da reunião | `09:00 às 09:53` | rastreável — timestamps da transcrição |
| Prazo de entrega | `fim de novembro` | rastreável — `[09:45]` Marcos |

⚠️ **07/08/2026 é sexta-feira.** Por isso a data serve como *registro do documento* (feito no dia
seguinte à reunião), **nunca como data da reunião** — dizer que a reunião foi em 07/08 contradiz o
"quinta-feira" da transcrição e queima o critério de consistência geral.

As três primeiras linhas são convenção editorial, não fato da transcrição. No `TRACKER.md`, se
alguma delas virar linha, marcar a origem como convenção do autor, não como `TRANSCRICAO`.

### 0.5 Estado de progresso

Ver **seção 13** no fim deste documento. Atualize-a ao concluir cada fase — é o que permite retomar
de onde parou após um `/clear`.

---

## 1. Situação atual (baseline verificada)

| Item | Estado |
| --- | --- |
| Fork clonado | ✅ `mba-ia-desafio-design-docs-com-ia`, branch `main`, working tree limpo |
| `TRANSCRICAO.md` | ✅ 323 linhas, 155 falas com timestamp `[hh:mm] Nome` — não alterar |
| `docs/PRD.md`, `RFC.md`, `FDD.md`, `TRACKER.md` | ⬜ stubs de 3 linhas ("documento a ser elaborado") |
| `docs/adrs/` | ⬜ só `README.md` genérico, nenhum ADR |
| `README.md` da raiz | ⬜ stub criado; enunciado preservado em `docs/enunciado-original.md` |
| Código (`src/`, `prisma/`, `tests/`) | 🔒 51 arquivos, **não alterar** (restrição absoluta) |
| Plugins Claude Code | ✅ `adrs-management`, `diagrams-generator`, `project-analizer`, `development-guidelines` |
| Material do curso | ✅ `../Design Docs/` — templates de PRD, FDD, HLD e prompts do professor |

**Ação imediata — ✅ concluída:** enunciado movido para `docs/enunciado-original.md` (via `git mv`,
preservando histórico) e `README.md` recriado como stub, no mesmo padrão dos demais documentos, com
as seções obrigatórias do requisito 6 sinalizadas em comentário e um índice de entregáveis.

---

## 2. Estratégia geral

O desafio é de **rastreabilidade**, não de escrita. O critério que reprova é "inventou requisito sem
origem". Logo, a ordem de trabalho inverte o instinto natural: **primeiro extrair e catalogar as
evidências, depois escrever os documentos a partir do catálogo** — nunca direto da transcrição.

```
Fase 0  Extração        →  catálogo de evidências (decisões, RFs, não-escopo, âncoras de código)
Fase 1  ADRs (7)        →  esqueleto das decisões
Fase 2  RFC             →  proposta + alternativas + questões em aberto (linka ADRs)
Fase 3  FDD             →  implementação + integração com o código
Fase 4  PRD             →  consolidação alto nível
Fase 5  TRACKER         →  varredura de todos os docs prontos
Fase 6  README + QA     →  processo + checklist item a item
```

O Tracker sai da Fase 0 já 70% pronto (o catálogo *é* o tracker embrionário) e é fechado na Fase 5.

**Regra de ouro operacional:** nenhuma frase entra em documento sem timestamp ou caminho de arquivo
associado no catálogo. Se a IA escrever algo sem âncora, corta.

---

## 3. Fase 0 — Extração e catalogação

Produz **quatro** arquivos de trabalho em `docs/_processo/`: os três catálogos abaixo **mais
`diario.md`**, criado vazio já nesta fase e alimentado a cada iteração (sem ele, a seção "Iterações e
ajustes" do README da Fase 6 não tem como ser escrita com honestidade).

### 3.0 Prompts

Há duas famílias de prompts em jogo: os **prompts do curso** (ponto de partida obrigatório, o
enunciado manda aproveitá-los) e os **prompts próprios** de extração e guard-rail. Os do curso
definem o *formato de saída*; os próprios garantem a *rastreabilidade*. Usar os dois juntos.

#### 3.0.1 Prompts do curso — base obrigatória para PRD e FDD

Caminho raiz: `/home/sankhya/Desenvolvimento/cursor/ws_mba/Design Docs/Design Docs/`

| Prompt | Arquivo | Usar na |
| --- | --- | --- |
| Entrevista para gerar PRD | `PRD de Feature/Prompt de Entrevista para Gerar PRD para desenvolv 2eea74e2947283c7beba01a4af8508bc.md` | Fase 4 |
| Geração de FDD | `Design e Arquitetura/Prompt para geração de um FDD 08fa74e2947283a5a6ec0184abbccb68.md` | Fase 3 |
| Geração de diagramas Mermaid | `Design e Arquitetura/Prompt para geração de diagramas Mermaid (Claude - 183a74e294728208ba0601799158e28d.md` | Fase 3 (bônus) |
| Geração de diagramas C4 | `Design e Arquitetura/Prompt para geração de diagramas C4 (Claude - Suba e13a74e2947283f6b33801c442783567.md` | Fase 3 (bônus) |
| Geração de HLD | `Design e Arquitetura/Prompt para geração de um HLD 488a74e2947283309e910188595d381a.md` | referência de estilo |

Exemplos prontos, úteis como calibragem de profundidade:
`PRD de Feature/Exemplo de PRD para Feature (Catálogo de eCommerce …).md` e
`Design e Arquitetura/Feature Design Doc - Rate Limiter ….md`.

**O esqueleto de saída de cada prompt é o "formato apresentado no curso" que o enunciado cobra.**
Os documentos devem sair exatamente na estrutura de títulos dos blocos "Esqueleto de PRD (modelo de
saída)" e "Esqueleto de FDD (modelo de saída)", com as adaptações da tabela abaixo.

#### 3.0.2 Adaptações obrigatórias — os prompts do curso não servem como estão

Os dois prompts são **prompts de entrevista**: fazem uma pergunta por vez e esperam a resposta do
usuário. Neste desafio o entrevistado não é uma pessoa: **é a transcrição**. Rodá-los sem adaptação
abre uma entrevista de 12 etapas perguntando coisas cuja resposta está em `TRANSCRICAO.md`.

| # | Conflito | Adaptação |
| --- | --- | --- |
| 1 | Modo entrevista, uma pergunta por vez | Substituir o entrevistado pela transcrição: a IA "entrevista" `TRANSCRICAO.md` + catálogos. Só perguntar ao autor o que **não** existir em nenhuma fonte |
| 2 | **"Defaults Inteligentes"** do prompt de PRD (p95 < 150 ms, 99.9% de disponibilidade, etc.) | **Desativar.** Injetam RNFs sem origem — violação direta da regra de rastreabilidade e do critério "não contradiz a transcrição". Só valem números ditos na reunião: 10 s de latência `[09:02]`, polling de 2 s `[09:09]`, timeout de 10 s `[09:42]`, 64 KB `[09:24]`, 5 tentativas `[09:17]` |
| 3 | Esqueleto de FDD do curso tem 10 seções e **não tem "Integração com o sistema existente"** | Acrescentar como **seção 11 do FDD**, obrigatória neste desafio, com ≥4 caminhos reais |
| 4 | Seção 6 do FDD trata "matriz de erros" como bullet | Renderizar como **tabela** com os códigos `WEBHOOK_*`, status HTTP e tratamento |
| 5 | Ambos oferecem exportar em JSON no fim | Ignorar: a entrega é Markdown |
| 6 | Ambos proíbem travessão "—" e pedem PT-BR | **Manter**, é regra de estilo do curso; vale para todos os documentos entregues |
| 7 | Nenhum dos dois exige citar fonte | Encadear com o **Prompt B** abaixo, que impõe a âncora por item |

Ordem de aplicação nas fases 3 e 4: esqueleto do curso (formato) → catálogos da Fase 0 (conteúdo) →
Prompt B (rastreabilidade) → revisão crítica.

#### 3.0.3 Prompts próprios

Estes dois complementam os do curso e servem também para o requisito "≥2 prompts customizados em
blocos de código" do README — o requisito aceita prompts **adaptados**, então as adaptações da
tabela 3.0.2 também contam e são o material mais interessante para mostrar lá.

**Prompt A — extração com âncora obrigatória (Fase 0):**

```
Você vai extrair evidências de TRANSCRICAO.md, não resumir.

Para cada item que identificar, produza uma linha de tabela com:
  timestamp exato | falante | classificação | conteúdo em uma frase

Classifique cada item em exatamente uma categoria:
  DECISAO_FECHADA  — houve acordo explícito na call
  REQUISITO        — funcionalidade pedida e aceita
  RESTRICAO        — limite técnico, de segurança ou de prazo
  DESCARTADO       — proposto e rejeitado (registre o motivo da rejeição)
  ADIADO           — empurrado para fase futura (registre para quando)
  EM_ABERTO        — levantado e não decidido
  RUIDO            — conversa lateral sem impacto no documento

Regras:
- Não infira nada que não esteja dito literalmente.
- Quando um ponto for dito e depois CORRIGIDO mais adiante na call, registre as duas
  falas e marque explicitamente qual prevalece.
- Se não conseguir citar timestamp, não inclua o item.
```

**Prompt B — guard-rail de geração (Fases 1 a 4):**

```
Escreva <DOCUMENTO> seguindo as seções obrigatórias de docs/enunciado-original.md (requisito <N>).

Fontes permitidas, nesta ordem de precedência:
  1. docs/_processo/catalogo-decisoes.md
  2. docs/_processo/mapa-codigo.md
  3. TRANSCRICAO.md (apenas para conferir citação literal)

Proibições:
- Não incluir nada que conste em docs/_processo/catalogo-nao-escopo.md como
  DESCARTADO ou ADIADO, exceto na seção "Fora de escopo" e identificado como tal.
- Não citar caminho de arquivo que não exista em src/, prisma/ ou tests/, salvo
  quando for arquivo NOVO proposto pela feature — nesse caso marque como "(novo)".
- Não usar adjetivo sem número ("performático", "escalável", "robusto"). Se houver
  meta, cite o valor e o timestamp de origem.

Ao fim, liste em tabela separada toda afirmação que você não conseguiu ancorar em
timestamp ou arquivo. Essa lista deve vir vazia; se não vier, é o que eu vou cortar.
```


### 3.1 `catalogo-decisoes.md`
Toda decisão **fechada** na reunião, com timestamp e falante. Já levantadas na leitura inicial:

| # | Decisão | Origem |
| --- | --- | --- |
| D1 | Padrão Outbox no MySQL, na mesma transação do `changeStatus` | `[09:06]` Diego, `[09:08]` Larissa |
| D2 | Worker em processo separado, polling de 2s | `[09:09]`–`[09:11]` Diego/Larissa |
| D3 | Retry 5 tentativas, backoff 1m/5m/30m/2h/12h | `[09:17]` Diego/Larissa |
| D4 | DLQ em tabela separada `webhook_dead_letter` + replay manual | `[09:18]` Diego |
| D5 | HMAC-SHA256, secret por endpoint, rotação com grace de 24h | `[09:20]`–`[09:22]` Sofia |
| D6 | At-least-once com `X-Event-Id` (UUID) para dedup no cliente | `[09:24]`–`[09:26]` Diego |
| D7 | Reuso dos padrões do projeto (AppError, Pino, error middleware, módulos, prefixo `WEBHOOK_`) | `[09:27]`–`[09:30]` Bruno/Larissa |
| D8 | Snapshot do payload renderizado na inserção da outbox | `[09:52]` Larissa/Diego/Bruno |
| D9 | Filtro de status aplicado **na inserção** da outbox, não no envio | `[09:34]` Bruno/Diego |
| D10 | Replay de DLQ exige role ADMIN, reusando `requireRole` | `[09:36]` Sofia/Larissa |
| D11 | Timeout HTTP de 10s por tentativa | `[09:42]` Diego |
| D12 | UUID como PK da outbox (padrão do projeto) | `[09:51]` Larissa |

### 3.2 `catalogo-nao-escopo.md` — **o mais crítico**
O enunciado avisa que a IA vai contrabandear itens descartados para dentro dos requisitos.
Itens explicitamente fora, com a razão e o timestamp:

| Item | Status | Origem |
| --- | --- | --- |
| Alerta por e-mail quando webhook falha | **Adiado** (próxima fase) | `[09:37]`–`[09:38]` Larissa |
| Dashboard visual para o cliente | **Descartado** (projeto do time de frontend) | `[09:40]` Larissa |
| Rate limiting de saída por cliente | **Em aberto** — "observar e decidir depois" | `[09:39]` Diego/Larissa |
| Redis Streams / infra nova | **Descartado** (overengineering p/ time pequeno) | `[09:07]` Diego |
| Trigger de banco em vez de polling | **Descartado** (MySQL não tem LISTEN/NOTIFY) | `[09:09]` Diego |
| Retry indefinido / 3 tentativas | **Descartado** | `[09:15]`, `[09:16]` |
| Ordering global entre pedidos | **Limitação conhecida**, não requisito | `[09:13]` Larissa |
| Arquivamento de linhas entregues (30 dias) | **Fora do escopo desta feature** | `[09:08]` Diego |
| Endurecer roles do CRUD de webhook | **Adiado** ("mais pra frente") | `[09:37]` Sofia |
| Múltiplos workers em paralelo | **Futuro** | `[09:13]` Diego |

⚠️ **Armadilha nº 1:** `[09:31]` Marcos diz que `customer_id` vem implícito do JWT — e é
**corrigido** em `[09:32]`–`[09:33]` por Bruno e Larissa: o JWT é do usuário operador, então o
`customer_id` vem no body/path. A IA quase certamente vai registrar a versão errada. Documentar a
versão final.

⚠️ **Armadilha nº 2:** `X-Signature` (`[09:20]`) vs. o conjunto final de headers (`[09:44]`–`[09:45]`):
`X-Event-Id`, `X-Signature`, `X-Timestamp`, `X-Webhook-Id`, `Content-Type`.

### 3.3 `mapa-codigo.md` — âncoras reais para o FDD
Levantadas e conferidas no repositório:

| Caminho | Papel na integração |
| --- | --- |
| `src/modules/orders/order.service.ts` | `changeStatus` (linha 126) — ponto de inserção na outbox dentro da transação |
| `src/modules/orders/order.status.ts` | máquina de estados — define os `from_status`/`to_status` válidos |
| `src/shared/errors/http-errors.ts` | `AppError`, `ConflictError`, `InvalidStatusTransitionError`, `InsufficientStockError` — modelo para os erros `WEBHOOK_*` |
| `src/middlewares/auth.middleware.ts` | `requireRole` (linha 49) — reuso no endpoint de replay |
| `src/middlewares/error.middleware.ts` | tratamento centralizado — absorve os novos erros sem alteração |
| `src/shared/logger/index.ts` | Pino — logging do worker |
| `src/server.ts` | modelo para o novo entry-point `src/worker.ts` |
| `src/routes/index.ts` | registro das rotas do módulo |
| `prisma/schema.prisma` | modelos novos: `WebhookEndpoint`, `WebhookOutbox`, `WebhookDelivery`, `WebhookDeadLetter` |
| `src/modules/customers/` | padrão de módulo (controller/service/repository/routes/schemas) a espelhar |

**Ferramenta útil aqui:** `/project-analizer:generate-architectural-report` para consolidar padrões do
código existente — alimenta o ADR de reuso e a seção "Integração com o sistema existente".

---

## 4. Fase 1 — ADRs (7 arquivos)

Cobrem as 6 decisões obrigatórias + 1 secundária relevante:

| Arquivo | Decisão | Alternativa real a registrar |
| --- | --- | --- |
| `ADR-001-outbox-no-mysql.md` | D1 | Redis Streams `[09:07]`; disparo síncrono `[09:04]` |
| `ADR-002-worker-separado-em-polling.md` | D2 | Trigger de banco `[09:09]`; worker no processo da API `[09:11]` |
| `ADR-003-retry-com-backoff-e-dlq.md` | D3+D4 | 3 tentativas `[09:16]`; retry indefinido `[09:15]`; flag `failed` na própria outbox `[09:17]` |
| `ADR-004-hmac-sha256-secret-por-endpoint.md` | D5 | Secret global da plataforma `[09:21]` |
| `ADR-005-at-least-once-com-x-event-id.md` | D6 | Exactly-once com coordenação bilateral `[09:25]` |
| `ADR-006-reuso-dos-padroes-existentes.md` | D7 | **Este é o ADR que cita arquivos reais** (critério obrigatório) |
| `ADR-007-snapshot-do-payload-na-insercao.md` | D8 | Renderizar payload no momento do envio `[09:52]` |

Formato MADR: Status / Contexto / Decisão / Alternativas Consideradas / Consequências (positivas e
negativas com trade-off explícito). Status = `Aceito` para todos; data = `07/08/2026 10:55` nos sete
(ver seção 0.4 — é data de registro, não da reunião).

**Nota sobre o plugin `adrs-management`:** ele faz *engenharia reversa* de ADRs a partir de código já
escrito (`/adr-map` → `/adr-identify` → `/adr-generate`). Aqui a feature **ainda não existe no
código**, então rodar o fluxo completo produziria ADRs do OMS atual, não dos webhooks. Uso recomendado:
aproveitar o **template/formato** do `adr-generator` e alimentá-lo com o `catalogo-decisoes.md`, e usar
`/adr-link` no fim para gerar as referências cruzadas entre os 7 ADRs.

---

## 5. Fase 2 — RFC (`docs/RFC.md`)

Conciso, 2–4 páginas. Não repetir detalhe de implementação.

- **Metadados:** autor = você; data = `07/08/2026` (seção 0.4); revisores = Larissa, Marcos, Bruno,
  Diego, Sofia (papéis na seção 0.3); status = `Em revisão`.
- **Alternativas consideradas** (mín. 2, cada uma com o trade-off do descarte): disparo síncrono no
  `changeStatus`, Redis Streams, trigger de banco. → usar 3, sobra margem.
- **Questões em aberto** (mín. 2): rate limiting de saída `[09:39]`; escalar para múltiplos workers e
  a perda de ordering `[09:13]`; endurecimento de roles do CRUD `[09:37]`.
- **Decisões relacionadas:** links markdown para ≥2 ADRs (linkar os 7).

---

## 6. Fase 3 — FDD (`docs/FDD.md`) — documento mais pesado

> **Prompt base:** "Prompt para geração de um FDD" do curso (ver 3.0.1), com as adaptações 1, 3, 4,
> 5, 6 e 7 da tabela 3.0.2. O esqueleto do curso dá as seções 1–10 **do FDD**; a seção 11 **do FDD**,
> "Integração com o sistema existente", é acréscimo obrigatório deste desafio.
>
> (Atenção: "seção N" dentro deste bloco refere-se à numeração interna do FDD, não às seções deste
> planejamento.)

**Contratos públicos** (mín. 4 endpoints com request/response de exemplo e status codes) — há 7:

| Endpoint | Origem |
| --- | --- |
| `POST /webhooks` (secret gerada e devolvida na criação) | `[09:31]` Marcos |
| `GET /webhooks` (lista por customer) | `[09:33]` Bruno |
| `PATCH /webhooks/:id` | `[09:33]` Bruno |
| `DELETE /webhooks/:id` | `[09:33]` Bruno |
| `POST /webhooks/:id/rotate-secret` (grace 24h) | `[09:21]` Sofia |
| `GET /webhooks/:id/deliveries` (últimas 100) | `[09:34]` Marcos |
| `POST /admin/webhooks/dead-letter/:id/replay` (role ADMIN) | `[09:35]`, `[09:36]` |

**Matriz de erros `WEBHOOK_*`** — derivar do padrão de `src/shared/errors/http-errors.ts`:
`WEBHOOK_NOT_FOUND` (404), `WEBHOOK_INVALID_URL` (422, https obrigatório `[09:23]`),
`WEBHOOK_SECRET_REQUIRED`, `WEBHOOK_PAYLOAD_TOO_LARGE` (64KB `[09:24]`),
`WEBHOOK_DELIVERY_TIMEOUT` (10s `[09:42]`), `WEBHOOK_MAX_RETRIES_EXCEEDED`,
`WEBHOOK_DEAD_LETTER_NOT_FOUND`, `WEBHOOK_ENDPOINT_INACTIVE`.

**Fluxos detalhados:** inserção na outbox dentro da transação → polling do worker (batch, 2s) →
assinatura HMAC + headers → sucesso/falha → agendamento do próximo retry → DLQ → replay.

**Observabilidade:** métricas (latência de entrega, taxa de sucesso, profundidade da outbox, tamanho da
DLQ), logs estruturados via Pino, tracing por `event_id` — o enunciado exige os três explicitamente.

**Seção obrigatória "Integração com o sistema existente":** usar o `mapa-codigo.md`, mínimo 4 caminhos,
descrevendo *como* cada um é estendido. Destaque para a assinatura proposta por Bruno em `[09:41]`:
`publishWebhookEvent(tx, order, fromStatus, toStatus)` recebendo o `tx` client.

**Bônus:** depois do FDD pronto, rodar `/diagrams-generator:mermaid-generate docs/FDD.md` — o plugin
consome exatamente um FDD e os diagramas de fluxo (outbox → worker → retry → DLQ) elevam bastante o
documento. Não é exigido, mas é barato e visível.

---

## 7. Fase 4 — PRD (`docs/PRD.md`)

> **Prompt base:** "Prompt de Entrevista para Gerar PRD" do curso (ver 3.0.1), com as adaptações 1,
> **2**, 5, 6 e 7 da tabela 3.0.2. A adaptação 2 (desativar os "Defaults Inteligentes") é a mais
> crítica: sem ela o PRD ganha RNFs de p95 e disponibilidade que ninguém disse na reunião.
> O esqueleto de saída do curso já cobre as 12 seções exigidas pelo requisito 1 do enunciado.

Consolidação. Pontos de atenção nos critérios de aceite:

- **≥8 requisitos funcionais.** Candidatos rastreáveis (há ~11): cadastro de webhook com secret
  gerada `[09:31]`; edição/remoção/listagem `[09:33]`; filtro por status de interesse `[09:33]`;
  rotação de secret com grace 24h `[09:21]`; histórico de entregas `[09:34]`; replay de DLQ por ADMIN
  `[09:35]`/`[09:36]`; entrega assinada com HMAC `[09:20]`; headers de identificação `[09:44]`;
  retry automático com backoff `[09:17]`; validação de URL https `[09:23]`.
- **≥1 objetivo com meta quantitativa:** latência de notificação < 10s `[09:02]` (polling de 2s
  garante folga); prazo de 3 sprints / fim de novembro `[09:45]`–`[09:46]`.
- **Fora de escopo, ≥2 itens:** e-mail de alerta `[09:37]` e dashboard visual `[09:40]` (usar também
  rate limiting de saída e arquivamento).
- **≥2 riscos com probabilidade, impacto e mitigação:** cliente indisponível por longo período;
  vazamento de secret `[09:22]`; perda de ordering com múltiplos workers `[09:13]`; risco comercial da
  Atlas migrar para o concorrente `[09:00]`.
- **Público-alvo:** clientes B2B — Atlas Comercial, MaxDistribuição, Nova Cargo `[09:00]`.

---

## 8. Fase 5 — Tracker (`docs/TRACKER.md`)

Colunas fixas: `ID | Documento | Tipo | Conteúdo (resumo) | Fonte | Localização`.

Metas quantitativas do critério de aceite:
- ≥80% dos itens dos documentos com linha correspondente;
- ≥70% das linhas com `Fonte = TRANSCRICAO` e timestamp válido `[hh:mm] Nome`;
- ≥5 linhas com `Fonte = CODIGO` e caminho **existente** (o `mapa-codigo.md` dá 10).

Padrão de IDs: `PRD-FR-01`, `PRD-RNF-01`, `PRD-RISCO-01`, `RFC-ALT-01`, `RFC-ABERTO-01`,
`FDD-CONTRATO-01`, `FDD-ERRO-01`, `FDD-INTEG-01`, `ADR-001`.

Volume estimado: 60–90 linhas.

---

## 9. Fase 6 — README do processo + QA final

O README precisa das 6 seções: Sobre o desafio / Ferramentas de IA / Workflow adotado / **≥2 prompts
customizados em bloco de código** / **≥2 iterações e ajustes concretos** / Como navegar a entrega.

> **Isto tem que ser registrado durante o trabalho, não reconstruído no fim.** Manter
> `docs/_processo/diario.md` anotando cada prompt relevante e cada correção feita na saída da IA.
> As armadilhas da seção 3.2 (`customer_id` do JWT, itens descartados virando requisito) são material
> pronto para a seção "Iterações e ajustes" — e são erros que a IA realmente comete.

### Checklist de verificação automatizável

Salvar como `docs/_processo/qa.sh` e rodar a partir da raiz do repositório antes do push.

> **Estado atual (Fase 4 concluída):** o script já existe em `docs/_processo/qa.sh` e divergiu do
> bloco abaixo em três pontos. **O arquivo é a versão corrente; o bloco abaixo é a versão original
> de referência.**
>
> 1. **Check 10 (Fase 1):** varredura de travessão `—` nos documentos entregues, já que a regra de
>    estilo do curso o proíbe e nenhum outro check cobria isso.
> 2. **Check 4 corrigido (Fase 3):** a regex casava `prisma/client` dentro do nome de pacote
>    `@prisma/client`, citado na seção de dependências do FDD, e reportava arquivo inexistente.
>    Trocado `grep -ohE` por `grep -ohP` com lookbehind `(?<![@\w-])`.
> 3. **Check 5b (Fase 4):** o check 5 prova que o minuto existe na transcrição, mas não que a fala é
>    daquele participante. Foi assim que `[09:33]` Larissa (correto: `[09:32]`) atravessou o catálogo
>    da Fase 0 e três documentos entregues. O 5b exige a linha `[hh:mm] Nome:` literal.

⚠️ **Cuidado com a checagem de caminhos:** o FDD legitimamente propõe arquivos que **ainda não
existem** (`src/worker.ts`, `src/modules/webhooks/*`). Uma verificação ingênua marcaria todos como
"inexistente". Por isso a allowlist de caminhos propostos abaixo — mantenha-a sincronizada com o que
o FDD propuser, e nos documentos marque esses caminhos como `(novo)`.

```bash
#!/usr/bin/env bash
# QA do pacote de documentação — rodar da raiz do repositório
cd "$(git rev-parse --show-toplevel)" || exit 1
falhas=0

# caminhos que o FDD PROPÕE criar (não existem hoje, e tudo bem)
PROPOSTOS='^src/worker\.ts$|^src/modules/webhooks|^prisma/migrations/[0-9]+_webhook'

echo "== 1. quantidade de ADRs (esperado: 5 a 8) =="
n=$(ls docs/adrs/ADR-*.md 2>/dev/null | wc -l)
echo "   $n ADRs"
[ "$n" -ge 5 ] && [ "$n" -le 8 ] || { echo "   ✗ fora da faixa"; falhas=$((falhas+1)); }

echo "== 2. nomenclatura ADR-NNN-kebab-case =="
ls docs/adrs/ | grep -v '^README.md$' | grep -vE '^ADR-[0-9]{3}-[a-z0-9-]+\.md$' \
  && { echo "   ✗ nomes fora do padrão acima"; falhas=$((falhas+1)); }

echo "== 3. seções obrigatórias em cada ADR =="
shopt -s nullglob
for f in docs/adrs/ADR-*.md; do
  for s in Status Contexto Decisão Alternativas Consequências; do
    grep -qi "$s" "$f" || { echo "   ✗ $f sem seção '$s'"; falhas=$((falhas+1)); }
  done
done

echo "== 4. caminhos de código citados que não existem (ignorando os propostos) =="
grep -ohE '(src|prisma|tests)/[A-Za-z0-9_./-]+' docs/*.md docs/adrs/*.md 2>/dev/null \
  | sed 's/[.,)]*$//' | sort -u | grep -vE "$PROPOSTOS" \
  | while read -r p; do [ -e "$p" ] || echo "   ✗ INEXISTENTE: $p"; done

echo "== 5. timestamps citados que não existem na transcrição =="
grep -ohE '\[[0-9]{2}:[0-9]{2}\]' docs/*.md docs/adrs/*.md 2>/dev/null | sort -u \
  | while read -r t; do grep -qF "$t" TRANSCRICAO.md || echo "   ✗ INVENTADO: $t"; done

echo "== 6. tracker: proporção de linhas com fonte TRANSCRICAO (meta ≥70%) =="
linhas=$(grep -cE '^\|' docs/TRACKER.md)
tr_ok=$(grep -cE '\[[0-9]{2}:[0-9]{2}\] (Larissa|Marcos|Bruno|Diego|Sofia)' docs/TRACKER.md)
cod=$(grep -c 'CODIGO' docs/TRACKER.md)
echo "   $linhas linhas de tabela | $tr_ok com timestamp válido | $cod com fonte CODIGO (meta ≥5)"

echo "== 7. matriz de erros usa prefixo WEBHOOK_ =="
grep -c 'WEBHOOK_' docs/FDD.md

echo "== 8. RFC referencia ≥2 ADRs por link =="
grep -oE '\(\.?/?(docs/)?adrs/ADR-[0-9]{3}[^)]*\)' docs/RFC.md | sort -u | wc -l

echo "== 9. nenhum arquivo de código foi tocado =="
git status --porcelain src/ prisma/ tests/ | grep . \
  && { echo "   ✗ CÓDIGO ALTERADO — reverter"; falhas=$((falhas+1))
     } || echo "   ✓ intacto"

echo; echo "falhas estruturais: $falhas"
```

Depois do script, passar manualmente pelos ~25 checkboxes de critérios de aceite em
`docs/enunciado-original.md` — o script cobre o que é contável, não o que é qualitativo
(fronteira entre RFC e FDD, profundidade dos trade-offs, ausência de conteúdo genérico).

---

## 10. Ferramentas e onde cada uma entra

| Ferramenta | Fase | Papel |
| --- | --- | --- |
| Claude Code (Opus) | todas | leitura do código e da transcrição, geração e revisão dos documentos |
| `/project-analizer:generate-architectural-report` | 0 | mapear padrões do OMS → alimenta ADR-006 e a seção de integração |
| `adrs-management` (template + `/adr-link`) | 1 | formato MADR e relações cruzadas entre ADRs |
| `/diagrams-generator:mermaid-generate` | 3 | diagramas de fluxo a partir do FDD pronto |
| **Prompt de Entrevista para PRD** (curso) | 4 | esqueleto de saída do PRD; **desativar "Defaults Inteligentes"** (adaptação 2) |
| **Prompt para geração de FDD** (curso) | 3 | esqueleto de saída do FDD; **acrescentar a seção 11 do FDD, "Integração com o sistema existente"** (adaptação 3) |
| Prompts de diagramas Mermaid/C4 (curso) | 3 | alternativa manual ao plugin `diagrams-generator` |
| Exemplos do curso (Rate Limiter, Catálogo eCommerce) | 3–4 | calibragem de profundidade esperada |

Detalhamento dos caminhos e das adaptações necessárias: seção 3.0.

---

## 11. Sequenciamento e esforço estimado

| Fase | Entregável | Esforço |
| --- | --- | --- |
| 0 | 3 catálogos de trabalho | 1 sessão |
| 1 | 7 ADRs | 1–2 sessões (paralelizável: 1 agente por ADR) |
| 2 | RFC | 0,5 sessão |
| 3 | FDD (+ diagramas) | 1,5–2 sessões |
| 4 | PRD | 0,5 sessão |
| 5 | Tracker | 1 sessão |
| 6 | README + QA + push | 1 sessão |

O enunciado espera 3 a 5 ciclos de geração → revisão crítica → ajuste de prompt → nova geração. As
fases 1, 3 e 5 são as que mais devem consumir iteração — o FDD por profundidade, o Tracker por
cobertura, os ADRs por tendência da IA a produzir "Consequências" genéricas sem trade-off real.

---

## 12. Riscos do próprio processo

| Risco | Mitigação |
| --- | --- |
| IA inclui item descartado como requisito | `catalogo-nao-escopo.md` colado no prompt de cada documento |
| "Defaults Inteligentes" do prompt de PRD injetam RNF sem origem | adaptação 2 da seção 3.0.2; conferir cada RNF contra o tracker |
| Prompt do curso rodar em modo entrevista e travar esperando resposta | adaptação 1 da seção 3.0.2: entrevistado = transcrição |
| Seção "Integração com o sistema existente" esquecida (não está no esqueleto do curso) | adaptação 3 da seção 3.0.2; check manual na Fase 6 |
| IA cita arquivo inexistente | script de verificação da seção 9 antes do push |
| IA inventa timestamp | script de verificação cruzada com `TRANSCRICAO.md` |
| RFC e FDD duplicarem conteúdo | RFC escrito antes e mantido curto; revisão de fronteira ao fim da fase 3 |
| README de processo genérico | `diario.md` alimentado durante a execução, não no fim |
| Alteração acidental em `src/` | `git status --porcelain src/ prisma/ tests/` no QA final |
| Contexto perdido entre sessões | seção 13 atualizada ao fim de cada fase |

---

## 13. Registro de progresso

**Atualize esta seção ao concluir cada fase.** É o primeiro lugar a olhar ao retomar o trabalho.

| Fase | Entregável | Definition of done | Status |
| --- | --- | --- | --- |
| — | Setup | Enunciado em `docs/enunciado-original.md`, README stub criado | ✅ concluída |
| 0 | `catalogo-decisoes.md`, `catalogo-nao-escopo.md`, `mapa-codigo.md`, `diario.md` | Todo item com timestamp ou caminho; nenhum item sem âncora | ✅ concluída |
| 1 | 7 ADRs em `docs/adrs/` | `qa.sh` passa nos checks 1–3; cada ADR com ≥1 alternativa real e trade-off explícito; ADR-006 cita ≥4 arquivos reais | ✅ concluída |
| 2 | `docs/RFC.md` | 2–4 páginas; ≥2 alternativas com trade-off; ≥2 questões em aberto; ≥2 links de ADR (check 8) | ✅ concluída |
| 3 | `docs/FDD.md` | ≥4 endpoints com request/response; erros `WEBHOOK_*`; ≥4 caminhos reais em "Integração"; métricas+logs+tracing | ✅ concluída |
| 4 | `docs/PRD.md` | ≥8 RFs; ≥1 meta quantitativa; ≥2 itens fora de escopo; ≥2 riscos com prob./impacto/mitigação | ✅ concluída |
| 5 | `docs/TRACKER.md` | Checks 4–6 do `qa.sh` limpos; ≥70% TRANSCRICAO, ≥5 CODIGO | ✅ concluída |
| 6 | `README.md` + QA | 6 seções; ≥2 prompts em bloco de código; ≥2 iterações concretas do `diario.md`; `qa.sh` com 0 falhas | ✅ concluída |

### Log de sessões

| Data | Fase | O que foi feito | Pendência deixada |
| --- | --- | --- | --- |
| 2026-08-07 | setup | Planejamento escrito; enunciado movido; README stub; datas fixadas (0.4) | nenhuma |
| 2026-08-07 | 0 | 87 itens catalogados com âncora, 49 timestamps distintos, mapa de código conferido linha a linha; allowlist do `qa.sh` corrigida | nenhuma, pronto para a Fase 1 (ADRs) |
| 2026-08-07 | 1 | 7 ADRs escritos + `docs/adrs/README.md` virou índice com grafo de relações; `qa.sh` salvo em `docs/_processo/qa.sh` e ganhou o check 10 (travessão); ADR-006 cita 15 caminhos reais | nenhuma, pronto para a Fase 2 (RFC) |
| 2026-08-07 | 2 | `docs/RFC.md` com as 8 seções do requisito 2, 3 alternativas com trade-off, 3 questões em aberto, 7 links de ADR (check 8 = 7); enxugado de 2.727 para 2.630 palavras cortando duplicação com os ADRs | nenhuma, pronto para a Fase 3 (FDD) |
| 2026-08-07 | 3 | `docs/FDD.md` com as 11 seções (10 do curso + "Integração com o sistema existente"), 7 endpoints com exemplo, 8 códigos `WEBHOOK_*`, 5 invariantes, 18 critérios de aceite, 12 subseções de integração; 3 diagramas Mermaid; `qa.sh` com 0 falhas e check 4 corrigido (falso positivo em `@prisma/client`) | nenhuma, pronto para a Fase 4 (PRD) |
| 2026-08-07 | 4 | `docs/PRD.md` com as 12 seções do requisito 1, 12 RFs, 6 objetivos com meta, 7 itens fora de escopo, 6 riscos com contingência; "Defaults Inteligentes" desativados e lacunas de disponibilidade/compliance registradas como ausência em vez de número inventado; **check 5b acrescentado ao `qa.sh`** (par timestamp+falante), que expôs `[09:33]` Larissa errado propagado do catálogo da Fase 0 para RFC, FDD e PRD, corrigido para `[09:32]` nos quatro arquivos | nenhuma, pronto para a Fase 5 (TRACKER) |
| 2026-08-07 | 5 | `docs/TRACKER.md` com 232 itens: 186 `TRANSCRICAO` (80%, meta 70), 38 `CODIGO` (meta 5) e 8 `AUTOR`, fonte nova criada para isolar convenções e derivações do que a reunião fechou; seção extra com 5 itens ditos na reunião que deliberadamente não viraram documento; montado a partir do índice de 128 pares válidos da transcrição, não da varredura dos documentos | nenhuma, pronto para a Fase 6 (README + QA final) |
| 2026-08-07 | 6 | `README.md` do processo com as 6 seções, 4 prompts em bloco de código e 9 iterações concretas; `docs/_processo/checklist-aceite.md` com a passagem pelos 34 critérios; checks 4, 5 e 5b ampliados para incluir o README, o que revelou 2 falhas reais; check 10 passou a ignorar blocos de código; 5 endpoints do FDD ganharam a linha de requisição HTTP. **`qa.sh` com 0 falhas. Entrega completa.** | nenhuma. Falta apenas o commit e o push |
