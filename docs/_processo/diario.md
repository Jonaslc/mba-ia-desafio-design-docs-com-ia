# Diário de Produção

> Registro contínuo do processo. Alimenta as seções "Workflow adotado", "Prompts customizados" e
> "Iterações e ajustes" do `README.md` (requisito 6).
>
> **Regra:** anotar no momento em que acontece. Reconstruir no fim produz README genérico, que é
> exatamente o que o enunciado penaliza.

Formato de cada entrada: o que foi pedido, o que a IA entregou, o que estava errado, o que foi
corrigido e como.

---

## 2026-08-07 — Setup

**Ação:** leitura do enunciado, da transcrição completa (155 falas) e do código do OMS antes de
qualquer geração.

**Achado 1: o README do repositório base era o próprio enunciado.** Movido para
`docs/enunciado-original.md` com `git mv`, preservando o histórico, e `README.md` recriado como stub
com as seções obrigatórias sinalizadas.

**Achado 2: o enunciado estava duplicado em outro projeto** (`mba-ia-desafio-ingestao-busca/`).
Comparação de conteúdo normalizado confirmou que o README era superconjunto estrito (tinha um
parágrafo a mais, sobre referenciar componentes do código). Duplicata removida.

---

## 2026-08-07 — Planejamento

Escrito `PLANEJAMENTO.md` com o roteiro de 7 fases. Depois submetido a uma auditoria de "retomada a
frio": o documento seria executável por um agente sem contexto nenhum?

**Não era.** Sete lacunas encontradas e corrigidas:

1. Nenhum caminho absoluto registrado.
2. Idioma dos documentos não especificado (os plugins de ADR geram em inglês por padrão).
3. Papéis dos participantes ausentes, necessários para os revisores do RFC.
4. `diario.md` era referenciado na Fase 6 mas nunca criado em fase alguma.
5. Faltavam os prompts concretos.
6. Não havia registro de progresso, impossível saber onde parou.
7. Ambiguidade em "seção 11", que significava seção do FDD mas colidia com a seção 11 do próprio
   planejamento.

**Iteração relevante: um defeito no meu próprio script de QA.** A verificação "todo caminho de
código citado existe" marcaria como alucinação os arquivos que o FDD legitimamente **propõe criar**
(`src/worker.ts`, `src/modules/webhooks/*`). Corrigido com uma allowlist de caminhos propostos e a
convenção de marcá-los `(novo)` nos documentos.

---

## 2026-08-07 — Leitura dos prompts do curso

Os prompts do professor para PRD e FDD foram lidos na íntegra antes de serem adotados. **Eles não
servem como estão**, e três conflitos apareceram:

1. **São prompts de entrevista**, com "uma pergunta por vez" e espera pela resposta do usuário.
   Aqui o entrevistado não é uma pessoa, é a transcrição. Rodados sem adaptação, abrem um
   interrogatório de 12 etapas perguntando o que já está em `TRANSCRICAO.md`.

2. **A seção "Defaults Inteligentes" do prompt de PRD é ativamente perigosa neste desafio.** Ela
   manda assumir p95 abaixo de 150 ms, disponibilidade de 99,9%, tracing distribuído e outros
   valores quando o usuário não sabe responder. Nenhum desses números foi dito na reunião. Entrariam
   no PRD como requisitos não funcionais sem origem, e o Tracker não teria como preencher a coluna
   "Localização". Desativada.

3. **O esqueleto de FDD do curso tem 10 seções e nenhuma é "Integração com o sistema existente"**,
   que é justamente a seção obrigatória específica deste desafio. Precisa entrar como seção 11.

Registrado como tabela de 7 adaptações na seção 3.0.2 do planejamento.

---

## 2026-08-07 — Fase 0: extração e catalogação

Produzidos `catalogo-decisoes.md`, `catalogo-nao-escopo.md` e `mapa-codigo.md`.

**Decisão de método:** extrair e catalogar antes de escrever qualquer documento, e depois gerar os
documentos a partir do catálogo, nunca direto da transcrição. O catálogo é o que torna o Tracker
mecânico na Fase 5 e o que impede requisito sem origem.

**Duas armadilhas da transcrição identificadas e documentadas:**

- **`customer_id` no JWT.** Em `[09:31]` Marcos afirma que o `customer_id` vem implícito do JWT.
  Bruno contesta em `[09:32]` e Larissa fecha a versão correta no mesmo minuto: vem no body ou no path.
  Uma leitura ingênua da transcrição registra a versão errada. **O código confirma a versão final:**
  o `JwtPayload` em `src/middlewares/auth.middleware.ts` linha 19 tem apenas `sub`, `email` e `role`.

- **Headers de entrega.** Em `[09:20]` Sofia menciona só `X-Signature`. O conjunto completo de 5
  headers só fecha em `[09:44]` e `[09:45]`, com `X-Webhook-Id` sugerido por Sofia no fim.

**Nuance de código que contradiz uma simplificação da transcrição:** Bruno diz em `[09:04]` que a
transação de `changeStatus` "decrementa stock_quantity". O código mostra que o débito é
**condicional**, só na transição `PENDING → PAID` (`order.status.ts`, linha 29). Descrever como
incondicional nos documentos contradiria o código.

---

## 2026-08-07 — Fase 1: os 7 ADRs

Sete ADRs escritos em `docs/adrs/`, cobrindo as 6 decisões obrigatórias do enunciado mais o snapshot
do payload (ADR-007).

**Decisão de método: não rodar o fluxo completo do plugin `adrs-management`.** O plugin faz
engenharia reversa de ADRs a partir de código já escrito (`/adr-map` → `/adr-identify` →
`/adr-generate`). Aqui a feature ainda não existe no código, então o fluxo produziria ADRs do OMS
atual, não dos webhooks. Aproveitado apenas o formato MADR e a ideia de relações cruzadas do
`/adr-link`, alimentados pelo `catalogo-decisoes.md`.

**Iteração 1: o ADR-007 quase não existiu.** A decisão do snapshot foi tomada em `[09:51]`–`[09:52]`,
depois de Marcos e Sofia saírem da call, num trecho que parece despedida. Uma leitura que trata o
fim da transcrição como ruído perde duas decisões reais (snapshot e PK UUID). Foi o `catalogo-nao-escopo.md`,
seção 5, que forçou a distinção entre ruído de fato (`[09:49]`, `[09:50]`, `[09:53]`) e decisão
tardia.

**Iteração 2: uma afirmação de código que o código desmente.** Escrevi no ADR-005 e no ADR-006 que
"todas as PKs em `prisma/schema.prisma` são `String @id @default(uuid())`", apoiado na frase de
Larissa em `[09:51]`: "UUID, segue o padrão do resto do projeto. Tudo é uuid". A conferência linha a
linha do schema mostrou que **`OrderNumberSequence` usa `Int @id @default(1)`** (linha 134), por ser
tabela singleton de contador.

O erro é sutil e passaria em qualquer revisão superficial, porque a frase citada é literal da
transcrição. Mas o critério do desafio é que o documento não contradiga o código, e "tudo é uuid" é
uma generalização do falante, não um fato verificado. Corrigido nos dois ADRs para "os seis modelos
de domínio usam UUID, com a exceção do contador singleton", e o `mapa-codigo.md` recebeu um alerta
para não repetir a generalização nos documentos seguintes.

**Iteração 3: ganho de precisão sobre `src/config/database.ts`.** O ADR-006 dizia apenas que a
instanciação do Prisma "está lá". A leitura do arquivo mostrou que ele já exporta uma função
`createPrismaClient()` além da instância compartilhada, ou seja, a decisão de `[09:30]` (instância
própria por processo) é atendida **sem alteração nenhuma no arquivo**. Isso é um argumento concreto a
favor do ADR-006, e não uma observação incidental. Reescrito.

**Ajuste no `qa.sh`: check 10, travessão.** A regra de estilo dos prompts do curso proíbe o
travessão `—`, e nada no script verificava isso. Acrescentado um check que varre os documentos
entregues. Ele pegou de imediato quatro ocorrências, todas nos títulos dos stubs (`# PRD — Product
Requirements Document`) e nas legendas do README. Corrigidas.

**Resultado do `qa.sh`:** checks 1 a 5, 9 e 10 limpos. Checks 6, 7 e 8 retornam zero porque dependem
de TRACKER, FDD e RFC, que são das fases 2, 3 e 5. O ADR-006 cita 15 caminhos reais do repositório,
contra o mínimo de 1 ADR com referência ao código exigido pelo enunciado.

---

## 2026-08-07 — Fase 2: o RFC

`docs/RFC.md` escrito com as 8 seções obrigatórias do requisito 2, 3 alternativas desenvolvidas com
trade-off, 3 questões em aberto e links para os 7 ADRs.

**Nota sobre o prompt:** não existe template de RFC no material do curso, só uma linha na
"Classificação geral de documentos". O esqueleto veio da lista de seções obrigatórias do requisito 2
do enunciado, e o conteúdo dos catálogos da Fase 0. O guard-rail de rastreabilidade (Prompt B) foi
aplicado igual às demais fases.

**Iteração 1: o documento nasceu grande demais.** A primeira versão saiu com 2.727 palavras, o que
renderiza acima da faixa de "2 a 4 páginas, conciso" que o enunciado pede. O corte não foi
cosmético, foi de escopo: a seção "Alternativas menores" tinha uma tabela de **7 linhas repetindo as
alternativas já discutidas em profundidade dentro dos ADRs**. Isso é exatamente a duplicação que o
enunciado penaliza ("conteúdo duplicado entre documentos é sinal de que algo está no lugar errado").
Reduzida para 4 linhas de uma frase cada, com link para o ADR correspondente em vez de repetir o
argumento.

**Iteração 2: uma afirmação que prometia mais do que o sistema entrega.** O resumo executivo dizia
que "a latência é de 2 segundos no piso e 10 segundos no teto". Está errado em dois níveis:

- os 10 segundos não são um teto do sistema, são o **limite que o cliente declarou aceitável**
  (`[09:02]` Marcos), e também, por coincidência, o timeout de uma tentativa (`[09:42]` Diego). São
  três coisas diferentes com o mesmo número;
- pior, a frase omite que **em caso de falha o prazo vai a aproximadamente 15 horas** por causa do
  backoff. Um leitor do RFC sairia com a impressão de que a entrega é garantida em 10 segundos.

Reescrito separando caminho feliz de caminho de falha. É o tipo de frase que soa bem e passa em
revisão superficial, mas vira promessa quebrada em produção.

**Fronteira com o FDD, verificada de propósito.** O RFC não contém payload de endpoint, matriz de
erros, schema de tabela nem assinatura de função. Onde a tentação apareceu, o texto remete
explicitamente ao FDD (seção "Aderência ao que já existe") ou ao ADR. O diagrama Mermaid do fluxo
ficou no RFC porque opera em nível de arquitetura, com 8 nós; os diagramas detalhados de sequência
ficam para a Fase 3.

**Checagem de não-escopo:** varredura por `e-mail`, `dashboard`, `painel` e `rate limit` no RFC. As
quatro ocorrências estão em contexto correto (tabela "Limites desta proposta", questão em aberto nº 1
e a mitigação de risco que registra a ausência de alerta automático). Nenhuma aparece como
capacidade da feature.

---

## 2026-08-07 — Fase 3: o FDD

`docs/FDD.md` escrito com as 11 seções: as 10 do esqueleto do prompt do curso mais a seção 11
obrigatória deste desafio, "Integração com o sistema existente". Cerca de 9.300 palavras, 7
endpoints com exemplo de payload, 8 códigos `WEBHOOK_*`, 5 invariantes, 18 critérios de aceite e 12
subseções de integração com caminhos reais.

**Adaptações do prompt do curso efetivamente aplicadas** (tabela 3.0.2 do planejamento): entrevistado
substituído pela transcrição (1), seção 11 acrescentada (3), matriz de erros renderizada como tabela
e não como bullet (4), exportação em JSON ignorada (5), travessão proibido (6), guard-rail de
rastreabilidade encadeado (7). Uma adaptação a mais, não prevista: **o esqueleto do curso usa `###`
para todos os títulos**, o que produz hierarquia inválida em Markdown. Trocado por `#` no título e
`##` nas seções, para casar com o RFC e os ADRs já entregues.

**Iteração 1: o prompt do curso sugere circuit breaker, e a reunião nunca falou nisso.** A seção 6 do
prompt lista "timeouts, retries, backoff, circuit breaker" como estratégias de resiliência a
capturar. Circuit breaker não aparece em nenhum minuto da transcrição. É exatamente o mesmo tipo de
armadilha dos "Defaults Inteligentes" do prompt de PRD: o template injeta um requisito plausível sem
origem. Registrado como **exclusão explícita** na seção 3 e como parágrafo na 6.3, dizendo que o
prompt o sugere, que a reunião não o discutiu e que o comportamento equivalente vem do backoff
crescente somado à DLQ.

**Iteração 2: duas falas da reunião produzem códigos de erro diferentes para a mesma condição.** Sofia
classificou a exigência de `https` como "nem decisão arquitetural, é só uma validação no schema Zod"
(`[09:23]`), enquanto Bruno listou `WEBHOOK_INVALID_URL` entre os códigos do módulo (`[09:28]`). São
incompatíveis: uma reprovação no Zod atravessa `src/middlewares/validate.middleware.ts` e vira `400
VALIDATION_ERROR`, nunca `WEBHOOK_INVALID_URL`. A primeira versão do documento simplesmente listava
o código na matriz sem perceber o conflito. Resolvido dividindo a validação em duas camadas, com o
Zod checando a forma da URL e o service checando o protocolo, e registrando a tensão em bloco de
citação na seção 6.1.

**Iteração 3: um invariante que ninguém tinha ligado ao outro.** INV-01 diz que não existe status
alterado sem evento (`[09:40]` Bruno). O limite de 64 KB (`[09:24]`) foi tratado na reunião como
"só requisito não funcional". Combinados, os dois significam que **um payload acima de 64 KB derruba a
transição de mudança de status do pedido**, com 422 para o operador. Nenhum participante disse isso
em voz alta, mas é consequência mecânica das duas decisões. Documentado na seção 6.2 em vez de
deixado para o time descobrir em produção.

**Três derivações sinalizadas como tais**, por serem escolhas deste FDD e não da reunião: o formato de
transporte das duas assinaturas durante o grace period de rotação, o `WEBHOOK_BATCH_SIZE` (a reunião
disse apenas "batch pequeno") e o efeito do `DELETE` sobre eventos ainda pendentes. Cada uma leva um
bloco de citação explicando o que a reunião fechou e o que o documento está decidindo por conta
própria.

**Ajuste no `qa.sh`: falso positivo no check 4.** A seção de dependências cita `@prisma/client`, e a
regex de caminhos casava o trecho `prisma/client` dentro do nome do pacote, reportando um arquivo
inexistente. Trocado `grep -ohE` por `grep -ohP` com lookbehind `(?<![@\w-])`. O falso positivo é
pior que o falso negativo aqui: se o script cria ruído, a tentação é ignorar a saída dele.

**Fronteira com o RFC, verificada.** O RFC não ganhou payload, schema nem matriz de erros, e o FDD não
repete a argumentação das alternativas descartadas: onde precisa, aponta para o ADR. O diagrama do
FDD é sequência e máquina de estados; o do RFC é o fluxo de arquitetura com 8 nós.

**Checagem de não-escopo:** varredura por `e-mail`, `dashboard`, `painel`, `rate limit` e `redis`. A
única ocorrência ambígua era a seção 7.4, "Painéis e alertas mínimos", que podia ser lida como o
painel de cliente descartado em `[09:40]`. Acrescentada frase deixando claro que são painéis internos
do time de plataforma e que o cliente enxerga o próprio histórico só por
`GET /webhooks/:id/deliveries`.

**Resultado do `qa.sh`:** 0 falhas estruturais. Checks 4, 5, 9 e 10 limpos com o FDD dentro do
escopo de varredura. Check 7 conta 38 ocorrências de `WEBHOOK_`. Check 6 continua zerado porque
depende do TRACKER, que é a Fase 5.

---

## 2026-08-07 — Fase 4: o PRD

`docs/PRD.md` escrito a partir do esqueleto do "Prompt de Entrevista para Gerar PRD" do curso, com as
12 seções exigidas pelo requisito 1 do enunciado. 12 requisitos funcionais (mínimo 8), 6 objetivos com
métrica e meta, 7 itens fora de escopo (mínimo 2), 6 riscos com probabilidade, impacto, mitigação e
plano de contingência (mínimo 2).

**Adaptações do prompt do curso efetivamente aplicadas** (tabela 3.0.2 do planejamento): entrevistado
substituído pela transcrição (1), **"Defaults Inteligentes" desativados** (2), exportação em JSON
ignorada (5), travessão proibido (6), guard-rail de rastreabilidade encadeado (7), e a mesma correção
de hierarquia de títulos já feita no FDD (`###` do esqueleto trocado por `#` e `##`).

**Iteração 1: a adaptação 2 não bastava, porque o esqueleto do curso tem seções que exigem o número
inventado.** Desativar os "Defaults Inteligentes" evita que a IA escreva "p95 abaixo de 150 ms" por
conta própria, mas o esqueleto de saída traz "Disponibilidade" como subseção obrigatória de requisitos
não funcionais, e a lista de checagens de consistência do prompt exige explicitamente que
"requisitos não funcionais incluem pelo menos performance e disponibilidade". A reunião não definiu
meta de disponibilidade nenhuma. As três saídas possíveis eram inventar o número, apagar a seção ou
registrar a ausência. Adotada a terceira: a subseção existe e diz que a reunião não definiu meta, e
em seguida registra o que ela **de fato** fechou sobre indisponibilidade (o evento sobrevive à queda
do worker por `[09:06]`, e o cliente é tolerado por 15 horas por `[09:17]`). Mesmo tratamento em
"Compliance" e em "Acessibilidade", que ficaram sem exigência na reunião. O bloco de citação no
início da seção explica a escolha, para que a lacuna seja lida como decisão e não como esquecimento.

**Iteração 2: um par timestamp+falante errado atravessou três documentos entregues.** Ao conferir as
âncoras do PRD contra a transcrição, apareceu `[09:33]` Larissa, mas em `[09:33]` só falam Bruno e
Marcos. O fechamento de Larissa sobre o `customer_id` não vir do JWT está em `[09:32]`, no mesmo
minuto da contestação de Bruno. O erro nasceu no `catalogo-decisoes.md` da Fase 0 (D-23) e foi
copiado fielmente para RFC, FDD e agora PRD, o que é o comportamento esperado: os documentos citam o
catálogo, então um erro de catálogo se propaga sem atrito. Corrigido nos quatro arquivos.

O ponto interessante é **por que o `qa.sh` não pegou**. O check 5 verifica apenas que o timestamp
existe em algum lugar da transcrição, e `[09:33]` existe. Acrescentado o **check 5b**, que valida o
par completo: para cada `[hh:mm] Nome` citado, exige a linha `[hh:mm] Nome:` na transcrição. É o tipo
de erro que a leitura humana não pega, porque a frase está certa e o minuto é plausível, e que a
verificação mecânica pega em um segundo. Roda limpo agora nos quatro documentos.

**Iteração 3: prioridade e contingência não existem na transcrição.** O esqueleto do curso exige
prioridade em todo requisito funcional e plano de contingência em todo risco. Ninguém na reunião
priorizou requisito nem discutiu plano B. Em vez de inventar, as prioridades foram derivadas da ordem
de construção que Larissa deu ao estimar as sprints em `[09:46]`, e cada contingência usa apenas
mecanismo que a reunião fechou: rotação de secret para vazamento (`[09:21]`), desativação do endpoint
para falha do módulo (`[09:21]`), replay da DLQ para acúmulo (`[09:35]`), volta à instância única para
ordering (`[09:13]`). As duas derivações estão sinalizadas em bloco de citação no documento.

**Fronteira com RFC e FDD, verificada.** O PRD não repete o diagrama do RFC, o payload do evento, os
nomes das tabelas, os status HTTP nem os fluxos de banco. A seção "Arquitetura e abordagem", que o
esqueleto do curso obriga e que é a mais arriscada nesse aspecto, ficou em 4 parágrafos apontando
para RFC e FDD. Os critérios de aceitação do PRD são de produto e observáveis pelo cliente; os
técnicos, com código de erro e verificação de banco, continuam só na seção 9 do FDD, com remissão
explícita.

**Checagem de não-escopo:** varredura por `e-mail`, `dashboard`, `painel`, `rate limit`, `redis`,
`circuit breaker` e `exactly-once` no PRD. Todas as 12 ocorrências estão em contexto de exclusão,
ausência ou alternativa descartada. Nenhuma aparece como capacidade da feature.

**Resultado do `qa.sh`:** 0 falhas estruturais. Checks 4, 5, 5b, 9 e 10 limpos com o PRD dentro do
escopo de varredura. Check 6 continua zerado porque depende do TRACKER, que é a Fase 5.

---

## 2026-08-07 — Fase 5: o Tracker

`docs/TRACKER.md` com **232 itens** rastreados, no formato de colunas fixas exigido pelo requisito 5.
186 linhas com fonte `TRANSCRICAO` (80 por cento, meta 70), 38 com fonte `CODIGO` (meta 5) e 8 com
fonte `AUTOR`.

**O tracker não foi gerado a partir dos documentos, foi gerado a partir do índice da transcrição.**
Essa foi a decisão de método da fase. Pedir para a IA varrer PRD, RFC, FDD e ADRs e listar as âncoras
que ela encontrar produz um tracker que herda qualquer erro dos documentos, porque a fonte da verdade
vira o documento e não a reunião. O caminho usado foi o inverso: primeiro extrair de `TRANSCRICAO.md`
o índice completo de pares `[hh:mm] Nome` válidos (128 pares distintos), e só depois montar cada
linha escolhendo o par a partir desse índice. Um timestamp que não estivesse no índice não tinha como
entrar.

**Iteração 1: uma terceira fonte, que o formato do enunciado não previa.** O enunciado define `Fonte`
como `TRANSCRICAO` ou `CODIGO`. Mas oito itens dos documentos não são nem uma coisa nem outra: as
duas convenções de data (a transcrição só diz "quinta-feira, 09:00", sem data absoluta), a prioridade
dos requisitos funcionais e a classificação de probabilidade dos riscos no PRD, e as quatro
derivações técnicas do FDD (`WEBHOOK_BATCH_SIZE`, formato das duas assinaturas no grace period,
efeito do `DELETE` sobre eventos pendentes e a exclusão de circuit breaker). Forçá-los em
`TRANSCRICAO` seria mentira; omiti-los esconderia justamente o que mais interessa auditar.
Acrescentada a fonte `AUTOR`, com as 8 linhas somadas e explicadas na seção de cobertura. É a métrica
mais honesta do pacote: diz em número quanto dele não veio da reunião.

**Iteração 2: uma seção para o que foi dito e não virou documento.** A primeira versão do tracker
listava só o que entrou. Mas o enunciado é explícito em que identificar o que **não** entra é tão
importante quanto o que entra, e a rastreabilidade fica incompleta se a afirmação errada de Marcos
sobre o `customer_id` (`[09:31]`) simplesmente não aparecer em lugar nenhum: quem for auditar vai
procurá-la. Acrescentada a seção "Itens da reunião deliberadamente ausentes dos documentos", com 5
linhas, cada uma dizendo onde o item foi parar em vez de sumir sem explicação.

**Iteração 3: uma âncora que não é timestamp.** A linha dos revisores do RFC estava ancorada em
`[09:00] Larissa`, que é a fala de abertura da reunião. O par existe e o `qa.sh` aprovava, mas a fala
não diz quem são os revisores: a lista de participantes com papéis está no **cabeçalho** de
`TRANSCRICAO.md`, fora da numeração de timestamps. Trocada a localização para o cabeçalho. Custou uma
linha na proporção de timestamps válidos e é o registro correto. Vale como lembrete de que o check
5b prova que o par existe, não que a fala sustenta a afirmação: essa parte continua sendo leitura
humana.

**Verificações rodadas sobre o tracker:** nenhum ID duplicado, todos os 38 caminhos `CODIGO` existem
(check 4), todos os pares timestamp e falante conferem (check 5b), e a soma das três fontes bate com
o total de itens, o que garante que nenhuma linha ficou sem classificação.

**Resultado do `qa.sh`:** 0 falhas estruturais, com o check 6 finalmente populado: 80 por cento de
`TRANSCRICAO` contra a meta de 70, e 38 linhas `CODIGO` contra a meta de 5.

---

## 2026-08-07 — Fase 6: README do processo e QA final

`README.md` reescrito com as 6 seções do requisito 6, 4 prompts em bloco de código e 5 iterações
desenvolvidas mais 4 resumidas, todas puxadas deste diário. Criado
`docs/_processo/checklist-aceite.md` com a passagem item a item pelos 34 critérios de aceite.

**Iteração 1: o README não estava no escopo dos próprios checks.** Os checks 4, 5 e 5b varriam
`docs/*.md` e `docs/adrs/*.md`. O README, enquanto era um stub, não citava nada; agora cita
timestamps da reunião e caminhos de código como qualquer outro documento, e estava fora da rede.
Ampliado o escopo dos três checks para incluí-lo. Duas falhas apareceram na mesma execução, as duas
reais, e as duas com a mesma causa curiosa: **o README reproduzia literalmente as strings dos bugs
que ele descreve.** A seção sobre o falso positivo do check 4 continha o trecho `prisma/client`
solto, que é exatamente o que disparava o falso positivo; e a seção sobre o check 5b escrevia o par
inválido na adjacência "timestamp seguido de nome", que é o padrão que o 5b procura. Reescritas as
duas frases para descrever o erro sem reproduzir a string que o causa. É melhor texto e mantém o
check estrito, que valia mais do que criar uma lista de exceções.

**Iteração 2: a regra de estilo colidindo com a citação literal.** O check 10 acusou 8 travessões no
README, todos dentro dos blocos de código, na reprodução dos prompts efetivamente usados (os prompts
originais usam `—` para separar termo e definição). Corrigi-los faria o README **mentir sobre o
prompt executado**, que é justamente o que a seção "Prompts customizados" existe para documentar. O
check passou a ignorar blocos delimitados por crase tripla: reproduzir um prompt é citação, não
prosa, e a regra de estilo do curso vale para o texto do documento.

**Iteração 3: um critério de aceite que os endpoints atendiam por interpretação.** O enunciado pede
"pelo menos 4 endpoints com payload de exemplo (request e response)". O FDD tinha 7 endpoints, mas só
2 mostravam corpo de requisição, porque os outros 5 são `GET`, `DELETE` ou `POST` com parâmetro só no
path e **não têm corpo**. A leitura generosa aprova; a literal conta 2. Em vez de discutir a
interpretação, acrescentei a linha de requisição HTTP real (método, path e header de autorização) aos
5 endpoints sem corpo. Agora 6 mostram os dois lados e o `DELETE` mostra requisição e o `204 No
Content` sem corpo, que é o par correto para ele. Custou 5 blocos de 4 linhas e removeu a ambiguidade.

**Sobre a contagem de iterações declarada no README.** São 14 entradas numeradas `Iteração N` neste
diário, distribuídas pelas 6 fases de geração, mais 4 correções no `qa.sh` e 1 auditoria de retomada
a frio do planejamento antes de qualquer geração. O enunciado esperava de 3 a 5 ciclos.

**Resultado final do `qa.sh`:** 0 falhas estruturais em todos os 11 checks, agora com README, PRD,
RFC, FDD, TRACKER e os 7 ADRs dentro do escopo de varredura. Check 6 em 80 por cento de
`TRANSCRICAO` contra a meta de 70, e 38 linhas `CODIGO` contra a meta de 5. Check 9 confirma
`src/`, `prisma/` e `tests/` intactos.

---

<!--
Próximas entradas: uma por ciclo de geração e revisão.
Registrar sempre: prompt usado, o que veio errado ou superficial, e o ajuste feito.
-->
