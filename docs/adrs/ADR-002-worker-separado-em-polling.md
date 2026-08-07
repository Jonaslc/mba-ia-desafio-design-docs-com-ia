# ADR-002: Worker em processo separado, lendo a outbox por polling de 2 segundos

| Campo | Valor |
| --- | --- |
| **Status** | Aceito |
| **Data de registro** | 07/08/2026 10:55 |
| **Decisão tomada em** | reunião técnica de quinta-feira, 06/08/2026, 09:00 às 09:53 |
| **Proposta por** | Diego (Engenheiro Sênior, Plataforma), `[09:09]` e `[09:11]` |
| **Fechada por** | Larissa (Tech Lead), `[09:10]` |
| **Participantes da discussão** | Larissa, Bruno, Diego, Marcos |

## Contexto

A [ADR-001](ADR-001-outbox-no-mysql.md) definiu que o evento é gravado em `webhook_outbox` dentro da
transação de `changeStatus`. Restava definir **quem lê essa tabela e como**.

Duas restrições concretas moldaram a decisão:

1. **Requisito de latência.** Marcos verificou com os clientes: qualquer coisa abaixo de 10 segundos
   já conta como tempo real para eles (`[09:02]`). O que importa é que o evento não fique pendurado.
2. **Limitação do banco.** O sistema roda em MySQL, e não em Postgres.

Havia ainda a questão de onde o processo de leitura deveria viver: dentro da instância da API ou
como um processo próprio.

## Decisão

Duas decisões acopladas, registradas juntas porque uma não faz sentido sem a outra.

### 1. Leitura por polling a cada 2 segundos

O worker roda em laço, e a cada 2 segundos busca os eventos pendentes mais antigos, processa e marca
o resultado (`[09:09]` Diego). A leitura é em batch pequeno, apenas dos pendentes, ordenada pelos
mais antigos, apoiada nos índices de status e `created_at` definidos na
[ADR-001](ADR-001-outbox-no-mysql.md).

Larissa registrou explicitamente a consequência ao fechar a decisão em `[09:10]`: a latência mínima
passa a ser de 2 segundos no pior caso, e o grupo aceita isso. Marcos confirmou no mesmo momento que
2 segundos serve (`[09:10]`).

### 2. Processo separado da API

O worker **não** roda dentro da instância da API. Justificativa de Diego em `[09:11]`: se a API
reinicia, perde o worker.

A forma proposta por Larissa em `[09:11]` e detalhada por Bruno em `[09:28]`:

| Item | Definição | Origem |
| --- | --- | --- |
| Entry-point | `src/worker.ts` **(novo)**, espelhando o padrão de `src/server.ts` | `[09:11]` Larissa |
| Lógica de processamento | dentro do módulo, em `src/modules/webhooks/webhook.worker.ts` **(novo)** | `[09:28]` Bruno |
| Script de execução | `npm run worker` **(novo)** | `[09:11]` Larissa |
| Banco | o mesmo, mesma `DATABASE_URL` | `[09:11]` Diego |
| Cliente Prisma | instância própria, porque `PrismaClient` é por processo | `[09:30]` Bruno |

### 3. Concorrência: um único worker

Diego levantou o efeito sobre ordenação em `[09:12]`: com um único worker, o processamento segue a
ordem de `created_at` da outbox e o cliente recebe na ordem correta. Com múltiplos workers em
paralelo, essa garantia se perde.

A decisão de Larissa em `[09:13]` foi documentar como **limitação conhecida**: não há garantia de
ordering global, apenas por `order_id` e apenas enquanto houver um único worker. Marcos confirmou em
`[09:14]` que os clientes nunca pediram ordering global, apenas saber se cada pedido mudou.

Escala horizontal do worker (particionamento por `order_id` ou lock pessimista) foi classificada por
Diego como "problema do futuro, não agora" (`[09:13]`) e está fora do escopo desta entrega.

## Alternativas Consideradas

### 1. Trigger de banco notificando o worker

Bruno propôs usar trigger do MySQL para tornar a leitura reativa em vez de periódica (`[09:09]`).

**Descartada** por Diego no mesmo minuto (`[09:09]`): o MySQL não tem o mecanismo `LISTEN/NOTIFY` do
Postgres. Trigger no MySQL executa SQL, mas não notifica processo externo. Para avisar o worker seria
necessário improvisar (escrever em arquivo, bater em um endpoint), o que Diego classificou como
"esquisito". O argumento decisivo foi que o ganho não é necessário: polling de 2 segundos já atende
o requisito de 10 segundos com folga.

### 2. Worker dentro do processo da API

Executar o laço de processamento em background na mesma instância que serve o HTTP.

**Descartada** em `[09:11]` por Diego: se a API reinicia, o worker morre junto. Além do ciclo de vida
acoplado, um deploy da API interromperia entregas em andamento.

### 3. Intervalo de polling mais curto ou mais longo

Não houve proposta concorrente explícita de outro intervalo. O valor de 2 segundos foi proposto e
aceito na mesma passagem (`[09:09]` a `[09:10]`), calibrado contra o teto de 10 segundos declarado
pelo cliente. Registrado aqui para deixar claro que 2 segundos é um número dito na reunião, e não uma
convenção genérica.

## Consequências

### Positivas

- **Ciclo de vida independente.** Deploy, reinício ou crash da API não interrompem o processamento
  de eventos, e o inverso também vale.
- **Latência dentro do requisito com folga.** 2 segundos de pior caso contra um teto de 10 segundos
  declarado pelo cliente (`[09:02]` Marcos).
- **Nenhuma dependência de recurso exótico do banco.** A solução não depende de trigger, extensão ou
  mecanismo de notificação, o que a mantém portável e simples de testar.
- **Ordering por `order_id` sai de graça.** Com um único worker lendo por `created_at`, o cliente
  recebe as transições de um mesmo pedido na ordem em que ocorreram.

### Negativas

- **Piso de latência de 2 segundos.** Mesmo com o sistema ocioso, o evento espera o próximo ciclo.
  Aceito explicitamente por Larissa em `[09:10]`.
- **Consultas periódicas ao banco mesmo sem eventos.** O worker consulta a outbox a cada 2 segundos
  independentemente de haver trabalho, o que é custo constante ainda que pequeno.
- **Ponto único de processamento.** Um único worker é também um gargalo e um ponto de falha único.
  Se ele cai, nenhum evento sai até que volte. A mitigação (múltiplos workers) foi adiada em
  `[09:13]`.
- **Novo artefato operacional.** Passa a existir um segundo processo para implantar, monitorar e
  reiniciar, com `npm run worker` **(novo)** e um entry-point `src/worker.ts` **(novo)** que precisam
  de tratamento de shutdown gracioso equivalente ao que `src/server.ts` já faz.
- **A garantia de ordenação é frágil por construção.** Ela depende de uma escolha operacional (rodar
  uma única instância) que não é imposta pelo código. Subir uma segunda instância quebra a garantia
  em silêncio.

### Trade-off aceito

Aceita-se **um piso de latência de 2 segundos, consultas periódicas ociosas e um ponto único de
processamento** em troca de **independência entre API e entrega, e ausência de qualquer mecanismo de
notificação especializado**. O grupo aceitou o piso de latência porque ele consome 20% de um
orçamento de 10 segundos definido pelo próprio cliente.

## Decisões relacionadas

- [ADR-001: Padrão Outbox no MySQL](ADR-001-outbox-no-mysql.md)
- [ADR-003: Retry com backoff exponencial e DLQ em tabela separada](ADR-003-retry-com-backoff-e-dlq.md)
- [ADR-006: Reuso dos padrões existentes do projeto](ADR-006-reuso-dos-padroes-existentes.md)

## Referências

- `TRANSCRICAO.md`: `[09:02]`, `[09:09]`, `[09:10]`, `[09:11]`, `[09:12]`, `[09:13]`, `[09:14]`,
  `[09:28]`, `[09:30]`, `[09:48]`
- `src/server.ts`: padrão de entry-point (bootstrap, logger, `SIGINT`/`SIGTERM`, `$disconnect`) a ser
  espelhado por `src/worker.ts` **(novo)**
- `src/config/database.ts`: expõe `createPrismaClient()`, usado pelo worker para obter a instância
  própria do processo
