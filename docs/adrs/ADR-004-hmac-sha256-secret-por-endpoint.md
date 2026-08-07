# ADR-004: Assinatura HMAC-SHA256 com secret por endpoint e rotação com grace de 24 horas

| Campo | Valor |
| --- | --- |
| **Status** | Aceito |
| **Data de registro** | 07/08/2026 10:55 |
| **Decisão tomada em** | reunião técnica de quinta-feira, 06/08/2026, 09:00 às 09:53 |
| **Proposta e fechada por** | Sofia (Engenheira de Segurança), `[09:20]` a `[09:22]` |
| **Participantes da discussão** | Sofia, Bruno, Diego, Larissa |

## Contexto

Sofia abriu o bloco de segurança com o enunciado do problema em `[09:19]`: a plataforma passa a
expor eventos com dados de pedidos para um endpoint fora da sua infraestrutura. Disso decorrem duas
necessidades do lado do cliente:

1. **Autenticidade**: conseguir validar que a requisição veio realmente da plataforma, e não de um
   terceiro que descobriu a URL do endpoint dele.
2. **Integridade**: conseguir validar que ninguém adulterou o payload no caminho.

O contexto ficou mais concreto com um relato de Diego em `[09:22]`: a plataforma já teve um cliente
que vazou a secret em log de aplicação do próprio cliente. Ou seja, o modelo de ameaça inclui
comprometimento do segredo do lado de fora, sem culpa da plataforma e sem visibilidade sobre quando
aconteceu.

## Decisão

Três decisões acopladas, fechadas por Sofia em `[09:22]`.

### 1. HMAC-SHA256 sobre o corpo do request

A plataforma assina o corpo do request com uma secret compartilhada com o cliente e envia a
assinatura no header `X-Signature`. O cliente recalcula e compara do lado dele (`[09:20]` Sofia).

O algoritmo é **SHA-256**. Justificativa de Sofia em `[09:20]`, respondendo à pergunta de Bruno:
HMAC-SHA256 é o padrão de mercado e todo cliente sério tem biblioteca disponível para isso.

### 2. Secret única por endpoint de webhook

Cada endpoint cadastrado tem sua própria secret. **Não existe secret global da plataforma**
(`[09:21]` Sofia). A justificativa dita foi direta: "se vaza uma, vaza tudo".

A secret é gerada pela plataforma e devolvida na resposta da criação do webhook (`[09:31]` Marcos).
A tabela de configuração armazena url, secret, `customer_id` e estado ativo (`[09:21]` Bruno e
Sofia).

### 3. Rotação com grace period de 24 horas

O cliente pode pedir uma nova secret pela API. Ao rotacionar, **a secret antiga continua válida em
paralelo por 24 horas** e depois expira (`[09:21]` Sofia). O objetivo declarado é dar tempo para o
cliente migrar os sistemas dele sem janela de indisponibilidade.

Consequência de implementação: durante a janela de 24 horas o endpoint tem duas secrets ativas, e a
assinatura enviada usa a nova, cabendo ao cliente aceitar qualquer uma das duas até concluir a
migração.

### Complementos de transporte

Duas exigências de Sofia que acompanham esta decisão, mas que ela própria classificou como não sendo
decisões arquitetônicas separadas:

| Item | Regra | Classificação dada na reunião |
| --- | --- | --- |
| HTTPS obrigatório | URL cadastrada com `http` é recusada com erro de validação | "nem é decisão arquitetural, é só uma validação no schema Zod" (`[09:23]` Sofia) |
| Limite de payload | 64 KB, com erro se ultrapassar | "não vejo como decisão arquitetural separada, é só requisito não funcional" (`[09:24]` Larissa) |

Ambos ficam registrados como requisitos não funcionais no PRD e como regra no FDD, não como ADR
próprio.

### Headers de entrega

O conjunto final de headers só fechou no fim da reunião (`[09:44]` e `[09:45]`), e não em `[09:20]`,
quando apenas `X-Signature` havia sido mencionado:

| Header | Conteúdo | Origem |
| --- | --- | --- |
| `X-Signature` | HMAC-SHA256 do corpo | `[09:20]` Sofia, `[09:44]` Diego |
| `X-Event-Id` | UUID do evento, ver [ADR-005](ADR-005-at-least-once-com-x-event-id.md) | `[09:44]` Diego |
| `X-Timestamp` | timestamp do envio, permite ao cliente detectar replay attack | `[09:44]` Diego |
| `X-Webhook-Id` | id do cadastro que originou o envio | `[09:44]` Sofia, aceito `[09:45]` Diego |
| `Content-Type` | `application/json` | `[09:44]` Diego |

## Alternativas Consideradas

### 1. Secret global da plataforma, compartilhada entre todos os clientes

Uma única secret usada para assinar todos os envios.

**Descartada** por Sofia em `[09:21]` com o argumento do raio de explosão: "se vaza uma, vaza tudo".
Com o relato de Diego em `[09:22]` sobre vazamento real em log de cliente, a alternativa implicaria
que um erro operacional de um único cliente comprometeria a autenticidade de todos os envios da
plataforma, e a rotação exigiria coordenação simultânea com toda a base.

### 2. Rotação sem grace period

Trocar a secret e invalidar a anterior imediatamente.

Não foi proposta explicitamente como alternativa, mas é o que a decisão de `[09:21]` afasta ao
definir a janela de 24 horas. O motivo dito por Sofia é operacional: sem a janela, toda rotação gera
indisponibilidade de verificação do lado do cliente entre a troca na plataforma e o deploy do lado
dele.

### 3. Confiar apenas no TLS para autenticidade

Considerar que a URL ser HTTPS já basta.

Afastada pela própria formulação do problema em `[09:19]`: o TLS garante que o canal não foi
adulterado, mas não prova ao cliente que quem chamou foi a plataforma. Sofia trata HTTPS e assinatura
como camadas distintas, exigindo as duas (`[09:20]` e `[09:23]`).

## Consequências

### Positivas

- **Raio de explosão limitado a um cliente.** O vazamento de uma secret compromete apenas o endpoint
  correspondente.
- **Recuperação sem intervenção da plataforma.** O cliente que suspeita de vazamento rotaciona pela
  API, sem abrir chamado e sem janela de indisponibilidade, graças ao grace de 24 horas.
- **Barreira de entrada baixa para o cliente.** HMAC-SHA256 tem biblioteca pronta em qualquer stack
  relevante (`[09:20]` Sofia), o que sustenta o prazo comercial de fim de novembro (`[09:45]` Marcos).
- **Defesa contra replay disponível ao cliente.** O `X-Timestamp` permite ao cliente rejeitar
  requisições antigas se quiser (`[09:44]` Diego).

### Negativas

- **A plataforma passa a armazenar segredos por endpoint.** Cada linha da tabela de configuração
  guarda material criptográfico, o que amplia o impacto de um comprometimento do banco e cria
  requisito de tratamento cuidadoso em backup e em log.
- **Risco de vazamento em log dentro da própria plataforma.** O logger em `src/shared/logger/index.ts`
  redige `authorization`, `cookie`, `password`, `passwordHash`, `token` e `accessToken`, mas
  **nenhum caminho cobre a secret do webhook**. É necessário estender a lista de campos redigidos.
  Isso é ponto de integração, não decisão nova, mas é a lacuna mais provável de virar incidente,
  dado o precedente de `[09:22]`.
- **A secret só é exibida na criação.** Como ela é gerada pela plataforma e devolvida na resposta do
  `POST` (`[09:31]` Marcos), o cliente que a perder precisa rotacionar. Isso é o comportamento
  correto, mas gera atrito de suporte.
- **Complexidade de verificação durante o grace.** Por 24 horas o sistema mantém duas secrets válidas
  por endpoint, o que exige modelagem de secret anterior com data de expiração e uma rotina de
  expiração.
- **A verificação é opcional do lado do cliente.** A plataforma assina, mas não tem como garantir que
  o cliente confere a assinatura. O valor de segurança depende de adoção do outro lado, o que Marcos
  se comprometeu a documentar no portal do desenvolvedor (`[09:40]`).
- **Custo de revisão no cronograma.** Sofia reservou no mínimo dois dias úteis para revisar
  especificamente HMAC e geração de secret antes do deploy (`[09:46]`).

### Trade-off aceito

Aceita-se **guardar material criptográfico por endpoint, com a complexidade de rotação e duas secrets
simultâneas durante 24 horas**, em troca de **limitar o raio de explosão de um vazamento a um único
cliente e permitir recuperação autônoma**. O grupo escolheu isso sobre a simplicidade de uma secret
global justamente porque o cenário de vazamento já ocorreu na prática (`[09:22]` Diego).

## Decisões relacionadas

- [ADR-005: Garantia at-least-once com `X-Event-Id`](ADR-005-at-least-once-com-x-event-id.md)
- [ADR-003: Retry com backoff exponencial e DLQ em tabela separada](ADR-003-retry-com-backoff-e-dlq.md)
- [ADR-006: Reuso dos padrões existentes do projeto](ADR-006-reuso-dos-padroes-existentes.md)

## Referências

- `TRANSCRICAO.md`: `[09:19]`, `[09:20]`, `[09:21]`, `[09:22]`, `[09:23]`, `[09:24]`, `[09:31]`,
  `[09:40]`, `[09:44]`, `[09:45]`, `[09:46]`, `[09:48]`
- `src/shared/logger/index.ts`: lista de campos redigidos pelo Pino, a ser estendida com a secret
- `src/middlewares/validate.middleware.ts`: ponto onde a validação Zod de HTTPS é aplicada
- `prisma/schema.prisma`: convenções seguidas pela tabela de configuração de webhook
