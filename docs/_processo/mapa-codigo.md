# Mapa do Código Existente

> Artefato da Fase 0. Todas as âncoras abaixo foram lidas e conferidas no repositório.
> Alimenta a seção obrigatória "Integração com o sistema existente" do FDD (seção 11 do FDD),
> o ADR-006 e as linhas com `Fonte = CODIGO` do `TRACKER.md`.
>
> **Convenção:** caminhos marcados `(novo)` **não existem hoje**, são propostos pela feature.
> Nos documentos entregues eles devem vir sempre marcados assim, e a allowlist do `qa.sh`
> precisa cobri-los.

Stack conferida em `package.json`: Node >= 20, TypeScript, Express 4.21.1, Prisma Client 5.22.0,
MySQL, Pino 9.5.0, Zod, JWT via `jsonwebtoken` 9.0.2, testes em Vitest. Módulo ESM (`"type": "module"`,
imports com extensão `.js`).

---

## 1. Ponto de integração crítico

### `src/modules/orders/order.service.ts`

| Fato | Detalhe |
| --- | --- |
| Método | `changeStatus(id, input, userId)`, **linha 126** |
| Transação | Todo o corpo roda dentro de `this.prisma.$transaction(async (tx) => { ... })`, **linha 131** |
| O que faz na transação | valida existência da order (`136`), bloqueia transição para o mesmo status (`140`), valida a transição via `canTransition` (`147`), debita ou repõe estoque (`151` a `156`), atualiza a order (`158`), insere em `orderStatusHistory` (`159`), recarrega e retorna (`169`) |
| Onde o evento deve ser inserido | Dentro da mesma transação, após `tx.orderStatusHistory.create`, antes do retorno |

**Nuance conferida no código, importante para não escrever besteira:** Bruno diz em `[09:04]` que a
transação "atualiza orders, insere na order_status_history, decrementa stock_quantity". Os três
existem, mas o estoque é **condicional**: `shouldDebitStock` só é verdadeiro na transição
`PENDING → PAID`, e `shouldReplenishStock` só quando o destino é `CANCELLED` vindo de `PAID` ou
`PROCESSING` (`src/modules/orders/order.status.ts`, linhas 29 a 37). Descrever como se fosse
incondicional contradiz o código.

**Assinatura proposta na reunião** (`[09:41]` Bruno, aceita `[09:41]` Diego):
`publishWebhookEvent(tx, order, fromStatus, toStatus)`, uma função que recebe o `tx` client em vez
de injetar um repository inteiro no `OrderService`.

### `src/modules/orders/order.status.ts`

Máquina de estados, conferida:

```
PENDING     -> PAID, CANCELLED
PAID        -> PROCESSING, CANCELLED
PROCESSING  -> SHIPPED, CANCELLED
SHIPPED     -> DELIVERED
DELIVERED   -> (terminal)
CANCELLED   -> (terminal)
```

Exporta `canTransition`, `allowedTransitions`, `isTerminal`, `shouldDebitStock`,
`shouldReplenishStock`. Define o domínio válido de `from_status` e `to_status` do payload do evento
e a lista de status que um endpoint pode assinar (RF-06).

---

## 2. Padrões reaproveitáveis (base do ADR-006)

### `src/shared/errors/http-errors.ts`

Hierarquia conferida, toda estendendo `AppError` (`src/shared/errors/app-error.ts`, linha 3):

| Classe | Status | Código |
| --- | --- | --- |
| `BadRequestError` | 400 | `BAD_REQUEST` |
| `ValidationError` | 400 | `VALIDATION_ERROR` |
| `UnauthorizedError` | 401 | `UNAUTHORIZED` |
| `ForbiddenError` | 403 | `FORBIDDEN` |
| `NotFoundError` | 404 | `NOT_FOUND` |
| `ConflictError` | 409 | `CONFLICT` (sobrescrevível) |
| `UnprocessableEntityError` | 422 | `UNPROCESSABLE_ENTITY` (sobrescrevível) |
| `InvalidStatusTransitionError` | 409 | `INVALID_STATUS_TRANSITION` (linha 45) |
| `InsufficientStockError` | 422 | `INSUFFICIENT_STOCK` (linha 55) |

O padrão que os erros `WEBHOOK_*` devem seguir: estender a classe de status apropriada e passar o
código como segundo argumento, exatamente como `InvalidStatusTransitionError` faz. Confirma
`[09:28]` Bruno e `[09:29]` Larissa.

`AppError` carrega `statusCode`, `errorCode` e `details` opcional.

### `src/middlewares/error.middleware.ts`

Middleware centralizado. Trata, nesta ordem: `AppError` (linha 15, serializa
`{ error: { code, message, details? } }`), `ZodError` (linha 26, vira 400 `VALIDATION_ERROR`),
`Prisma.PrismaClientKnownRequestError` para `P2002` (409) e `P2025` (404), e por fim 500 genérico
com log via Pino.

**Consequência para o FDD:** qualquer erro `WEBHOOK_*` que estenda `AppError` é serializado
automaticamente, sem alteração neste arquivo. Confirma `[09:29]` Bruno.

### `src/middlewares/auth.middleware.ts`

| Export | Linha | Uso na feature |
| --- | --- | --- |
| `authenticate` | 27 | protege todas as rotas do módulo de webhooks |
| `requireRole(...roles)` | 49 | `requireRole('ADMIN')` no endpoint de replay (D-20) |
| `AuthUser` | 6 | `{ id, email, role }` |

**Evidência de código para a decisão D-23:** o `JwtPayload` (linha 19) tem apenas `sub`, `email` e
`role`, e `req.user` é montado com `{ id, email, role }` na linha 42. **Não existe `customer_id` no
token.** Isso confirma pelo código a correção que Bruno e Larissa fizeram em `[09:32]`,
e desmente a afirmação inicial de Marcos em `[09:31]`.

`UserRole` no schema tem apenas `ADMIN` e `OPERATOR`, o que valida a exigência de `[09:36]` Sofia.

### `src/shared/logger/index.ts`

Pino configurado com: nível vindo de `env.LOG_LEVEL`, `base: { service: 'order-management-api', env }`,
timestamp ISO, `pino-pretty` em desenvolvimento, e **redação de campos sensíveis** (linhas 4 a 11):
`req.headers.authorization`, `req.headers.cookie`, `*.password`, `*.passwordHash`, `*.token`,
`*.accessToken`.

**Gancho para o FDD:** a secret do webhook não está coberta por esses paths. Como Diego relata em
`[09:22]` que já houve cliente que vazou secret em log, a lista de `redactPaths` é o lugar natural
para tratar isso. Registrar como ponto de integração, não como decisão nova.

### Padrão de módulo, exemplo em `src/modules/customers/`

Cinco arquivos por domínio, confirmando `[09:27]` Bruno:
`customer.controller.ts`, `customer.service.ts`, `customer.repository.ts`, `customer.routes.ts`,
`customer.schemas.ts`. O módulo `src/modules/webhooks/` **(novo)** deve espelhar exatamente isso.

### `src/modules/orders/order.routes.ts`

Padrão de rota conferido: `router.use(authenticate)` aplicado ao router inteiro, depois cada rota
com `validate({ params, body, query })` e o handler do controller. É o padrão que as rotas de
webhook devem seguir.

### `src/routes/index.ts`

`buildApiRouter(controllers)` registra os cinco routers existentes (`/auth`, `/users`, `/customers`,
`/products`, `/orders`) e declara o type `Controllers`. Ponto de registro do router de webhooks:
adicionar a entrada em `Controllers` e a linha `router.use('/webhooks', ...)`.

### `src/server.ts`

Entry-point da API, 27 linhas. Padrão a espelhar em `src/worker.ts` **(novo)**: `bootstrap()` async,
logger com evento nomeado (`server_started`), handlers de `SIGINT` e `SIGTERM` para shutdown gracioso
com `prisma.$disconnect()`, e `.catch` final com `logger.fatal`. Confirma `[09:11]` Larissa.

### `package.json`

Scripts existentes: `dev`, `build`, `start`, `db:migrate`, `db:reset`, `db:seed`, `test`,
`test:watch`, `lint`, `format`.

⚠️ **Não existe script `worker`.** Larissa propõe `npm run worker` em `[09:11]`. É adição proposta,
não fato do repositório. Marcar como `(novo)` sempre que citado.

---

## 3. Banco de dados

### `prisma/schema.prisma`

Datasource MySQL. Enums: `UserRole` (`ADMIN`, `OPERATOR`) e `OrderStatus` (`PENDING`, `PAID`,
`PROCESSING`, `SHIPPED`, `DELIVERED`, `CANCELLED`).

Modelos existentes: `User`, `Customer`, `Product`, `Order`, `OrderItem`, `OrderStatusHistory`,
`OrderNumberSequence`.

**Convenções conferidas, a serem seguidas pelas tabelas novas:**

- PK `String @id @default(uuid()) @db.Char(36)` nos **seis modelos de domínio** (`User`, `Customer`,
  `Product`, `Order`, `OrderItem`, `OrderStatusHistory`). Confirma D-26 e `[09:51]` Larissa.
  ⚠️ **Exceção conferida:** `OrderNumberSequence` usa `Int @id @default(1)` (linha 134), por ser
  tabela singleton de contador. A frase de Larissa "tudo é uuid" vale para entidades, não
  literalmente para todas as tabelas. Não escrever "todas as PKs são UUID" nos documentos.
- `createdAt DateTime @default(now())` e `updatedAt DateTime @updatedAt`.
- `@@map("nome_snake_case")` em todos os modelos.
- Índices declarados com `@@index([campo])`. `Order` já indexa `status` e `createdAt`, exatamente o
  padrão que Diego propõe para a outbox em `[09:08]`.

**Campos do `Order` disponíveis para o payload** (`[09:43]` Diego): `id`, `orderNumber`,
`customerId`, `status`, `totalCents` existem no modelo (linhas 75 a 81). O payload proposto é
compatível com o schema.

Tabelas novas **(novas)**: `webhook_endpoints`, `webhook_outbox`, `webhook_deliveries`,
`webhook_dead_letter`.

### `prisma/migrations/`

Uma migration existente: `20260519182739_init`. As tabelas novas exigem migration adicional
**(nova)**.

---

## 4. Testes

`tests/orders.test.ts`, `tests/auth.test.ts`, `tests/helpers/factories.ts`, `tests/setup.ts`,
configurados em `vitest.config.ts`. Referência para a estratégia de testes do PRD e para os
critérios de aceite técnicos do FDD. **Não alterar.**

---

## 5. Resumo: caminhos citáveis nos documentos

**Existentes** (podem ser citados livremente, o `qa.sh` valida):

```
src/modules/orders/order.service.ts
src/modules/orders/order.status.ts
src/modules/orders/order.routes.ts
src/modules/customers/customer.service.ts
src/shared/errors/app-error.ts
src/shared/errors/http-errors.ts
src/middlewares/auth.middleware.ts
src/middlewares/error.middleware.ts
src/middlewares/validate.middleware.ts
src/shared/logger/index.ts
src/routes/index.ts
src/server.ts
src/config/database.ts
prisma/schema.prisma
tests/orders.test.ts
```

**Propostos pela feature** (sempre marcar `(novo)`; já cobertos pela allowlist do `qa.sh`):

```
src/worker.ts
src/modules/webhooks/webhook.controller.ts
src/modules/webhooks/webhook.service.ts
src/modules/webhooks/webhook.repository.ts
src/modules/webhooks/webhook.routes.ts
src/modules/webhooks/webhook.schemas.ts
src/modules/webhooks/webhook.worker.ts
```
