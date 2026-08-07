# Checklist de critérios de aceite

> Artefato da Fase 6. Passagem item a item pelos critérios de `docs/enunciado-original.md`.
> O `qa.sh` cobre o que é contável; esta tabela cobre também o que é qualitativo.
>
> Data da verificação: 07/08/2026. Reexecutar antes de qualquer push.

## PRD (`docs/PRD.md`)

| # | Critério | Status | Evidência |
| --- | --- | --- | --- |
| 1 | Arquivo existe e está em Markdown | ✅ | `docs/PRD.md`, 865 linhas |
| 2 | Contém todas as seções obrigatórias do requisito 1 | ✅ | as 12 exigidas presentes: Resumo, Contexto e problema (com público-alvo, cenários e problemas priorizados), Objetivos e métricas, Escopo, Requisitos funcionais, Requisitos não funcionais, Arquitetura e abordagem, Decisões e trade-offs, Dependências, Riscos e mitigação, Critérios de aceitação, Testes e validação |
| 3 | Mínimo 8 requisitos funcionais | ✅ | 12 (`PRD-FR-01` a `PRD-FR-12`), cobrindo os 13 RFs do catálogo |
| 4 | Pelo menos 1 objetivo com métrica e meta quantitativa | ✅ | 6 objetivos, entre eles latência abaixo de 10 s, 5 tentativas cobrindo cerca de 15 h e 3 sprints |
| 5 | "Fora de escopo" com pelo menos 2 itens descartados ou adiados | ✅ | 7 itens, cada um com situação, citação literal e timestamp |
| 6 | "Riscos" com pelo menos 2 riscos com probabilidade, impacto e mitigação | ✅ | 6 riscos, todos com probabilidade, impacto, mitigação em subitens e plano de contingência |

## RFC (`docs/RFC.md`)

| # | Critério | Status | Evidência |
| --- | --- | --- | --- |
| 7 | Arquivo existe e está em Markdown | ✅ | `docs/RFC.md`, 308 linhas, cerca de 2.630 palavras (faixa de 2 a 4 páginas) |
| 8 | Contém todas as seções obrigatórias do requisito 2 | ✅ | Metadados, Resumo executivo, Contexto e problema, Proposta técnica, Alternativas consideradas, Questões em aberto, Impacto e riscos, Decisões relacionadas |
| 9 | "Alternativas consideradas" com pelo menos 2 alternativas descartadas, cada uma com trade-off | ✅ | 3 desenvolvidas (síncrono, Redis Streams, trigger de banco) mais 4 de parâmetro em tabela, todas com o trade-off do descarte |
| 10 | "Questões em aberto" com pelo menos 2 pontos adiados ou não decididos | ✅ | 3: rate limiting de saída, escala do worker e ordering, permissões do CRUD |
| 11 | Referencia com link pelo menos 2 ADRs | ✅ | 7 links distintos, conferidos pelo check 8 do `qa.sh` |

## FDD (`docs/FDD.md`)

| # | Critério | Status | Evidência |
| --- | --- | --- | --- |
| 12 | Arquivo existe e está em Markdown | ✅ | `docs/FDD.md`, cerca de 9.300 palavras |
| 13 | Contém todas as seções obrigatórias do requisito 3 | ✅ | as 11 exigidas mais a seção 11 obrigatória deste desafio |
| 14 | "Contratos públicos" com pelo menos 4 endpoints com payload de exemplo e status codes | ✅ | 7 endpoints. Seis mostram requisição e resposta; o `DELETE` mostra a requisição e responde `204` sem corpo. Tabela de status codes em todos |
| 15 | Matriz de erros usa prefixo `WEBHOOK_` | ✅ | 8 códigos, 38 ocorrências contadas pelo check 7 |
| 16 | "Integração com o sistema existente" com pelo menos 4 caminhos reais | ✅ | 12 subseções, 14 pontos de integração rastreados, todos conferidos pelo check 4 |
| 17 | "Observabilidade" cita métricas, logs e tracing | ✅ | 7.1 com 8 métricas, 7.2 logs estruturados via Pino, 7.3 tracing e correlação por `event_id`, 7.4 painéis internos |

## ADRs (`docs/adrs/`)

| # | Critério | Status | Evidência |
| --- | --- | --- | --- |
| 18 | Entre 5 e 8 arquivos no formato `ADR-NNN-titulo-em-kebab-case.md` | ✅ | 7 arquivos, checks 1 e 2 do `qa.sh` |
| 19 | Cada ADR com Status, Contexto, Decisão, Alternativas Consideradas, Consequências | ✅ | check 3 do `qa.sh`. O Status fica no bloco de metadados do topo, que é a convenção MADR; as demais são seções `##` |
| 20 | Cobre pelo menos 5 das 6 decisões principais do requisito 4 | ✅ | cobre as 6: outbox (ADR-001), worker em polling (ADR-002), retry e DLQ (ADR-003), HMAC (ADR-004), at-least-once (ADR-005), reuso de padrões (ADR-006). O ADR-007 é a decisão secundária do snapshot |
| 21 | Pelo menos 1 ADR referencia arquivos, módulos ou classes do código | ✅ | ADR-006 cita 15 caminhos reais do repositório |

## Tracker (`docs/TRACKER.md`)

| # | Critério | Status | Evidência |
| --- | --- | --- | --- |
| 22 | Existe e segue o formato de tabela do requisito 5 | ✅ com 1 desvio declarado | as 5 tabelas de itens usam exatamente as colunas `ID / Documento / Tipo / Conteúdo (resumo) / Fonte / Localização`. **Desvio:** a coluna `Fonte` admite um terceiro valor, `AUTOR`, para os 8 itens que são convenção ou derivação editorial. Declarado em bloco de citação no topo do tracker, com o motivo. As demais tabelas do arquivo são auxiliares (metadados, legenda, cobertura) e não carregam itens rastreados |
| 23 | Pelo menos 80% dos itens identificáveis com linha correspondente | ✅ | 232 itens, cobrindo todos os requisitos funcionais e não funcionais, decisões, alternativas, questões em aberto, contratos, códigos de erro, invariantes, parâmetros, dependências, riscos e pontos de integração dos quatro documentos |
| 24 | Pelo menos 70% das linhas com Fonte `TRANSCRICAO` e timestamp válido | ✅ | 80 por cento (186 de 232), check 6 |
| 25 | Pelo menos 5 linhas com Fonte `CODIGO` e caminho real | ✅ | 38 linhas, caminhos conferidos pelo check 4 |

## README (`README.md`)

| # | Critério | Status | Evidência |
| --- | --- | --- | --- |
| 26 | Contém todas as seções obrigatórias do requisito 6 | ✅ | Sobre o desafio, Ferramentas de IA utilizadas, Workflow adotado, Prompts customizados, Iterações e ajustes, Como navegar a entrega |
| 27 | Lista pelo menos 1 ferramenta de IA | ✅ | 5 itens, com o papel de cada um e o motivo de dois plugins terem sido preteridos |
| 28 | Pelo menos 2 prompts customizados em blocos de código | ✅ | 4 prompts: extração com âncora, guard-rail de geração, adaptação do prompt de PRD do curso e montagem do tracker pelo índice |
| 29 | Pelo menos 2 iterações ou ajustes concretos | ✅ | 5 casos desenvolvidos mais 4 correções resumidas, todos com origem no `diario.md` escrito durante a execução |

## Consistência geral

| # | Critério | Status | Evidência |
| --- | --- | --- | --- |
| 30 | Nenhum item registrado contradiz a transcrição ou o código | ✅ | checks 5 e 5b limpos (timestamps e pares falante). As três contradições encontradas durante a produção foram corrigidas e estão registradas no `diario.md`: `customer_id` do JWT, "tudo é uuid" contra `OrderNumberSequence`, e o par `[09:33]` atribuído a quem não falou naquele minuto |
| 31 | Nenhum arquivo de código mencionado é inexistente | ✅ | check 4 limpo. Os caminhos propostos pela feature vêm marcados `(novo)` e constam da allowlist |
| 32 | Código não alterado (`src/`, `prisma/`, `tests/`) | ✅ | check 9, `git status --porcelain` vazio nos três diretórios |
| 33 | Estrutura de arquivos conforme o enunciado | ✅ | `README.md`, `TRANSCRICAO.md` intacto, `docs/{PRD,RFC,FDD,TRACKER}.md` e `docs/adrs/ADR-001` a `ADR-007` |
| 34 | Documentos em português do Brasil, sem travessão | ✅ | check 10, que ignora blocos de código para não penalizar a reprodução literal dos prompts |

## Itens fora da checklist, verificados por decisão própria

| Verificação | Resultado |
| --- | --- |
| Nenhum item do `catalogo-nao-escopo.md` aparece como capacidade da feature | varredura por `e-mail`, `dashboard`, `painel`, `rate limit`, `redis`, `circuit breaker` e `exactly-once` nos quatro documentos. Todas as ocorrências em contexto de exclusão, ausência ou alternativa descartada |
| Fronteira entre documentos | RFC sem payload, schema ou matriz de erros; FDD sem repetir a argumentação das alternativas; PRD sem diagrama, tabela ou status HTTP. Critérios de aceite do PRD são de produto, os do FDD são técnicos |
| Links internos entre documentos | todos os `.md` referenciados resolvem |
| IDs duplicados no tracker | nenhum |
| Soma das fontes do tracker igual ao total de itens | 186 + 38 + 8 = 232, nenhuma linha sem classificação |

---

## Correções feitas durante esta auditoria

Três achados da passagem final, todos corrigidos:

| Achado | Correção |
| --- | --- |
| A tabela "Itens deliberadamente ausentes" do tracker usava colunas próprias (`ID / Item / Tratamento / Fonte / Localização`), fora do formato obrigatório do requisito 5, apesar de carregar IDs de item | normalizada para as 6 colunas exigidas, com `Documento` indicando onde cada item foi parar |
| O README citava o enunciado só como texto na árvore de arquivos, sem link navegável, embora o enunciado permita explicitamente manter a referência | acrescentado link para `docs/enunciado-original.md` e para `TRANSCRICAO.md` na seção "Como navegar a entrega" |
| A terceira fonte `AUTOR` estava explicada, mas não declarada como desvio consciente do formato de duas fontes do requisito 5 | acrescentado bloco de citação no topo do tracker, dizendo qual é o formato do enunciado, por que o pacote se afasta dele e como isso afeta o cálculo da proporção |

Verificações adicionais feitas nesta passagem, todas limpas:

| Verificação | Resultado |
| --- | --- |
| Todo valor numérico dos documentos conferido contra a fala de origem | 11 números (10 s de latência, 2 s de polling, 10 s de timeout, 64 KB, 5 tentativas, backoff de 1m a 12h, cerca de 15 h, 24 h de grace, 100 entregas, 3 sprints, 2 dias úteis de revisão) batem literalmente com a transcrição |
| Fronteira de altitude entre documentos | PRD tem 0 nomes de tabela, 0 status HTTP e 0 blocos de código; RFC tem 0 payloads, 0 schemas e 0 códigos `WEBHOOK_*`. O detalhe está só no FDD |
| Alternativas por ADR | todos com 2 ou mais, contra o mínimo de 1 |
| Consequências por ADR | todos com positivas, negativas e trade-off explícito |
| Caminhos reais no ADR-006 | 15 existentes mais 2 propostos marcados `(novo)` |
| Estrutura de arquivos contra a árvore obrigatória do enunciado | idêntica |
