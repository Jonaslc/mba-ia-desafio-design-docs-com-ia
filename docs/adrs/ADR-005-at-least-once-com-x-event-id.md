# ADR-005: Garantia de entrega at-least-once, com deduplicação pelo cliente via `X-Event-Id`

| Campo | Valor |
| --- | --- |
| **Status** | Aceito |
| **Data de registro** | 07/08/2026 10:55 |
| **Decisão tomada em** | reunião técnica de quinta-feira, 06/08/2026, 09:00 às 09:53 |
| **Proposta por** | Diego (Engenheiro Sênior, Plataforma), `[09:24]` e `[09:25]` |
| **Fechada por** | Larissa (Tech Lead), `[09:26]` |
| **Participantes da discussão** | Diego, Bruno, Sofia, Marcos, Larissa |

## Contexto

A política de retry definida na [ADR-003](ADR-003-retry-com-backoff-e-dlq.md) cria uma classe de
duplicata inevitável: se o cliente processa o request mas a resposta se perde, ou se o cliente
demora mais que o timeout de 10 segundos (`[09:42]` Diego) e responde depois, o worker interpreta
como falha e reenvia o mesmo evento.

Diego trouxe o ponto explicitamente em `[09:24]`: a plataforma vai garantir at-least-once, então pode
acontecer de o cliente receber o mesmo evento duas vezes, e ele precisa estar preparado para isso.
Bruno fez a pergunta prática em `[09:25]`: como o cliente distingue uma reentrega de um evento novo.

## Decisão

### 1. Garantia de entrega at-least-once

A plataforma garante que cada evento é entregue **pelo menos uma vez**. Não há garantia de entrega
exatamente uma vez.

### 2. Identificador único por evento no header `X-Event-Id`

Cada evento carrega um UUID gerado **no momento da inserção na outbox**, e não no momento do envio
(`[09:25]` Diego). Por isso todas as tentativas de entrega do mesmo evento, inclusive um replay a
partir da DLQ, carregam o mesmo `X-Event-Id`. O identificador vai no header e também no corpo, como
campo `event_id` do payload (`[09:43]` Diego).

O UUID como identificador segue a convenção do projeto. Larissa confirmou a escolha para a outbox em
`[09:51]` com a frase "UUID, segue o padrão do resto do projeto, tudo é uuid". A conferência em
`prisma/schema.prisma` sustenta a decisão com uma ressalva: os seis modelos de domínio (`User`,
`Customer`, `Product`, `Order`, `OrderItem` e `OrderStatusHistory`) usam
`String @id @default(uuid()) @db.Char(36)`, mas `OrderNumberSequence` usa `Int @id`, por ser uma
tabela singleton de contador. A convenção vale para entidades, que é o caso do evento da outbox.

### 3. Deduplicação é responsabilidade do cliente

O cliente que recebe o mesmo `event_id` duas vezes deve descartar a repetição do lado dele
(`[09:25]` Diego). A plataforma não mantém estado de "este cliente já confirmou este evento" além do
próprio status da linha na outbox.

Marcos assumiu em `[09:26]` documentar essa exigência de forma destacada no portal do desenvolvedor,
e reforçou em `[09:40]` que a documentação de integração via API é o canal, já que não haverá painel.

## Alternativas Consideradas

### 1. Garantia exactly-once

Assegurar que o cliente receba cada evento exatamente uma vez.

**Descartada** por Diego em `[09:25]` por custo de coordenação: exigiria protocolo dos dois lados,
com confirmação e controle de estado compartilhado, e ficaria muito mais complexo. Diego apoiou o
descarte em precedente de mercado, citando Stripe e GitHub como sistemas que operam em at-least-once,
e estimou que at-least-once com `event_id` resolve 99% dos casos.

Vale registrar que exactly-once real também é inatingível sobre HTTP sem cooperação do receptor: sem
uma confirmação idempotente do lado do cliente, a perda da resposta é indistinguível da perda do
request.

### 2. Deduplicação do lado da plataforma

Manter registro de entregas confirmadas e suprimir reenvios.

Não foi proposta como alternativa formal, mas é o que a decisão de `[09:25]` afasta. O problema é que
a plataforma não consegue distinguir "o cliente processou e a resposta se perdeu" de "o cliente não
processou". Só o receptor tem essa informação, o que é exatamente o argumento de Diego ao dizer que
exactly-once exigiria coordenação dos dois lados.

### 3. Gerar o `event_id` no momento do envio

Não discutida como alternativa, mas afastada pela formulação de Diego em `[09:25]`, que amarra a
geração do UUID à entrada na outbox. Gerar no envio produziria um identificador diferente por
tentativa, o que anularia completamente a utilidade do header para deduplicação.

## Consequências

### Positivas

- **Nenhuma perda de evento por falha transitória.** O sistema pode retentar livremente, o que é o
  que torna a política de 5 tentativas da [ADR-003](ADR-003-retry-com-backoff-e-dlq.md) viável.
- **Contrato simples e familiar.** O cliente recebe um identificador estável e aplica a mesma
  estratégia que já usa com Stripe ou GitHub, referências citadas por Diego em `[09:25]`.
- **Sem estado adicional na plataforma.** Não é necessário controle de confirmação por cliente, o que
  mantém a modelagem restrita às tabelas já previstas.
- **Rastreabilidade ponta a ponta.** O mesmo `event_id` aparece na outbox, nos logs do worker, no
  header enviado, no histórico de entregas de `GET /webhooks/:id/deliveries` (`[09:34]` Marcos) e na
  DLQ, o que dá uma chave de correlação única para investigar um caso do início ao fim.
- **Replay da DLQ é seguro por construção.** Como o replay reenvia o mesmo `event_id`, o cliente que
  já processou o evento simplesmente descarta a repetição.

### Negativas

- **Responsabilidade transferida ao cliente.** Sofia registrou a ressalva em `[09:25]`: "isso joga
  responsabilidade pro cliente". A decisão foi mantida assim mesmo. Cliente que não implementar
  deduplicação vai processar eventos repetidos, com efeitos que podem ser graves no sistema dele
  (baixa duplicada, notificação duplicada ao consumidor final).
- **A qualidade da integração deixa de ser controlável pela plataforma.** O sucesso da feature passa
  a depender de documentação lida e seguida, motivo pelo qual o compromisso de Marcos em `[09:26]` e
  `[09:40]` é parte da decisão, e não um detalhe de comunicação.
- **A duplicata não é observável do lado da plataforma.** Um reenvio bem-sucedido é indistinguível de
  uma primeira entrega bem-sucedida nas métricas, então não há como medir quantas duplicatas os
  clientes efetivamente recebem.
- **Duplicata combinada com ausência de ordering global.** A [ADR-002](ADR-002-worker-separado-em-polling.md)
  já registra que não há garantia de ordering global. Um cliente pode receber uma reentrega de uma
  transição antiga depois de já ter recebido a seguinte, e precisa tolerar isso.

### Trade-off aceito

Aceita-se **transferir a deduplicação ao cliente, com o risco de integrações que não a implementem**,
em troca de **um protocolo simples, sem estado de coordenação e alinhado ao padrão de mercado**. O
grupo aceitou a ressalva de Sofia por avaliação explícita de custo-benefício de Diego em `[09:25]`,
com a mitigação de documentação assumida por Marcos em `[09:26]`.

## Decisões relacionadas

- [ADR-001: Padrão Outbox no MySQL](ADR-001-outbox-no-mysql.md)
- [ADR-002: Worker em processo separado, lendo a outbox por polling](ADR-002-worker-separado-em-polling.md)
- [ADR-003: Retry com backoff exponencial e DLQ em tabela separada](ADR-003-retry-com-backoff-e-dlq.md)
- [ADR-004: Assinatura HMAC-SHA256 com secret por endpoint](ADR-004-hmac-sha256-secret-por-endpoint.md)
- [ADR-007: Snapshot do payload renderizado na inserção](ADR-007-snapshot-do-payload-na-insercao.md)

## Referências

- `TRANSCRICAO.md`: `[09:24]`, `[09:25]`, `[09:26]`, `[09:34]`, `[09:40]`, `[09:42]`, `[09:43]`,
  `[09:44]`, `[09:48]`, `[09:51]`
- `prisma/schema.prisma`: convenção de PK UUID seguida pelo `event_id`
