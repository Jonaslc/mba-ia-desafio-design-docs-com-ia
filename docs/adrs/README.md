# Architectural Decision Records

Registros das decisões arquiteturais do **Sistema de Webhooks de Notificação de Pedidos**, extraídas
da reunião técnica registrada em `TRANSCRICAO.md`.

Formato: MADR, com as seções Status, Contexto, Decisão, Alternativas Consideradas e Consequências
(positivas e negativas, com trade-off explícito).
Nomenclatura: `ADR-NNN-titulo-em-kebab-case.md`.

Todos os sete estão com status **Aceito** e data de registro **07/08/2026 10:55**. A data é do
registro do documento, feita no dia seguinte à reunião, que ocorreu na quinta-feira 06/08/2026 das
09:00 às 09:53.

## Índice

| ADR | Decisão | Fechada por | Origem |
| --- | --- | --- | --- |
| [ADR-001](ADR-001-outbox-no-mysql.md) | Padrão Outbox no MySQL, na mesma transação de `changeStatus` | Larissa | `[09:06]` a `[09:08]` |
| [ADR-002](ADR-002-worker-separado-em-polling.md) | Worker em processo separado, polling de 2 segundos | Larissa | `[09:09]` a `[09:13]` |
| [ADR-003](ADR-003-retry-com-backoff-e-dlq.md) | Retry com backoff, 5 tentativas, e DLQ em tabela separada | Larissa | `[09:15]` a `[09:18]` |
| [ADR-004](ADR-004-hmac-sha256-secret-por-endpoint.md) | HMAC-SHA256, secret por endpoint, rotação com grace de 24h | Sofia | `[09:20]` a `[09:22]` |
| [ADR-005](ADR-005-at-least-once-com-x-event-id.md) | Entrega at-least-once, com dedup pelo cliente via `X-Event-Id` | Larissa | `[09:24]` a `[09:26]` |
| [ADR-006](ADR-006-reuso-dos-padroes-existentes.md) | Reuso dos padrões existentes do projeto | Larissa | `[09:27]` a `[09:30]` |
| [ADR-007](ADR-007-snapshot-do-payload-na-insercao.md) | Snapshot do payload renderizado na inserção na outbox | Larissa | `[09:51]` a `[09:52]` |

O ADR-006 é o que ancora as decisões no código existente e cita 13 caminhos reais do repositório.

## Relações entre os ADRs

```mermaid
graph TD
    ADR001["ADR-001<br/>Outbox no MySQL"]
    ADR002["ADR-002<br/>Worker em polling"]
    ADR003["ADR-003<br/>Retry e DLQ"]
    ADR004["ADR-004<br/>HMAC por endpoint"]
    ADR005["ADR-005<br/>At-least-once"]
    ADR006["ADR-006<br/>Reuso de padrões"]
    ADR007["ADR-007<br/>Snapshot do payload"]

    ADR001 --> ADR002
    ADR002 --> ADR003
    ADR003 --> ADR005
    ADR004 --> ADR005
    ADR001 --> ADR007
    ADR005 --> ADR007
    ADR004 --> ADR007
    ADR006 -.-> ADR001
    ADR006 -.-> ADR002
    ADR006 -.-> ADR003
    ADR006 -.-> ADR004
```

Linha cheia indica dependência de decisão: a de origem cria o problema que a de destino resolve.
Linha tracejada indica que o ADR-006 fornece os padrões de código aplicados pelos demais.

## O que deliberadamente não virou ADR

Itens discutidos na reunião e classificados pelos próprios participantes como não sendo decisão
arquitetural:

| Item | Classificação dada na reunião |
| --- | --- |
| Exigência de HTTPS na URL do webhook | "nem é decisão arquitetural, é só uma validação no schema Zod", `[09:23]` Sofia |
| Limite de 64 KB no payload | "não vejo como decisão arquitetural separada, é só requisito não funcional", `[09:24]` Larissa |

Ambos aparecem como requisito não funcional no PRD e como regra no FDD.
