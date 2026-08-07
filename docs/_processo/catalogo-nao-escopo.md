# Catálogo do que NÃO entra

> Artefato da Fase 0 e o mais importante do pacote. O enunciado avisa: "Identificar o que NÃO entra
> é tão importante quanto identificar o que entra."
>
> **Como usar:** este arquivo vai colado no prompt de geração de todos os documentos.
> Nada daqui pode aparecer como requisito, decisão ou capacidade da feature.
> Os itens da seção 1 devem aparecer **apenas** na seção "Fora de escopo" do PRD e na
> "Escopo e exclusões" do FDD, sempre identificados como descartados ou adiados.

---

## 1. Descartado ou adiado, não pode virar requisito

| ID | Item | Situação | Motivo dito na reunião | Origem |
| --- | --- | --- | --- | --- |
| FORA-01 | Alerta por e-mail ao cliente quando o webhook dele falha | **Adiado** para a próxima fase | "Email tá fora de escopo dessa fase. Talvez próxima fase, depois que a gente medir o impacto" | `[09:37]` Marcos pergunta, `[09:37]` Larissa nega, `[09:38]` Marcos anota como futuro |
| FORA-02 | Dashboard ou painel visual para o cliente acompanhar seus webhooks | **Descartado** desta entrega | "Não, agora não. Só endpoints. Painel é projeto separado do time de frontend" | `[09:39]` Marcos pergunta, `[09:40]` Larissa nega |
| FORA-03 | Rate limiting de saída (evitar bombardear o cliente com muitas chamadas) | **Em aberto**, observar e decidir depois | "A gente observa e implementa se virar problema. Mas vale registrar como ponto em aberto" | `[09:38]` Diego levanta, `[09:39]` Larissa registra |
| FORA-04 | Arquivamento das linhas já entregues da outbox (após ~30 dias) | **Fora do escopo desta feature** | Dito explicitamente por Diego ao descrever a limpeza da tabela | `[09:08]` Diego |
| FORA-05 | Endurecer as permissões do CRUD de configuração de webhook | **Adiado** | "Por enquanto sim [qualquer role autenticada]. Mais pra frente a gente pode endurecer" | `[09:37]` Sofia |
| FORA-06 | Múltiplos workers em paralelo / escala horizontal do worker | **Futuro** | "Isso é problema do futuro, não agora" | `[09:13]` Diego |
| FORA-07 | Webhooks de entrada (cliente enviando para a plataforma) | **Fora de escopo por definição** | "Só saindo da gente pra eles. Eles querem receber, não mandar" | `[09:02]` Sofia pergunta, `[09:02]` Marcos responde |

---

## 2. Alternativas técnicas descartadas

Estas **não são funcionalidades**, são caminhos rejeitados. Lugar correto: seção "Alternativas
consideradas" do RFC e seção "Alternativas Consideradas" dos ADRs. Nunca como proposta ativa.

| ID | Alternativa | Motivo do descarte | Origem |
| --- | --- | --- | --- |
| ALT-01 | Disparo HTTP síncrono dentro do `changeStatus` | A transação já é pesada; um cliente lento travaria mudanças de status de outros pedidos, e não há como dar rollback se o cliente estiver fora do ar | `[09:04]` Bruno, `[09:06]` Diego |
| ALT-02 | Redis Streams ou fila externa equivalente | Exigiria subir mais infraestrutura para um time pequeno. Classificado como overengineering | `[09:07]` Larissa e Diego |
| ALT-03 | Trigger de banco para notificar o worker, em vez de polling | MySQL não tem LISTEN/NOTIFY como o Postgres. Trigger só executa SQL e não notifica processo externo. Improvisar (escrever em arquivo, bater em endpoint) ficaria esquisito | `[09:09]` Bruno propõe, `[09:09]` Diego descarta |
| ALT-04 | Retry indefinido com backoff | Evento ficaria pendurado para sempre se o cliente sumisse | `[09:15]` Diego |
| ALT-05 | 3 tentativas em vez de 5 | Retentaria três vezes em 30 minutos e mataria o evento cedo demais. Já houve cliente com 2 horas de indisponibilidade em manutenção planejada | `[09:16]` Bruno propõe, `[09:16]` Diego descarta |
| ALT-06 | Marcar o evento como `failed` na própria outbox, sem tabela de DLQ | Tabela separada mantém limpa a leitura da outbox e serve de evidência para debug e reprocessamento | `[09:17]` Larissa levanta, `[09:18]` Diego decide |
| ALT-07 | Secret global da plataforma, compartilhada entre todos os clientes | "Senão se vaza uma, vaza tudo" | `[09:21]` Sofia |
| ALT-08 | Garantia exactly-once | Exigiria coordenação dos dois lados e ficaria muito mais complexo | `[09:25]` Diego |
| ALT-09 | Worker rodando dentro do mesmo processo da API | Se a API reinicia, perde o worker | `[09:11]` Diego |
| ALT-10 | Worker compartilhando a mesma instância de `PrismaClient` da API | `PrismaClient` é por processo. Mesmo banco e mesma `DATABASE_URL`, mas instância nova | `[09:29]` Diego pergunta, `[09:30]` Bruno responde |
| ALT-11 | Renderizar o payload no momento do envio, guardando só o `order_id` na outbox | Se o pedido mudar depois, o evento não refletiria o estado de quando o status mudou | `[09:51]` Bruno levanta, `[09:52]` Larissa decide |
| ALT-12 | PK auto incremental na outbox | O padrão do resto do projeto é UUID | `[09:51]` Diego pergunta, `[09:51]` Larissa responde |

---

## 3. Limitações assumidas conscientemente

Não são requisitos nem defeitos. Devem aparecer como limitação conhecida, não como promessa.

| ID | Limitação | Origem |
| --- | --- | --- |
| LIM-01 | Não há garantia de ordering global entre pedidos. A ordem é garantida apenas por `order_id` e apenas enquanto houver um único worker | `[09:12]` Diego, `[09:13]` Larissa |
| LIM-02 | A latência mínima é de 2 segundos no pior caso, por consequência do polling. Aceito explicitamente | `[09:10]` Larissa |
| LIM-03 | A deduplicação é responsabilidade do cliente. Sofia registrou a ressalva de que isso joga responsabilidade para o outro lado, e a decisão foi mantida assim mesmo | `[09:25]` Sofia, `[09:25]` Diego |
| LIM-04 | Um evento pode ficar até aproximadamente 15 horas entre a primeira falha e a última tentativa | `[09:17]` Diego, aceito por `[09:17]` Marcos |

---

## 4. Itens rebaixados de propósito

Mencionados na reunião mas **explicitamente classificados como não sendo decisão arquitetural**.
Não devem virar ADR. Lugar correto: requisito não funcional no PRD e detalhe no FDD.

| ID | Item | Classificação dada na reunião | Origem |
| --- | --- | --- | --- |
| BAIXO-01 | Exigência de HTTPS na URL do webhook | "Isso na verdade nem é decisão arquitetural, é só uma validação no schema Zod" | `[09:23]` Sofia |
| BAIXO-02 | Limite de 64 KB no payload | "Anotado, mas não vejo como decisão arquitetural separada, é só requisito não funcional" | `[09:24]` Larissa |

---

## 5. Ruído (não documentar)

Conversa lateral sem impacto: atraso do Diego na entrada `[09:05]`, saídas de Marcos e Sofia
`[09:50]`, despedidas `[09:49]` a `[09:53]`, e a menção de Larissa a marcar uma sessão de revisão do
design doc `[09:50]`.
