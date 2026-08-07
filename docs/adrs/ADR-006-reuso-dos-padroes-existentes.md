# ADR-006: Reuso dos padrões existentes do projeto em vez de infraestrutura própria do módulo

| Campo | Valor |
| --- | --- |
| **Status** | Aceito |
| **Data de registro** | 07/08/2026 10:55 |
| **Decisão tomada em** | reunião técnica de quinta-feira, 06/08/2026, 09:00 às 09:53 |
| **Proposta por** | Bruno (Engenheiro Pleno, time de Pedidos), `[09:27]` a `[09:29]` |
| **Fechada por** | Larissa (Tech Lead), `[09:30]` |
| **Participantes da discussão** | Bruno, Diego, Larissa |

> Este é o ADR que ancora a decisão no código existente. Todos os caminhos citados abaixo foram
> conferidos no repositório. Caminhos marcados **(novo)** são propostos pela feature e não existem
> hoje.

## Contexto

O módulo de webhooks é o primeiro componente do sistema que roda fora do ciclo request/response da
API, com processo próprio ([ADR-002](ADR-002-worker-separado-em-polling.md)), tabelas próprias
([ADR-001](ADR-001-outbox-no-mysql.md)) e um contrato público de saída
([ADR-004](ADR-004-hmac-sha256-secret-por-endpoint.md)). Isso cria a tentação de tratá-lo como um
subsistema com convenções próprias.

Bruno abriu o bloco em `[09:27]` afirmando o oposto: a codebase tem um padrão claro, e webhook deve
seguir igual. A restrição de prazo reforça o argumento, com estimativa de 3 sprints incluindo a
revisão de segurança (`[09:46]` Larissa) contra um prazo comercial de fim de novembro (`[09:45]`
Marcos).

O código confirma que o padrão existe e é uniforme, o que torna a aderência barata.

## Decisão

Larissa fechou em `[09:30]`: reuso máximo do que já existe. Em detalhe, cada padrão reaproveitado e
sua âncora no código.

### 1. Estrutura de módulo

`src/modules/customers/` contém cinco arquivos por domínio: controller, service, repository, routes e
schemas. `src/modules/webhooks/` **(novo)** espelha exatamente essa divisão, conforme proposto por
Bruno em `[09:27]` e aceito por Diego em `[09:28]`.

### 2. Hierarquia de erros e prefixo `WEBHOOK_`

`src/shared/errors/app-error.ts` define `AppError` com `statusCode`, `errorCode` e `details`
opcional. `src/shared/errors/http-errors.ts` estende essa base com `BadRequestError`,
`ValidationError`, `UnauthorizedError`, `ForbiddenError`, `NotFoundError`, `ConflictError`,
`UnprocessableEntityError` e dois erros de domínio, `InvalidStatusTransitionError` (409,
`INVALID_STATUS_TRANSITION`) e `InsufficientStockError` (422, `INSUFFICIENT_STOCK`).

Bruno citou exatamente esses dois erros de domínio em `[09:28]` como o modelo a seguir. Os erros do
módulo estendem a classe de status apropriada e passam o código como argumento, no mesmo formato.
Larissa fechou o prefixo em `[09:29]`: `WEBHOOK_` para tudo do módulo.

### 3. Middleware de erro sem alteração

`src/middlewares/error.middleware.ts` trata `AppError` serializando
`{ error: { code, message, details? } }`, além de `ZodError` e dos erros conhecidos do Prisma.

Consequência verificada no código, que confirma a afirmação de Bruno em `[09:29]`: qualquer erro
`WEBHOOK_*` que estenda `AppError` é serializado automaticamente, **sem nenhuma alteração neste
arquivo**.

### 4. Autenticação e autorização

`src/middlewares/auth.middleware.ts` exporta `authenticate` e `requireRole`. O módulo aplica
`authenticate` no router inteiro, seguindo o padrão de `src/modules/orders/order.routes.ts`, e usa
`requireRole('ADMIN')` no endpoint de replay da DLQ (`[09:36]` Larissa e Sofia).

**Evidência de código relevante para outra decisão:** o payload do JWT tratado nesse arquivo contém
apenas `sub`, `email` e `role`. Não há `customer_id` no token. Isso confirma pelo código a correção
que Bruno e Larissa fizeram em `[09:32]` e `[09:33]`: o `customer_id` vem no body ou no path, e não
do JWT, ao contrário do que foi dito inicialmente em `[09:31]`.

### 5. Validação com Zod

`src/middlewares/validate.middleware.ts` aplica validação de `params`, `body` e `query` por rota. É
onde entra a exigência de URL HTTPS, que Sofia classificou em `[09:23]` como "só uma validação no
schema Zod".

### 6. Logging

`src/shared/logger/index.ts` configura Pino com nível por ambiente, base de serviço, timestamp ISO e
redação de campos sensíveis. Bruno foi explícito em `[09:29]`: o logger já está no projeto inteiro e
nada novo entra. O worker usa o mesmo logger.

**Lacuna identificada na leitura do código:** os campos redigidos hoje cobrem `authorization`,
`cookie`, `password`, `passwordHash`, `token` e `accessToken`. A secret do webhook não está coberta.
Ver a consequência negativa correspondente na
[ADR-004](ADR-004-hmac-sha256-secret-por-endpoint.md).

### 7. Registro de rotas e entry-point

`src/routes/index.ts` monta o router da API a partir dos controllers e registra os módulos
existentes. O router de webhooks entra pelo mesmo mecanismo.

`src/server.ts` é o modelo do novo `src/worker.ts` **(novo)**: bootstrap assíncrono, log de evento
nomeado na subida, handlers de `SIGINT` e `SIGTERM` para shutdown gracioso com desconexão do Prisma,
e tratamento de falha fatal.

### 8. Convenções de banco

`prisma/schema.prisma` usa PK `String @id @default(uuid()) @db.Char(36)` nos seis modelos de domínio,
`createdAt` e `updatedAt` padronizados, `@@map` em snake_case e `@@index` explícito. O modelo `Order`
já indexa `status` e `createdAt`, que é exatamente o padrão de índice proposto por Diego para a
outbox em `[09:08]`. Larissa confirmou UUID como PK em `[09:51]`.

Ressalva conferida no schema, para não afirmar mais do que o código sustenta: `OrderNumberSequence`
usa `Int @id`, por ser tabela singleton de contador. A frase de Larissa "tudo é uuid" (`[09:51]`)
vale para entidades, e as quatro tabelas novas de webhook são entidades.

### 9. Cliente Prisma por processo

Diego perguntou em `[09:29]` se o worker abre o mesmo `PrismaClient` ou um separado. Bruno respondeu
em `[09:30]`: separado, porque `PrismaClient` é por processo. Mesmo banco e mesma `DATABASE_URL`, mas
instância nova, já que é outro processo Node.

O código já acomoda isso sem alteração: `src/config/database.ts` exporta a função
`createPrismaClient()` além da instância compartilhada usada pela API. O worker chama a mesma função
para obter a instância dele.

## Alternativas Consideradas

### 1. Infraestrutura própria do módulo de webhooks

Criar hierarquia de erros, logger e convenções específicas para o módulo, tratando-o como subsistema
independente por ele ter processo próprio.

**Descartada** implicitamente pela decisão de `[09:30]` e explicitamente pela afirmação de Bruno em
`[09:29]` de que nada novo entra. O custo seria duplicar comportamento que o
`src/middlewares/error.middleware.ts` já entrega de graça e obrigar quem opera o sistema a conhecer
dois formatos de erro e dois formatos de log.

### 2. Compartilhar a instância de `PrismaClient` entre API e worker

Reaproveitar o pool de conexão já existente, levantado por Diego em `[09:29]`.

**Descartada** por Bruno em `[09:30]` por impossibilidade técnica, e não por preferência:
`PrismaClient` é por processo, e a [ADR-002](ADR-002-worker-separado-em-polling.md) definiu o worker
como processo separado. O compartilhamento aqui é do banco e da `DATABASE_URL`, não do objeto.

### 3. Códigos de erro sem prefixo de módulo

Usar códigos como `NOT_FOUND` ou `INVALID_URL` genéricos, aproveitando as classes já existentes sem
criar novos códigos.

Afastada pela decisão de `[09:29]`. Sem prefixo, um `NOT_FOUND` retornado ao cliente não distingue
pedido inexistente de endpoint de webhook inexistente, o que degrada a capacidade de diagnóstico do
lado do integrador.

## Consequências

### Positivas

- **Custo de implementação reduzido em componentes que não precisam ser escritos.** O tratamento de
  erro, a serialização de resposta, a autenticação, a validação e o logging já existem e funcionam.
  Isso sustenta a estimativa de 3 sprints de `[09:46]`.
- **Contrato de erro uniforme para o integrador.** O cliente recebe o mesmo formato
  `{ error: { code, message } }` do resto da API, e o prefixo `WEBHOOK_` diz de imediato de onde veio
  a falha.
- **Curva de leitura curta para o time.** Quem já mexeu em `src/modules/orders/` ou
  `src/modules/customers/` sabe onde procurar cada coisa no módulo novo.
- **Nenhuma alteração necessária em arquivo existente de infraestrutura.**
  `src/middlewares/error.middleware.ts` absorve os erros novos sem edição, o que reduz o risco de
  regressão em módulos não relacionados.
- **Revisão de segurança mais barata.** Sofia reservou no mínimo dois dias úteis para revisar HMAC e
  geração de secret (`[09:46]`). Como autenticação e validação seguem padrões já revisados, a atenção
  dela fica concentrada no que é realmente novo.

### Negativas

- **O módulo herda as limitações dos padrões existentes.** A lista de campos redigidos do Pino em
  `src/shared/logger/index.ts` não cobre a secret do webhook, e isso só aparece porque a feature traz
  um tipo de segredo que o sistema não tinha antes. Reuso não significa que o padrão está pronto para
  o caso novo.
- **Acoplamento a decisões antigas que ninguém revisitou.** Adotar UUID como PK da outbox foi decidido
  por coerência com o resto do projeto (`[09:51]` Larissa), e não por análise de índice em uma tabela
  de fila com escrita frequente e leitura ordenada por `created_at`. A justificativa é consistência,
  não adequação técnica ao caso.
- **O padrão de módulo foi desenhado para CRUD, não para processamento assíncrono.** A divisão
  controller/service/repository/routes/schemas de `src/modules/customers/` não tem lugar natural para
  o laço do worker. A solução acordada, um arquivo `webhook.worker.ts` **(novo)** dentro do módulo
  (`[09:28]` Bruno), é um acréscimo ao padrão, não uma aplicação dele.
- **Alterações futuras em componentes compartilhados afetam o módulo.** Uma mudança em
  `src/middlewares/error.middleware.ts` ou em `src/middlewares/auth.middleware.ts` passa a impactar
  também a entrega de webhooks.
- **A alteração em `src/modules/orders/order.service.ts` é intrusiva.** Reusar o módulo de pedidos
  significa modificá-lo: a função `publishWebhookEvent(tx, order, fromStatus, toStatus)` proposta por
  Bruno em `[09:41]` e aceita por Diego no mesmo minuto entra dentro da transação existente. A escolha
  de passar o `tx` em vez de injetar um repository no `OrderService` limita o acoplamento, mas não o
  elimina.

### Trade-off aceito

Aceita-se **herdar limitações e decisões antigas dos padrões existentes, e forçar um padrão de CRUD a
acomodar um worker**, em troca de **não escrever infraestrutura nova, manter contrato de erro e log
uniformes e caber em 3 sprints**. O grupo tratou consistência com a codebase como critério acima de
adequação pontual, o que Larissa formulou em `[09:30]` como "reuso máximo do que já existe".

## Decisões relacionadas

- [ADR-001: Padrão Outbox no MySQL](ADR-001-outbox-no-mysql.md)
- [ADR-002: Worker em processo separado, lendo a outbox por polling](ADR-002-worker-separado-em-polling.md)
- [ADR-003: Retry com backoff exponencial e DLQ em tabela separada](ADR-003-retry-com-backoff-e-dlq.md)
- [ADR-004: Assinatura HMAC-SHA256 com secret por endpoint](ADR-004-hmac-sha256-secret-por-endpoint.md)

## Referências

### Transcrição

`[09:08]`, `[09:23]`, `[09:27]`, `[09:28]`, `[09:29]`, `[09:30]`, `[09:31]`, `[09:32]`, `[09:33]`,
`[09:36]`, `[09:41]`, `[09:45]`, `[09:46]`, `[09:48]`, `[09:51]`

### Código existente

| Caminho | Papel no reuso |
| --- | --- |
| `src/shared/errors/app-error.ts` | classe base `AppError` com `statusCode`, `errorCode` e `details` |
| `src/shared/errors/http-errors.ts` | hierarquia de erros e o modelo dos códigos `WEBHOOK_*` |
| `src/middlewares/error.middleware.ts` | serialização automática dos erros novos, sem alteração |
| `src/middlewares/auth.middleware.ts` | `authenticate` e `requireRole`, e a evidência sobre o JWT |
| `src/middlewares/validate.middleware.ts` | validação Zod de params, body e query |
| `src/shared/logger/index.ts` | Pino compartilhado entre API e worker |
| `src/modules/customers/customer.service.ts` | referência da estrutura de cinco arquivos por módulo |
| `src/modules/orders/order.routes.ts` | padrão de router autenticado com validação por rota |
| `src/modules/orders/order.service.ts` | ponto de alteração, transação de `changeStatus` |
| `src/routes/index.ts` | registro do router do módulo |
| `src/server.ts` | modelo para `src/worker.ts` **(novo)** |
| `src/config/database.ts` | instanciação do `PrismaClient` |
| `prisma/schema.prisma` | convenções de PK UUID, `@@map` e `@@index` |
