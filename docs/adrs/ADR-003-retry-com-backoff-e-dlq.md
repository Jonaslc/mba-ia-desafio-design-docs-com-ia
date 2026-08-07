# ADR-003: Retry com backoff exponencial de 5 tentativas e DLQ em tabela separada

| Campo | Valor |
| --- | --- |
| **Status** | Aceito |
| **Data de registro** | 07/08/2026 10:55 |
| **Decisão tomada em** | reunião técnica de quinta-feira, 06/08/2026, 09:00 às 09:53 |
| **Proposta por** | Diego (Engenheiro Sênior, Plataforma), `[09:15]`, `[09:17]` e `[09:18]` |
| **Fechada por** | Larissa (Tech Lead), `[09:17]` |
| **Participantes da discussão** | Larissa, Bruno, Diego, Marcos |

## Contexto

Com a outbox ([ADR-001](ADR-001-outbox-no-mysql.md)) e o worker
([ADR-002](ADR-002-worker-separado-em-polling.md)) definidos, restava a pergunta que Larissa fez em
`[09:14]`: o que fazer quando o cliente está offline.

O caso não é hipotético. Diego relatou em `[09:16]` um cliente real com indisponibilidade de duas
horas em manutenção planejada. O sistema entrega para endpoints fora da infraestrutura da
plataforma, sobre os quais não há controle de disponibilidade.

Duas subquestões precisavam de resposta: **quantas vezes retentar e em que intervalos**, e **o que
fazer com o evento que esgotou as tentativas**.

## Decisão

### 1. Política de retry

Backoff exponencial, **5 tentativas**, com a progressão fixa proposta por Diego em `[09:17]` e
fechada por Larissa no mesmo minuto:

| Tentativa | Espera antes de tentar | Tempo acumulado desde a primeira falha |
| --- | --- | --- |
| 1 | 1 minuto | 1 minuto |
| 2 | 5 minutos | 6 minutos |
| 3 | 30 minutos | 36 minutos |
| 4 | 2 horas | 2h 36min |
| 5 | 12 horas | aproximadamente 14h 36min |

Diego resumiu a janela total como "quase 15 horas entre primeira falha e última tentativa"
(`[09:17]`). Marcos aceitou o número em `[09:17]`, com o argumento de que um cliente fora do ar por
15 horas já tem um problema próprio mais grave que a notificação perdida.

Uma tentativa também é considerada falha quando estoura o timeout de 10 segundos do request HTTP
(`[09:42]` Diego), e não apenas quando o cliente responde com erro.

### 2. Dead Letter Queue em tabela própria

Após a quinta falha, o evento é considerado falha permanente e movido para uma tabela separada
`webhook_dead_letter`, contendo o payload, o motivo da falha e o timestamp (`[09:18]` Diego).

### 3. Reprocessamento manual via endpoint administrativo

O replay é manual, disparado por `POST /admin/webhooks/dead-letter/:id/replay`, e recoloca o evento
na outbox como pendente (`[09:18]` Diego, `[09:35]` Larissa e Diego).

O endpoint exige role `ADMIN`, reaproveitando o `requireRole` já existente em
`src/middlewares/auth.middleware.ts` (`[09:36]` Sofia e Larissa). Sofia acrescentou a exigência de
registrar em log quem executou o replay, para auditoria (`[09:36]`). O enum `UserRole` em
`prisma/schema.prisma` tem apenas `ADMIN` e `OPERATOR`, o que torna a restrição efetiva sem mudança
de modelo.

## Alternativas Consideradas

### 1. Retry indefinido com backoff

Continuar retentando sem teto, com intervalos crescentes.

**Descartada** por Diego em `[09:15]`: o evento fica pendurado para sempre se o cliente sumiu. Sem um
teto, não existe momento em que o sistema declara a entrega perdida, e a outbox acumula linhas de
endpoints mortos indefinidamente.

### 2. Três tentativas em vez de cinco

Bruno propôs uma política mais agressiva em `[09:16]`.

**Descartada** por Diego no mesmo minuto, com um argumento quantitativo: com 3 tentativas na
progressão discutida, o sistema retentaria três vezes dentro de aproximadamente 30 minutos e mataria
o evento. Isso não cobre o caso real de indisponibilidade de duas horas em manutenção planejada que
Diego citou. Larissa fechou em cinco em `[09:16]`.

### 3. Marcar o evento como `failed` na própria outbox, sem tabela de DLQ

Larissa levantou a alternativa ao abrir o ponto em `[09:17]`.

**Descartada** por Diego em `[09:18]`. Dois motivos: a tabela separada mantém limpa a leitura da
outbox principal, que é consultada a cada 2 segundos pelo worker, e a DLQ serve como evidência
dedicada para debug e reprocessamento. Vale notar que o estado `falhou` continua existindo na outbox
(`[09:08]` Diego), mas para falhas transitórias entre tentativas, não para a falha permanente.

### 4. Alerta por e-mail ao cliente após falhas consecutivas

Marcos perguntou em `[09:37]` se seria possível avisar o cliente por e-mail quando o webhook dele
falhasse.

**Adiado** por Larissa em `[09:37]`: fora do escopo desta fase, possivelmente na próxima, depois de
medir o impacto. Registrado aqui porque é a evolução natural desta decisão, mas **não faz parte desta
entrega**.

## Consequências

### Positivas

- **Tolerância a indisponibilidade longa do cliente.** A janela de aproximadamente 15 horas cobre
  com margem o pior caso conhecido de 2 horas relatado em `[09:16]`.
- **Terminação garantida.** Todo evento tem destino final definido em no máximo 5 tentativas: entregue
  ou na DLQ. Nenhum evento fica em retry perpétuo.
- **Leitura da outbox permanece enxuta.** Eventos permanentemente falhos saem da tabela consultada a
  cada 2 segundos pelo worker.
- **Recuperação sem intervenção em banco.** O replay é uma operação de API autenticada e auditada,
  não um `UPDATE` manual em produção.
- **Trilha de auditoria.** A DLQ guarda payload, motivo e timestamp, e o replay registra quem
  executou (`[09:36]` Sofia).

### Negativas

- **Um evento pode ser entregue até 15 horas depois do fato.** Quando isso acontece, o cliente recebe
  uma notificação de uma transição possivelmente já superada por outras. A decisão de gravar snapshot
  ([ADR-007](ADR-007-snapshot-do-payload-na-insercao.md)) torna esse evento tardio ainda mais
  visivelmente defasado, ainda que correto quanto ao que aconteceu.
- **Recuperação da DLQ depende de alguém perceber.** Não há alerta automático nesta fase: o e-mail de
  aviso foi adiado (`[09:37]`) e o dashboard visual foi descartado (`[09:40]`). Na prática, a DLQ só
  é tratada se alguém olhar a métrica de tamanho da fila ou o cliente reclamar.
- **Retry cego para a causa da falha.** A política não distingue erro transitório (503, timeout) de
  erro permanente (404 no endpoint, URL removida). Um endpoint que não existe mais consome as cinco
  tentativas e as 15 horas antes de ir para a DLQ.
- **Estado adicional na outbox.** Cada linha precisa carregar contador de tentativas e horário do
  próximo agendamento, o que aumenta a escrita por evento falho.
- **Uma tabela a mais para operar.** `webhook_dead_letter` precisa de monitoração de tamanho e de
  política de crescimento próprias.

### Trade-off aceito

Aceita-se **uma janela de entrega de até aproximadamente 15 horas, sem alerta automático e sem
distinção entre falha transitória e permanente**, em troca de **cobrir o caso real de
indisponibilidade prolongada do cliente sem perder eventos e sem retry infinito**. O grupo aceitou
explicitamente o atraso máximo com o argumento de negócio de Marcos em `[09:17]`.

## Decisões relacionadas

- [ADR-001: Padrão Outbox no MySQL](ADR-001-outbox-no-mysql.md)
- [ADR-002: Worker em processo separado, lendo a outbox por polling](ADR-002-worker-separado-em-polling.md)
- [ADR-005: Garantia at-least-once com `X-Event-Id`](ADR-005-at-least-once-com-x-event-id.md)
- [ADR-006: Reuso dos padrões existentes do projeto](ADR-006-reuso-dos-padroes-existentes.md)

## Referências

- `TRANSCRICAO.md`: `[09:08]`, `[09:14]`, `[09:15]`, `[09:16]`, `[09:17]`, `[09:18]`, `[09:35]`,
  `[09:36]`, `[09:37]`, `[09:40]`, `[09:42]`, `[09:48]`
- `src/middlewares/auth.middleware.ts`: `requireRole`, reaproveitado no endpoint de replay
- `prisma/schema.prisma`: enum `UserRole` com `ADMIN` e `OPERATOR`
- `src/shared/logger/index.ts`: Pino, usado no log de auditoria do replay
