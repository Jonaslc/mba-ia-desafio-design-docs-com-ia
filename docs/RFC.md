# RFC: Sistema de Webhooks de Notificação de Pedidos

## Metadados

| Campo | Valor |
| --- | --- |
| **Autor** | Jonas Luersen Costa |
| **Status** | Em revisão |
| **Data** | 07/08/2026 |
| **Revisores** | Larissa (Tech Lead), Marcos (Product Manager), Bruno (Engenheiro Pleno, time de Pedidos), Diego (Engenheiro Sênior, time de Plataforma), Sofia (Engenheira de Segurança) |
| **Origem** | reunião técnica de quinta-feira, 06/08/2026, 09:00 às 09:53, registrada em `TRANSCRICAO.md` |
| **Sistema afetado** | Order Management System |
| **Estimativa** | 3 sprints, incluindo a revisão de segurança, `[09:46]` Larissa |

O status "Em revisão" reflete o encaminhamento de Larissa em `[09:50]`: abrir o documento de design e
marcar uma sessão de revisão com Bruno e Diego antes de codar. Sofia condicionou o deploy a uma
revisão de segurança própria, de no mínimo dois dias úteis, focada em HMAC e geração de secret
(`[09:46]`).

---

## Resumo executivo

Propomos notificar clientes B2B por HTTP quando o status de um pedido deles mudar, usando o
**padrão Outbox sobre o MySQL já existente**.

Quando `changeStatus` muda o status de um pedido, a mesma transação que atualiza a order e grava o
histórico também insere o evento em uma tabela de saída. Um **worker em processo separado** lê essa
tabela a cada 2 segundos e executa as chamadas HTTP, com **assinatura HMAC-SHA256** por endpoint,
**5 tentativas com backoff exponencial** e **dead letter queue** para o que esgotar as tentativas.

Quatro consequências desenham o contrato com o cliente:

1. A entrega é **at-least-once**. O cliente deduplica pelo `X-Event-Id`.
2. No caminho feliz, a latência fica entre **0 e 2 segundos** de espera pelo próximo ciclo de
   polling, dentro do teto de 10 segundos que o cliente declarou como "tempo real" (`[09:02]`
   Marcos). Quando há falha de entrega, o retry estende esse prazo até aproximadamente 15 horas.
3. Não há garantia de **ordering global** entre pedidos, apenas por `order_id`.
4. O evento entregue é um **snapshot** do estado no instante da transição, mesmo que a entrega
   ocorra horas depois.

Nenhuma infraestrutura nova entra: sem broker, sem Redis, sem serviço externo. A feature é um módulo
a mais no padrão que a codebase já usa, mais um segundo processo Node.

---

## Contexto e problema

Três clientes B2B (Atlas Comercial, MaxDistribuição e Nova Cargo) pediram formalmente para ser
notificados quando o status dos pedidos deles mudar (`[09:00]` Marcos).

Hoje eles consultam `GET /orders` de tempos em tempos para descobrir se algo mudou, o que Marcos
descreve como integração lenta e cara para o cliente (`[09:00]`). Há pressão comercial concreta: a
Atlas sinalizou que pode migrar para o concorrente se a entrega não sair até o fim do trimestre, e o
prazo acordado é o fim de novembro (`[09:00]` e `[09:45]` Marcos).

**A restrição que define o desenho** apareceu logo no início. Em
`src/modules/orders/order.service.ts`, o método `changeStatus` roda dentro de `prisma.$transaction`,
validando a transição, ajustando estoque quando aplicável, atualizando a order e gravando o
histórico. Bruno apontou em `[09:04]` que acrescentar uma chamada HTTP nessa transação faz com que um
cliente lento trave mudanças de status de outros pedidos, e que a falha do cliente não teria
tratamento possível, porque dar rollback numa transição de pedido por causa de uma notificação
externa não é aceitável.

O problema, portanto, não é de transporte. É de **garantir que "o status mudou" e "o evento existe"
sejam atômicos, sem acoplar a transação de pedidos à disponibilidade de um sistema de terceiro**.

Duas restrições adicionais moldaram as escolhas:

| Restrição | Efeito | Origem |
| --- | --- | --- |
| Abaixo de 10 segundos já é "tempo real" para o cliente | dá folga para uma solução baseada em polling | `[09:02]` Marcos |
| Time pequeno, sem apetite por infraestrutura nova | descarta broker dedicado | `[09:07]` Larissa e Diego |

---

## Proposta técnica

### Visão geral

```mermaid
flowchart LR
    A["API<br/>changeStatus"] -->|"mesma transação"| B[("webhook_outbox")]
    B -->|"polling 2s"| C["Worker<br/>processo separado"]
    C -->|"POST assinado<br/>timeout 10s"| D["Endpoint do cliente"]
    D -->|"falha"| E{"tentativa < 5?"}
    E -->|"sim"| F["agenda retry<br/>1m/5m/30m/2h/12h"]
    F --> B
    E -->|"não"| G[("webhook_dead_letter")]
    G -->|"replay manual<br/>role ADMIN"| B
```

A proposta se decompõe nos cinco blocos abaixo. Cada um remete ao ADR que registra a decisão, o
contexto completo e as alternativas descartadas.

### 1. Outbox no MySQL, dentro da transação

O evento é inserido em uma tabela de saída na mesma transação que muda o status. Se a transação
commitou, o evento existe; se deu rollback, o evento some junto (`[09:06]` Diego). Vale o inverso: se
a inserção falhar, a transação inteira sofre rollback, porque não pode existir status alterado sem
evento correspondente (`[09:40]` Bruno).

O filtro por status assinado é aplicado **na inserção**, e não no envio: se nenhum endpoint do
customer assina aquela transição, a linha não chega a ser criada (`[09:34]` Bruno).

Ver [ADR-001](adrs/ADR-001-outbox-no-mysql.md).

### 2. Worker em processo separado, polling de 2 segundos

Um segundo processo Node, com entry-point próprio, lê os eventos pendentes mais antigos a cada 2
segundos. Roda fora da instância da API porque, nas palavras de Diego em `[09:11]`, se a API reinicia
perde o worker. O sistema opera com **uma única instância**, o que dá ordenação por `order_id` de
graça e sustenta a limitação declarada adiante.

Ver [ADR-002](adrs/ADR-002-worker-separado-em-polling.md).

### 3. Retry com backoff e dead letter queue

Cinco tentativas, com esperas de 1 minuto, 5 minutos, 30 minutos, 2 horas e 12 horas, o que dá uma
janela de aproximadamente 15 horas entre a primeira falha e a última tentativa (`[09:17]` Diego).
Estouro do timeout de 10 segundos também conta como falha (`[09:42]` Diego).

Esgotadas as tentativas, o evento vai para uma tabela de dead letter separada. O reprocessamento é
manual, por endpoint administrativo restrito à role `ADMIN` e com registro de quem executou
(`[09:18]` Diego, `[09:36]` Sofia e Larissa).

Ver [ADR-003](adrs/ADR-003-retry-com-backoff-e-dlq.md).

### 4. Autenticidade por HMAC-SHA256, com secret por endpoint

Cada envio é assinado com HMAC-SHA256 sobre o corpo, e a assinatura viaja em header. **Cada endpoint
tem sua própria secret**, e não existe secret global da plataforma, pelo argumento de Sofia em
`[09:21]`: "se vaza uma, vaza tudo". O contexto é concreto, já que a plataforma já teve um cliente
que vazou a secret em log da aplicação dele (`[09:22]` Diego). A secret é rotacionável pela API, e a
anterior permanece válida por 24 horas em paralelo para dar tempo de migração ao cliente.

Ver [ADR-004](adrs/ADR-004-hmac-sha256-secret-por-endpoint.md).

### 5. Entrega at-least-once, com snapshot do payload

A plataforma garante entrega **pelo menos uma vez**. Cada evento carrega um UUID estável, gerado na
inserção na outbox e repetido em todas as tentativas, inclusive em replay da DLQ. A deduplicação é
feita pelo cliente (`[09:25]` Diego), e Marcos assumiu documentar a exigência no portal do
desenvolvedor (`[09:26]`).

O corpo do evento é renderizado e gravado **no momento da inserção**, e não no do envio. Assim, se o
pedido mudar depois, o evento continua refletindo o estado de quando o status mudou (`[09:52]`
Larissa).

Ver [ADR-005](adrs/ADR-005-at-least-once-com-x-event-id.md) e
[ADR-007](adrs/ADR-007-snapshot-do-payload-na-insercao.md).

### Aderência ao que já existe

A feature não introduz padrão novo. O módulo segue a estrutura de cinco arquivos usada em
`src/modules/customers/`, os erros estendem o `AppError` de `src/shared/errors/app-error.ts` com
prefixo `WEBHOOK_`, e por isso são serializados por `src/middlewares/error.middleware.ts` sem
alteração nenhuma. Autenticação e autorização reusam `src/middlewares/auth.middleware.ts`, e o
logging usa o Pino já configurado.

Ver [ADR-006](adrs/ADR-006-reuso-dos-padroes-existentes.md). O mapeamento arquivo a arquivo fica na
seção "Integração com o sistema existente" do [FDD](FDD.md).

### Limites desta proposta

Fora do escopo, por decisão explícita da reunião:

| Item | Situação | Origem |
| --- | --- | --- |
| Alerta por e-mail ao cliente quando o webhook dele falha | adiado para a próxima fase, depois de medir o impacto | `[09:37]` Larissa |
| Dashboard ou painel visual para o cliente | descartado desta entrega, é projeto do time de frontend | `[09:40]` Larissa |
| Webhooks de entrada, do cliente para a plataforma | fora de escopo por definição, o fluxo é apenas outbound | `[09:02]` Marcos |
| Arquivamento das linhas já entregues da outbox | fora do escopo desta feature | `[09:08]` Diego |

---

## Alternativas consideradas

### 1. Disparo HTTP síncrono dentro de `changeStatus`

Chamar o endpoint do cliente diretamente no service de orders, no momento da transição.

**Trade-off que motivou o descarte:** troca simplicidade máxima de implementação por acoplar a
latência e a taxa de erro da transação de pedidos à disponibilidade de um sistema de terceiro. Bruno
descreveu o efeito em `[09:04]`: qualquer cliente lento trava mudanças de status de outros pedidos. E
a falha não tem tratamento possível, porque dar rollback na mudança de status por causa de um cliente
fora do ar não é aceitável. Diego classificou como "fora de questão" em `[09:06]`.

### 2. Redis Streams ou fila externa equivalente

Publicar o evento em um broker dedicado no momento da transição.

**Trade-off que motivou o descarte:** troca capacidade de escala e desacoplamento por custo de
operação e por uma regressão na garantia central. Larissa observou em `[09:07]` que exigiria subir
mais infraestrutura, e Diego foi direto: o time é pequeno e subir Redis Cluster para isso é
overengineering. Além do custo, a publicação em um broker externo não participa da transação do
MySQL, então reintroduz exatamente o problema de atomicidade que a proposta existe para resolver.

### 3. Trigger de banco notificando o worker

Usar trigger do MySQL para tornar o processamento reativo em vez de periódico, proposta de Bruno em
`[09:09]`.

**Trade-off que motivou o descarte:** troca 2 segundos de latência por uma dependência que o banco
não oferece. Diego respondeu no mesmo minuto que o MySQL não tem o mecanismo `LISTEN/NOTIFY` do
Postgres: uma trigger executa SQL, mas não notifica processo externo. Fazer isso funcionar exigiria
improvisar (escrever em arquivo, bater em um endpoint), o que ele classificou como "esquisito". O
argumento decisivo foi que o ganho não é necessário, já que polling de 2 segundos cabe com folga no
teto de 10 segundos.

### 4. Alternativas de parâmetro, decididas dentro dos ADRs

Quatro escolhas menores foram disputadas na reunião e não alteram a arquitetura proposta. Ficam
registradas aqui em uma linha cada; a discussão completa está no ADR correspondente.

| Alternativa | Trade-off do descarte | ADR |
| --- | --- | --- |
| Secret global da plataforma | gestão mais simples, ao custo de que um vazamento comprometa todos os clientes | [ADR-004](adrs/ADR-004-hmac-sha256-secret-por-endpoint.md) |
| Garantia exactly-once | contrato mais confortável para o cliente, ao custo de coordenação bilateral | [ADR-005](adrs/ADR-005-at-least-once-com-x-event-id.md) |
| 3 tentativas em vez de 5, ou retry indefinido | os extremos opostos: 3 mata o evento em cerca de 30 minutos, sem teto ele fica pendurado para sempre | [ADR-003](adrs/ADR-003-retry-com-backoff-e-dlq.md) |
| Renderizar o payload no envio | linha da outbox menor, ao custo de entregar evento internamente inconsistente quando o pedido muda no intervalo | [ADR-007](adrs/ADR-007-snapshot-do-payload-na-insercao.md) |

---

## Questões em aberto

### 1. Rate limiting de saída por cliente

Diego levantou em `[09:38]`: se um cliente tem 50 pedidos mudando de status em um minuto, a
plataforma o bombardeia com 50 chamadas.

**Situação:** não decidido. Diego propôs observar e implementar se virar problema, e Larissa
registrou como "observar e decidir depois" (`[09:39]`).

**Para fechar:** medir a distribuição real de eventos por cliente por minuto depois do lançamento, e
definir se o limite, caso exista, é por endpoint ou por customer.

### 2. Escala do worker e a garantia de ordering

A ordenação por `order_id` existe **porque** roda um único worker. Diego explicou em `[09:12]` que
com múltiplos workers em paralelo a garantia se perde, e citou particionamento por `order_id` ou lock
pessimista como caminhos possíveis, classificando o assunto como "problema do futuro, não agora"
(`[09:13]`).

**Situação:** adiado. Larissa fechou como limitação conhecida (`[09:13]`) e Marcos observou que os
clientes nunca pediram ordering global (`[09:14]`).

**Para fechar:** a garantia depende de uma escolha operacional que o código não impõe, e subir uma
segunda instância do worker a quebra em silêncio. É preciso decidir entre impedir isso por design ou
aceitar formalmente a perda.

### 3. Permissões do CRUD de configuração de webhook

Marcos perguntou em `[09:36]` se o CRUD pode aceitar qualquer role autenticada. Sofia respondeu em
`[09:37]`: "por enquanto sim, mais pra frente a gente pode endurecer". Apenas o endpoint de replay da
DLQ tem restrição de role nesta entrega.

**Situação:** adiado explicitamente.

**Para fechar:** hoje um usuário com role `OPERATOR` pode cadastrar, editar ou remover endpoints de
qualquer customer, já que o `customer_id` vem no body ou no path e não do JWT (`[09:32]` Larissa).
Decidir se isso é aceitável antes do deploy, na revisão de segurança que Sofia reservou em `[09:46]`.

---

## Impacto e riscos

### Impacto no sistema existente

| Área | Impacto |
| --- | --- |
| `changeStatus` | ganha uma escrita a mais dentro da transação, e passa a poder falhar por causa do módulo de webhooks |
| Operação | passa a existir um segundo processo para implantar, monitorar e reiniciar |
| Banco | quatro tabelas novas e uma migration; a outbox cresce sem rotina de arquivamento nesta fase |
| Middlewares e logger | nenhuma alteração necessária, exceto estender a lista de campos redigidos do Pino para cobrir a secret |
| Contrato público da API | endpoints novos, sem alteração nos existentes |

### Riscos

| Risco | Probabilidade | Impacto | Mitigação |
| --- | --- | --- | --- |
| Cliente não implementa deduplicação e processa evento repetido | Média | Alto para o cliente | `X-Event-Id` estável em todas as tentativas e documentação destacada no portal, assumida por Marcos em `[09:26]` |
| Vazamento de secret do webhook | Média, já ocorreu antes (`[09:22]` Diego) | Alto | secret por endpoint limita o raio a um cliente, e a rotação com grace de 24 horas permite recuperação sem indisponibilidade. Falta estender a redação de log em `src/shared/logger/index.ts`, que hoje não cobre a secret |
| Falha no módulo de webhooks impede mudanças de status | Baixa | Alto | é consequência intencional da atomicidade (`[09:40]` Bruno). Mitigar com cobertura de teste na inserção e com o filtro por status assinado, que reduz a frequência da escrita |
| Segunda instância do worker subir por engano e quebrar a ordenação | Média | Médio | questão em aberto nº 2. Hoje a proteção é apenas operacional |
| Eventos acumulados na DLQ passarem despercebidos | Média | Médio | métrica de tamanho da DLQ na observabilidade. O alerta por e-mail foi adiado (`[09:37]`) e o painel visual descartado (`[09:40]`), então não há aviso automático nesta fase |
| Prazo de fim de novembro não ser cumprido | Média | Alto, risco comercial de perder a Atlas (`[09:00]` Marcos) | estimativa de 3 sprints com a revisão de Sofia incluída (`[09:46]` Larissa), e escopo enxuto pela ausência de infraestrutura nova |

---

## Decisões relacionadas

| ADR | Decisão |
| --- | --- |
| [ADR-001](adrs/ADR-001-outbox-no-mysql.md) | Padrão Outbox no MySQL, na mesma transação de `changeStatus` |
| [ADR-002](adrs/ADR-002-worker-separado-em-polling.md) | Worker em processo separado, polling de 2 segundos |
| [ADR-003](adrs/ADR-003-retry-com-backoff-e-dlq.md) | Retry com backoff, 5 tentativas, e DLQ em tabela separada |
| [ADR-004](adrs/ADR-004-hmac-sha256-secret-por-endpoint.md) | HMAC-SHA256, secret por endpoint, rotação com grace de 24 horas |
| [ADR-005](adrs/ADR-005-at-least-once-com-x-event-id.md) | Entrega at-least-once, com deduplicação pelo cliente via `X-Event-Id` |
| [ADR-006](adrs/ADR-006-reuso-dos-padroes-existentes.md) | Reuso dos padrões existentes do projeto |
| [ADR-007](adrs/ADR-007-snapshot-do-payload-na-insercao.md) | Snapshot do payload renderizado na inserção na outbox |

## Documentos relacionados

- [PRD](PRD.md): problema, público-alvo, escopo e métricas de sucesso
- [FDD](FDD.md): contratos dos endpoints, matriz de erros `WEBHOOK_*`, fluxos detalhados e integração
  arquivo a arquivo com o código existente
- [Tracker de rastreabilidade](TRACKER.md): origem de cada item deste documento
