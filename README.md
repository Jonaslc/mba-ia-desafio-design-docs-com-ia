# Da Reunião ao Documento: Design Docs Gerados por IA

Pacote de design docs da feature **Sistema de Webhooks de Notificação de Pedidos**, produzido a partir
da transcrição de uma reunião técnica e do código de um Order Management System em produção.

| Documento | Arquivo | O que entrega |
| --- | --- | --- |
| PRD | [docs/PRD.md](docs/PRD.md) | 12 requisitos funcionais, 6 objetivos com meta, 7 itens fora de escopo, 6 riscos |
| RFC | [docs/RFC.md](docs/RFC.md) | proposta técnica, 3 alternativas com trade-off, 3 questões em aberto |
| FDD | [docs/FDD.md](docs/FDD.md) | 7 endpoints, 8 códigos `WEBHOOK_*`, 5 invariantes, 14 pontos de integração com o código |
| ADRs | [docs/adrs/](docs/adrs/) | 7 decisões arquiteturais em formato MADR |
| Tracker | [docs/TRACKER.md](docs/TRACKER.md) | 232 itens rastreados à transcrição ou ao código |

---

## Sobre o desafio

O ponto de partida é uma transcrição de 55 minutos, com 155 falas de cinco participantes, e uma
aplicação Node.js em produção que não tem nenhum mecanismo de notificação externa. A tarefa é
transformar as duas coisas em documentação acionável o suficiente para um time começar a codar:
PRD, RFC, FDD, entre 5 e 8 ADRs, um tracker de rastreabilidade e este README.

O que torna o desafio interessante não é a escrita, é a **restrição de origem**. Nada pode entrar em
documento sem estar ancorado num timestamp da reunião ou num caminho de arquivo que existe no
repositório. Isso inverte o modo natural de trabalhar com IA. Um modelo de linguagem é excelente em
produzir um PRD plausível sobre webhooks, e um PRD plausível é exatamente o que reprova aqui: ele
vem cheio de requisitos não funcionais razoáveis que ninguém pediu, de itens que a reunião descartou
explicitamente e de caminhos de arquivo que soam certos e não existem. O trabalho real foi construir
um arranjo em que a IA não conseguisse fazer isso sem que o erro aparecesse.

---

## Ferramentas de IA utilizadas

| Ferramenta | Papel |
| --- | --- |
| **Claude Code (Opus 5)** | ferramenta principal. Leitura da transcrição e do código, extração dos catálogos, geração e revisão crítica de todos os documentos |
| **Prompts do professor** (PRD e FDD) | esqueleto de saída obrigatório dos dois documentos, usados com 7 adaptações documentadas |
| **Plugin `adrs-management`** | apenas o formato MADR e a ideia de relações cruzadas. O fluxo completo não foi executado, pelo motivo abaixo |
| **Plugin `project-analizer`** | avaliado para o mapeamento do código e preterido, pelo motivo abaixo |
| **Script próprio `qa.sh`** | não é IA, mas é o contrapeso dela: 11 verificações mecânicas contra alucinação, rodadas ao fim de cada fase |

**Por que o `adrs-management` não foi rodado.** O plugin faz engenharia reversa de ADRs a partir de
código já escrito, no fluxo `/adr-map` → `/adr-identify` → `/adr-generate`. Aqui a feature **ainda não
existe no código**: rodar o fluxo produziria ADRs do OMS atual, não dos webhooks. Aproveitei o formato
e alimentei com o catálogo de decisões extraído da reunião.

**Por que o `project-analizer` foi preterido.** Ele gera um relatório arquitetural do projeto inteiro.
O que a seção "Integração com o sistema existente" precisava era o oposto: 15 âncoras específicas, com
número de linha, conferidas uma a uma (`changeStatus` na linha 126, `requireRole` na linha 49,
`redactPaths` nas linhas 4 a 11). Fiz a leitura direta dos arquivos e registrei em
[`mapa-codigo.md`](docs/_processo/mapa-codigo.md). Um relatório genérico daria volume, não precisão.

Os 3 diagramas Mermaid foram escritos diretamente dentro do RFC e do FDD, no ponto do fluxo que cada
um descreve, em vez de gerados como arquivos separados.

---

## Workflow adotado

A ordem de produção não é a ordem de leitura, e essa foi a primeira decisão do trabalho.

```
Fase 0   Extração      →  catálogos de evidências (decisões, não-escopo, mapa de código)
Fase 1   7 ADRs        →  esqueleto das decisões, uma a uma
Fase 2   RFC           →  proposta, alternativas, questões em aberto
Fase 3   FDD           →  implementação e integração com o código
Fase 4   PRD           →  consolidação em nível de produto
Fase 5   Tracker       →  rastreabilidade de todo o pacote
Fase 6   README + QA   →  processo e checklist final
```

**Por que os ADRs vêm antes de tudo e o PRD por último.** O instinto é começar pelo PRD, porque é o
documento mais alto. Mas o PRD escrito primeiro vira o texto de referência para os demais, e qualquer
imprecisão nele se propaga para baixo com aparência de fonte. Escrevendo as decisões pontuais
primeiro, cada uma com seu contexto e suas alternativas, o PRD no fim é consolidação de material já
verificado, e o RFC e o FDD já podem linkar ADRs que existem.

**A regra que sustenta o resto:** os documentos nunca foram gerados a partir da transcrição
diretamente. A Fase 0 produziu três catálogos intermediários, e toda geração posterior leu os
catálogos. A transcrição só era consultada para conferir citação literal. Isso concentra o trabalho de
verificação num lugar só: se o catálogo está certo, os quatro documentos estão.

O ciclo de cada fase foi sempre o mesmo:

```
esqueleto do prompt do curso  (formato)
        ↓
catálogos da Fase 0           (conteúdo, com âncora obrigatória por item)
        ↓
guard-rail de rastreabilidade (Prompt B, abaixo)
        ↓
revisão crítica               (leitura contra a transcrição e contra o código)
        ↓
qa.sh                         (verificação mecânica)
        ↓
registro no diario.md         (prompt usado, o que veio errado, o que foi corrigido)
```

O [`diario.md`](docs/_processo/diario.md) foi alimentado **durante** a execução, não reconstruído no
fim. É de onde sai a seção "Iterações e ajustes" deste README, e é a razão de ela ter erros concretos
em vez de generalidades.

---

## Prompts customizados

### 1. Extração com âncora obrigatória (Fase 0)

O prompt que produziu os catálogos. O ponto central é a última regra: sem timestamp, o item não
entra. É o que impede o modelo de resumir a reunião em vez de extraí-la.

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

A penúltima regra existe por causa de uma armadilha real da transcrição, descrita na seção seguinte.

### 2. Guard-rail de geração (Fases 1 a 4)

Encadeado depois do esqueleto do curso em toda geração de documento. Os prompts do professor definem
o formato de saída e nenhum deles exige citar fonte; este preenche essa lacuna.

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

A tabela final é a parte que mais rendeu. Pedir para o modelo declarar o que ele **não** conseguiu
ancorar produz uma lista curta e honesta, e é muito mais barato revisar essa lista do que reler o
documento inteiro procurando o que foi inventado.

### 3. Adaptação do prompt de PRD do curso (Fase 4)

O prompt do professor traz uma seção "Defaults Inteligentes" que manda assumir p95 abaixo de 150 ms,
disponibilidade de 99,9 por cento e tracing distribuído quando o usuário não sabe responder. Nenhum
desses números foi dito na reunião. Este bloco foi anteposto ao prompt original:

```
Use o "Prompt de Entrevista para Gerar PRD" com as seguintes alterações, que têm
precedência sobre o texto original:

1. O entrevistado NÃO é uma pessoa: é TRANSCRICAO.md mais os catálogos da Fase 0.
   Não faça perguntas uma a uma. Só pergunte ao autor o que não existir em fonte nenhuma.

2. A seção "Defaults Inteligentes" está DESATIVADA. Não assuma p95, disponibilidade,
   tracing nem qualquer número que a reunião não tenha dito. Os únicos valores válidos
   são: 10 s de latência aceita [09:02], polling de 2 s [09:09], timeout de 10 s [09:42],
   64 KB [09:24], 5 tentativas [09:17], grace de 24 h [09:21], 100 entregas [09:34].

3. Onde o esqueleto exigir uma seção que a reunião não cobriu (disponibilidade,
   compliance, acessibilidade), NÃO invente e NÃO apague a seção: registre
   explicitamente que a reunião não definiu meta, e descreva o que ela de fato fechou
   sobre o assunto, com a âncora.

4. Ignore a oferta de exportar em JSON no fim. A entrega é Markdown.
```

O item 3 é o que resolveu o conflito mais difícil da Fase 4, descrito abaixo.

### 4. Montagem do Tracker a partir do índice, não dos documentos (Fase 5)

```
NÃO leia os documentos para descobrir as âncoras. Faça o inverso:

1. Extraia de TRANSCRICAO.md o índice completo de pares "[hh:mm] Nome" distintos.
2. Para cada item dos documentos, escolha o par DENTRO desse índice.
3. Se o par que você usaria não estiver no índice, o item está errado no documento:
   reporte em vez de registrar.

Fonte assume três valores, não dois: TRANSCRICAO, CODIGO e AUTOR. Use AUTOR para
convenção ou derivação editorial que a reunião não fechou, e some quantas forem no fim.
```

Varrer os documentos e listar as âncoras encontradas produz um tracker que **herda** os erros deles,
porque a fonte da verdade passa a ser o documento. Partindo do índice da transcrição (128 pares
distintos), um timestamp inventado não tem como entrar.

---

## Iterações e ajustes

Foram **14 ciclos de revisão e correção** registrados no [`diario.md`](docs/_processo/diario.md),
distribuídos pelas 6 fases de geração, mais 3 correções no próprio script de QA e 1 auditoria do
planejamento antes de começar. Os cinco casos abaixo são os que mais mudaram o resultado.

### 1. A IA registrou a versão errada de uma decisão que foi corrigida na própria reunião

Em `[09:31]` Marcos afirma que o `customer_id` vem implícito do JWT. Bruno contesta em `[09:32]` e
Larissa fecha a versão correta no mesmo minuto: vem no body ou no path, porque o JWT é do usuário
operador do sistema, não do cliente B2B.

Uma leitura linear da transcrição registra a primeira versão, que é a que está escrita com mais
clareza e mais parece um requisito. Foi o que aconteceu na primeira extração. A correção virou uma
regra permanente do prompt de extração ("quando um ponto for dito e depois corrigido, registre as
duas falas e marque qual prevalece") e uma verificação contra o código: o `JwtPayload` em
`src/middlewares/auth.middleware.ts` linha 19 tem apenas `sub`, `email` e `role`, o que confirma a
versão final pelo código e não só pela fala.

### 2. Uma citação literal da transcrição que o código desmente

Larissa diz em `[09:51]`: "UUID, segue o padrão do resto do projeto. Tudo é uuid". Escrevi no ADR-005
e no ADR-006 que "todas as PKs em `prisma/schema.prisma` são `String @id @default(uuid())`".

A conferência linha a linha do schema mostrou que **`OrderNumberSequence` usa `Int @id @default(1)`**
(linha 134), por ser tabela singleton de contador. O erro é sutil e passaria em qualquer revisão
superficial, porque a frase citada é literal e a fonte é a Tech Lead. Mas "tudo é uuid" é uma
generalização do falante, não um fato verificado, e o critério do desafio é que o documento não
contradiga o código. Corrigido nos dois ADRs para "os seis modelos de domínio usam UUID, com a
exceção do contador singleton", e o `mapa-codigo.md` ganhou um alerta para não repetir a
generalização nos documentos seguintes.

Este é o caso que mais mudou meu modo de revisar: **citação literal da transcrição não é garantia de
verdade sobre o código.**

### 3. Um par timestamp e falante errado que atravessou três documentos entregues

Ao conferir as âncoras do PRD, apareceu a fala de `[09:33]` atribuída a Larissa. Nesse minuto só
falam Bruno e Marcos: o
fechamento de Larissa está em `[09:32]`. O erro nasceu no catálogo da Fase 0 e foi copiado
fielmente para RFC, FDD e PRD, que é o comportamento esperado do arranjo, já que os documentos citam
o catálogo.

O interessante é **por que o `qa.sh` não pegou**. O check existente verificava apenas que o timestamp
existe em algum lugar da transcrição, e `[09:33]` existe. Acrescentei o check 5b, que valida o par
completo: para cada `[hh:mm] Nome` citado, exige a linha `[hh:mm] Nome:` literal em `TRANSCRICAO.md`.
Corrigido nos quatro arquivos. É o tipo de erro que a leitura humana não pega, porque a frase está
certa e o minuto é plausível, e que a verificação mecânica pega em um segundo.

### 4. O template do curso pedindo o número que a reunião nunca disse

Desativar os "Defaults Inteligentes" evita que o modelo escreva "p95 abaixo de 150 ms" por conta
própria. Mas o esqueleto de saída **obriga** uma subseção "Disponibilidade", e a lista de checagens
do prompt exige que "requisitos não funcionais incluem pelo menos performance e disponibilidade".
A reunião não definiu meta de disponibilidade nenhuma.

As três saídas eram inventar o número, apagar a seção ou registrar a ausência. Adotei a terceira: a
subseção existe, declara que a reunião não definiu meta, e em seguida registra o que ela de fato
fechou sobre indisponibilidade (o evento sobrevive à queda do worker por `[09:06]`, o cliente é
tolerado por cerca de 15 horas por `[09:17]`). Mesmo tratamento em Compliance e Acessibilidade.

O mesmo padrão apareceu no FDD, onde o prompt do curso lista "circuit breaker" entre as estratégias de
resiliência a capturar, e circuit breaker não aparece em nenhum minuto da transcrição. Virou exclusão
explícita, com a observação de que o comportamento equivalente vem do backoff crescente somado à DLQ.

### 5. Uma frase que soava bem e prometia o que o sistema não entrega

O resumo executivo do RFC dizia que "a latência é de 2 segundos no piso e 10 segundos no teto".
Errado em dois níveis: os 10 segundos não são teto do sistema, são o limite que o cliente declarou
aceitável (`[09:02]`) e, por coincidência, também o timeout de uma tentativa (`[09:42]`), três coisas
diferentes com o mesmo número. Pior, a frase omite que **em caso de falha o prazo vai a
aproximadamente 15 horas** por causa do backoff. Um leitor sairia do RFC com a impressão de que a
entrega é garantida em 10 segundos.

Reescrito separando caminho feliz de caminho de falha. É o tipo de frase que passa em revisão
superficial e vira promessa quebrada em produção.

### Outras correções registradas no diário

- **RFC grande demais** (2.727 palavras, acima da faixa de 2 a 4 páginas). O corte foi de escopo, não
  cosmético: uma tabela de 7 linhas repetia argumentos já desenvolvidos nos ADRs, que é a duplicação
  entre documentos que o enunciado penaliza. Reduzida a 4 linhas com link para o ADR.
- **Dois códigos de erro diferentes para a mesma condição.** Sofia classificou a exigência de `https`
  como "só uma validação no schema Zod" (`[09:23]`), enquanto Bruno listou `WEBHOOK_INVALID_URL`
  entre os códigos do módulo (`[09:28]`). São incompatíveis: uma reprovação no Zod vira
  `400 VALIDATION_ERROR`, nunca `WEBHOOK_INVALID_URL`. Resolvido em duas camadas, com a tensão
  registrada no FDD.
- **Uma consequência que ninguém disse em voz alta.** O invariante "não existe status alterado sem
  evento" (`[09:40]`) somado ao teto de 64 KB (`[09:24]`) significa que um payload acima do limite
  **derruba a transição de status do pedido**. É consequência mecânica das duas decisões, e está
  documentada em vez de deixada para o time descobrir em produção.
- **Quatro correções no próprio `qa.sh`**: falso positivo de caminho inexistente, porque a regex
  casava o sufixo do nome de pacote `@prisma/client` como se fosse um arquivo; varredura de
  travessão, que a regra de estilo do curso proíbe e nenhum check cobria; o check 5b descrito acima;
  e a ampliação do escopo dos checks para incluir este README, que passou a citar timestamps e
  caminhos de código como qualquer outro documento.

---

## Como navegar a entrega

### Ordem sugerida de leitura

1. **[docs/PRD.md](docs/PRD.md)** para entender o problema, quem pediu e o que está fora de escopo.
2. **[docs/RFC.md](docs/RFC.md)** para a proposta técnica, as alternativas descartadas e o que ficou
   em aberto. É o documento mais curto e o que dá a visão inteira.
3. **[docs/adrs/](docs/adrs/)** para cada decisão isolada, com contexto e trade-off. O
   [índice](docs/adrs/README.md) traz o grafo de relações entre os 7.
4. **[docs/FDD.md](docs/FDD.md)** para implementar. É o documento mais longo, com contratos, matriz
   de erros e a seção "Integração com o sistema existente".
5. **[docs/TRACKER.md](docs/TRACKER.md)** para auditar a origem de qualquer item dos anteriores.

Quem quiser verificar em vez de ler: rode `bash docs/_processo/qa.sh` a partir da raiz. O enunciado
original do desafio, com os critérios de aceite, está preservado em
[docs/enunciado-original.md](docs/enunciado-original.md), e a fonte primária de tudo é a
[transcrição da reunião](TRANSCRICAO.md), que não foi alterada.

### Estrutura dos arquivos

```
README.md                          este documento, o processo de produção
TRANSCRICAO.md                     fonte primária, 155 falas, não alterada
docs/
├── PRD.md                         produto: por que e o quê
├── RFC.md                         arquitetura: como propomos e o que está em aberto
├── FDD.md                         implementação: como construir
├── TRACKER.md                     rastreabilidade: de onde veio cada coisa
├── enunciado-original.md          o enunciado do desafio, preservado
├── adrs/
│   ├── README.md                  índice e grafo de relações
│   └── ADR-001 a ADR-007          uma decisão por arquivo, formato MADR
└── _processo/                     artefatos de trabalho, não são entregáveis
    ├── PLANEJAMENTO.md            roteiro das 7 fases e registro de progresso
    ├── catalogo-decisoes.md       decisões, requisitos e RNFs com timestamp
    ├── catalogo-nao-escopo.md     o que foi descartado, adiado ou rebaixado
    ├── mapa-codigo.md             âncoras reais do código, conferidas
    ├── diario.md                  registro contínuo de prompts e correções
    └── qa.sh                      11 verificações mecânicas do pacote
```

A pasta `docs/_processo/` não faz parte da entrega pedida. Está versionada de propósito: é a evidência
de que o processo descrito aqui aconteceu, e não uma reconstrução escrita depois.

O código da aplicação (`src/`, `prisma/`, `tests/`) **não foi alterado**, conforme a restrição do
enunciado. O check 9 do `qa.sh` verifica isso a cada execução.
