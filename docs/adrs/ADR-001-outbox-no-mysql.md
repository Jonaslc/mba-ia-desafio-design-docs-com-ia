# ADR-001: Padrão Outbox no MySQL para publicação dos eventos de mudança de status

| Campo | Valor |
| --- | --- |
| **Status** | Aceito |
| **Data de registro** | 07/08/2026 10:55 |
| **Decisão tomada em** | reunião técnica de quinta-feira, 06/08/2026, 09:00 às 09:53 |
| **Proposta por** | Diego (Engenheiro Sênior, Plataforma), `[09:06]` |
| **Fechada por** | Larissa (Tech Lead), `[09:08]` |
| **Participantes da discussão** | Larissa, Bruno, Diego |

## Contexto

Três clientes B2B (Atlas Comercial, MaxDistribuição e Nova Cargo) pediram formalmente para ser
notificados quando o status dos pedidos deles mudar. Hoje eles consultam `GET /orders` de tempos em
tempos, o que Marcos descreve como integração "lenta e cara" para o cliente (`[09:00]` Marcos).

A mudança de status já é uma operação transacional no sistema. Em
`src/modules/orders/order.service.ts`, o método `changeStatus` executa todo o seu corpo dentro de
`prisma.$transaction`: valida a transição, ajusta estoque quando aplicável, atualiza a order e
insere o registro em `orderStatusHistory`.

A pergunta que abriu a reunião foi como disparar a notificação a partir desse ponto
(`[09:03]` Larissa): sincronamente dentro do service, ou por algum mecanismo assíncrono.

Bruno levantou dois problemas do disparo síncrono (`[09:04]`):

1. A transação de mudança de status já é pesada. Acrescentar uma chamada HTTP dentro dela faz com
   que um cliente lento trave a mudança de status de outros pedidos.
2. Se o cliente estiver fora do ar, não existe resposta razoável: dar rollback na mudança de status
   por causa de uma notificação externa não é aceitável.

Diego reforçou que o problema real é de atomicidade entre "mudou o status" e "o evento existe", e
não de transporte (`[09:06]`).

## Decisão

Adotar o **padrão Outbox sobre o MySQL já existente**.

Na mesma transação SQL que atualiza a order e insere em `orderStatusHistory`, o sistema também
insere uma linha em uma nova tabela `webhook_outbox` contendo o evento. Um processo separado lê essa
tabela e executa as chamadas HTTP (ver [ADR-002](ADR-002-worker-separado-em-polling.md)).

Consequência direta da escolha, nas palavras de Diego em `[09:06]`: se a transação principal
commitou, o evento foi registrado; se ela deu rollback, o evento some junto. Bruno complementa em
`[09:40]`: se a inserção na outbox falhar, a transação inteira sofre rollback, porque não pode
existir o caso de o status mudar e o evento não sair.

Detalhes de modelagem fechados na reunião:

| Item | Valor | Origem |
| --- | --- | --- |
| Estados da linha na outbox | pendente, processando, falhou, entregue | `[09:08]` Diego |
| Índices | campo de status e `created_at` | `[09:08]` Diego |
| Chave primária | UUID, seguindo o padrão do projeto | `[09:51]` Larissa |
| Conteúdo do evento | snapshot renderizado na inserção | `[09:52]` Larissa, ver [ADR-007](ADR-007-snapshot-do-payload-na-insercao.md) |
| Momento do filtro por status assinado | na inserção; se nenhum endpoint do customer assina aquele status, a linha não é inserida | `[09:34]` Bruno, concordado por Diego |

O padrão de índices segue o que `prisma/schema.prisma` já faz no modelo `Order`, que declara índice
em `status` e em `createdAt`.

## Alternativas Consideradas

### 1. Disparo HTTP síncrono dentro de `changeStatus`

Chamar o endpoint do cliente diretamente no service de orders, no momento da transição.

**Descartada** em `[09:04]` por Bruno e confirmada como "fora de questão" por Diego em `[09:06]`.
Motivos: acopla a latência da transação de pedidos à disponibilidade de um sistema de terceiro, e
não oferece resposta possível para a falha do cliente, já que dar rollback na mudança de status não
é uma opção de negócio.

### 2. Redis Streams ou fila externa equivalente

Publicar o evento em um broker dedicado no momento da transição.

**Descartada** em `[09:07]`. Larissa observa que exigiria subir mais infraestrutura e Diego é
explícito: "a gente é um time pequeno, subir Redis Cluster pra isso é overengineering". A alternativa
também reintroduz o problema de atomicidade, porque a publicação no broker não participa da
transação do MySQL, e portanto pode commitar sem o evento ou emitir o evento sem o commit.

### 3. Trigger de banco disparando a notificação

Discutida no contexto do worker e descartada por limitação do MySQL. Registrada na
[ADR-002](ADR-002-worker-separado-em-polling.md).

## Consequências

### Positivas

- **Atomicidade garantida pelo próprio banco.** Não existe estado em que o status mudou e o evento
  não foi registrado, nem o inverso (`[09:06]` Diego).
- **Nenhuma infraestrutura nova.** A feature usa o MySQL que já está em produção, o que sustenta a
  estimativa de 3 sprints dada por Larissa em `[09:46]`.
- **Fila auditável e consultável por SQL.** A outbox é uma tabela, então o histórico de eventos
  pendentes e processados é inspecionável com as mesmas ferramentas de operação já usadas.
- **Desacopla o tempo de resposta do cliente da transação de pedidos.** A chamada HTTP sai do
  caminho crítico de `changeStatus`.

### Negativas

- **A transação de `changeStatus` ganha uma escrita a mais.** Cada transição que interessa a pelo
  menos um endpoint passa a fazer um `INSERT` adicional dentro da transação. O filtro na inserção
  (`[09:34]` Bruno) limita o impacto aos status efetivamente assinados, mas não o elimina.
- **A entrega deixa de ser imediata.** O evento só sai quando o worker o lê, o que introduz a
  latência de polling tratada na [ADR-002](ADR-002-worker-separado-em-polling.md).
- **A tabela cresce indefinidamente dentro do escopo desta feature.** Diego cita arquivamento das
  linhas entregues após cerca de 30 dias, mas o coloca explicitamente fora do escopo desta entrega
  (`[09:08]`). Fica como dívida operacional conhecida.
- **Ponto de falha novo dentro da transação de pedidos.** Se a inserção na outbox falhar, a mudança
  de status falha junto. Isso é intencional (`[09:40]` Bruno, `[09:41]` Diego), mas significa que um
  defeito no módulo de webhooks pode impedir transições de pedido.

### Trade-off aceito

Aceita-se **acrescentar uma escrita e um ponto de falha à transação de pedidos, além de perder a
entrega imediata**, em troca de **atomicidade entre a mudança de status e o registro do evento sem
subir infraestrutura nova**. O grupo considerou a consistência mais valiosa que a latência porque o
requisito de latência declarado pelo cliente é frouxo: abaixo de 10 segundos já é "tempo real" para
eles (`[09:02]` Marcos).

## Decisões relacionadas

- [ADR-002: Worker em processo separado, lendo a outbox por polling](ADR-002-worker-separado-em-polling.md)
- [ADR-003: Retry com backoff exponencial e DLQ em tabela separada](ADR-003-retry-com-backoff-e-dlq.md)
- [ADR-006: Reuso dos padrões existentes do projeto](ADR-006-reuso-dos-padroes-existentes.md)
- [ADR-007: Snapshot do payload renderizado na inserção](ADR-007-snapshot-do-payload-na-insercao.md)

## Referências

- `TRANSCRICAO.md`: `[09:03]`, `[09:04]`, `[09:06]`, `[09:07]`, `[09:08]`, `[09:34]`, `[09:40]`,
  `[09:41]`, `[09:48]`
- `src/modules/orders/order.service.ts`: `changeStatus` e a transação onde a inserção acontece
- `prisma/schema.prisma`: convenções de PK UUID, `@@map` e `@@index` seguidas pelas tabelas novas
