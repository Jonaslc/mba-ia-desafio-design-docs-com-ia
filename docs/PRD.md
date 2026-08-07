# PRD: Sistema de Webhooks de Notificação de Pedidos

| Campo | Valor |
| --- | --- |
| **Produto** | Order Management System |
| **Feature** | Sistema de Webhooks de Notificação de Pedidos |
| **Versão** | 1.0 |
| **Data** | 07/08/2026 |
| **Responsável** | Jonas Luersen Costa |
| **Origem** | reunião técnica de quinta-feira, 06/08/2026, 09:00 às 09:53, registrada em `TRANSCRICAO.md` |
| **Documentos relacionados** | [RFC](RFC.md), [FDD](FDD.md), [ADRs](adrs/README.md), [Tracker](TRACKER.md) |

> **Como ler este documento.** O PRD responde "por que e o quê", em nível de produto e negócio. A
> proposta técnica e as alternativas descartadas estão no [RFC](RFC.md), cada decisão fechada tem seu
> [ADR](adrs/README.md), e o detalhamento de implementação fica no [FDD](FDD.md).
>
> **Rastreabilidade.** Todo item deste documento tem âncora `[hh:mm] Nome` na transcrição da reunião
> ou caminho de arquivo real do repositório. Onde este PRD **deriva** algo que a reunião não fechou,
> a derivação vem sinalizada em bloco de citação.

---

## Resumo

Três clientes B2B do Order Management System pediram formalmente para ser notificados quando o status
dos pedidos deles mudar (`[09:00]` Marcos). Hoje eles descobrem isso consultando `GET /orders`
repetidamente, uma integração que Marcos descreve como lenta e cara para o cliente (`[09:00]`).

Esta feature entrega um sistema de notificação **outbound** por HTTP: quando um pedido muda de
status, a plataforma envia um `POST` assinado para o endpoint que o cliente cadastrou. O cliente
configura seus endpoints por API, escolhe quais status quer receber, verifica a autenticidade de cada
requisição por assinatura HMAC-SHA256 e consulta o histórico das próprias entregas. Entregas que
falham são retentadas automaticamente por aproximadamente 15 horas e, se esgotarem as tentativas,
ficam persistidas para reprocessamento manual por um administrador.

O fluxo é apenas de saída. A plataforma envia para o cliente e não recebe eventos dele
(`[09:02]` Sofia pergunta, `[09:02]` Marcos responde).

---

## Contexto e problema

### Público-alvo

- **Clientes B2B integrados por API**, hoje representados por Atlas Comercial, MaxDistribuição e
  Nova Cargo, que fizeram o pedido formal (`[09:00]` Marcos).
- **Time de plataforma**, que passa a operar um processo novo e a responder por entregas acumuladas
  na fila de erro (`[09:11]` Diego).
- **Usuários operadores do OMS**, que administram os cadastros de webhook pela API autenticada
  (`[09:32]` Larissa).

### Cenários de uso chave

1. O cliente cadastra um endpoint HTTPS informando quais status de pedido quer receber, guarda a
   secret devolvida na criação e passa a receber notificações assinadas (`[09:31]` Marcos,
   `[09:33]` Bruno).
2. Um pedido do cliente muda de `PENDING` para `CONFIRMED`. Em segundos o endpoint dele recebe um
   `POST` com o evento, sem precisar consultar nada (`[09:00]`, `[09:02]` Marcos).
3. O endpoint do cliente fica fora do ar durante uma manutenção planejada de duas horas, cenário que
   já ocorreu na plataforma. Ao voltar, ele recebe os eventos retidos, porque a política de retry
   cobre uma janela maior que essa (`[09:16]` Diego).
4. O cliente suspeita que a secret dele vazou em log da aplicação, situação que também já aconteceu.
   Ele aciona a rotação pela API e tem 24 horas para migrar sem perder nenhuma entrega
   (`[09:21]`, `[09:22]` Sofia e Diego).
5. Um evento esgota as cinco tentativas. O time de plataforma investiga a causa e, resolvido o
   problema, um usuário `ADMIN` reprocessa o evento manualmente (`[09:18]`, `[09:35]` Diego).

### Onde a feature será implantada

**Sistema existente.** A feature entra no Order Management System já em produção, uma aplicação
Node.js com TypeScript, Express, MySQL via Prisma e módulos de autenticação, usuários, clientes,
produtos e pedidos. A aplicação não tem hoje nenhum mecanismo de notificação externa, evento ou fila.

A implantação acrescenta **um segundo processo** ao ambiente, com o mesmo banco e a mesma stack, e
**nenhuma infraestrutura nova** (`[09:07]`, `[09:11]` Diego). O código novo segue o padrão de módulos
que a codebase já usa, espelhando `src/modules/customers/` (`[09:27]` Bruno).

### Problemas priorizados

| # | Problema | Impacto | Prioridade | Origem |
| --- | --- | --- | --- | --- |
| P-01 | O cliente só descobre mudanças de status fazendo polling em `GET /orders` | integração lenta e cara para o cliente, e carga de leitura repetida na API sem que nada tenha mudado | alta | `[09:00]` Marcos |
| P-02 | A ausência da feature é risco comercial concreto | a Atlas sinalizou que pode migrar para o concorrente se a entrega não sair até o fim do trimestre | alta | `[09:00]` Marcos |
| P-03 | A transação de mudança de status não comporta chamada externa | a transação já atualiza a order, grava histórico e movimenta estoque; acrescentar um HTTP call faria um cliente lento travar mudanças de status de outros pedidos | alta | `[09:04]` Bruno |
| P-04 | O cliente não tem como provar que a requisição veio da plataforma | dados de pedido trafegam para fora da infraestrutura, sem mecanismo de verificação de origem ou de integridade | alta | `[09:19]` Sofia |

---

## Objetivos e métricas

| # | Objetivo | Métrica | Meta | Origem |
| --- | --- | --- | --- | --- |
| OBJ-01 | Notificar o cliente em tempo próximo ao real, eliminando o polling | tempo entre o commit da mudança de status e o `POST` no endpoint do cliente, no caminho feliz | abaixo de 10 segundos, que é o limite que o cliente declarou como aceitável | `[09:02]` Marcos |
| OBJ-02 | Atender os três clientes que pediram a feature | clientes B2B com pelo menos um endpoint ativo recebendo eventos | Atlas Comercial, MaxDistribuição e Nova Cargo | `[09:00]` Marcos |
| OBJ-03 | Não perder evento por indisponibilidade temporária do cliente | janela coberta pela política de retry entre a primeira falha e a última tentativa | 5 tentativas cobrindo aproximadamente 15 horas | `[09:15]`, `[09:17]` Diego |
| OBJ-04 | Permitir que o cliente comprove origem e integridade de cada requisição | proporção de entregas enviadas com assinatura HMAC-SHA256 válida | 100 por cento, nenhum corpo sai sem assinatura | `[09:19]`, `[09:20]` Sofia |
| OBJ-05 | Entregar dentro do prazo comercial acordado | prazo de conclusão, incluindo a revisão de segurança | 3 sprints, com entrega até o fim de novembro | `[09:45]` Marcos, `[09:47]` Larissa |
| OBJ-06 | Não aumentar a superfície de falha da transação de pedidos | chamadas de rede dentro de `changeStatus` | zero, a única escrita acrescentada é local ao MySQL | `[09:04]` Bruno, `[09:06]` Diego |

---

## Escopo

### Incluso

- Cadastro, listagem, edição e remoção de endpoints de webhook por API (`[09:31]` Marcos,
  `[09:33]` Bruno).
- Seleção, por endpoint, de quais status de pedido geram notificação (`[09:33]` Bruno e Marcos).
- Geração da secret pela plataforma na criação e rotação com período de convivência de 24 horas
  (`[09:31]` Marcos, `[09:21]` Sofia).
- Entrega HTTP assinada com HMAC-SHA256 e headers de identificação do evento
  (`[09:20]` Sofia, `[09:44]` Diego e Sofia).
- Retry automático com backoff exponencial e fila de erro persistida (`[09:15]` a `[09:18]` Diego).
- Reprocessamento manual da fila de erro por usuário com role `ADMIN` (`[09:35]` Diego,
  `[09:36]` Larissa).
- Consulta ao histórico das últimas 100 entregas de um endpoint (`[09:34]` Marcos).
- Registro do evento na mesma transação que muda o status do pedido, garantindo que não exista status
  alterado sem evento correspondente (`[09:06]` Diego, `[09:40]` Bruno).

### Fora de escopo

Todos os itens abaixo foram **descartados ou adiados na própria reunião**. Nenhum deles é
funcionalidade prevista para esta entrega.

| Item | Situação | Motivo registrado na reunião | Origem |
| --- | --- | --- | --- |
| Alerta por e-mail ao cliente quando o webhook dele falha | adiado para a próxima fase | "talvez próxima fase, depois que a gente medir o impacto" | `[09:37]` Larissa |
| Dashboard ou painel visual para o cliente acompanhar entregas | descartado desta entrega | "só endpoints, painel é projeto separado do time de frontend" | `[09:40]` Larissa |
| Rate limiting de saída por cliente | em aberto, sem decisão | "a gente observa e implementa se virar problema" | `[09:39]` Larissa |
| Arquivamento das linhas já entregues | fora do escopo desta feature | dito por Diego ao descrever a limpeza da tabela | `[09:08]` Diego |
| Endurecimento das permissões do CRUD de configuração | adiado | "por enquanto sim, mais pra frente a gente pode endurecer" | `[09:37]` Sofia |
| Múltiplos workers em paralelo | futuro | "isso é problema do futuro, não agora" | `[09:13]` Diego |
| Webhooks de entrada, do cliente para a plataforma | fora de escopo por definição | "só saindo da gente pra eles, eles querem receber, não mandar" | `[09:02]` Marcos |

---

## Requisitos funcionais

> **Derivação deste documento.** A reunião não atribuiu prioridade a requisito nenhum. As prioridades
> abaixo seguem a ordem de construção que Larissa deu ao estimar as sprints em `[09:46]`: modelagem e
> worker primeiro, CRUD e histórico depois. Prioridade alta significa que a feature não funciona sem
> o item; média significa que a entrega principal funciona sem ele.

### PRD-FR-01 Notificar o cliente quando o status de um pedido dele mudar

O sistema envia uma requisição HTTP para o endpoint cadastrado pelo cliente sempre que um pedido
daquele cliente muda de status (`[09:00]` Marcos).

**Fluxo principal**

- Um usuário operador muda o status de um pedido pela API.
- Na mesma transação que atualiza o pedido, o sistema registra o evento a ser notificado
  (`[09:06]` Diego).
- O processo de entrega envia o evento para o endpoint do cliente e registra o resultado.
- O cliente responde `2xx` e o evento é dado como entregue (`[09:15]` Diego).

**Fluxos alternativos e exceções**

- Nenhum endpoint do cliente assina aquele status: nada é registrado e nada é enviado
  (`[09:34]` Bruno).
- O cliente não responde `2xx`: entra no fluxo de retry de PRD-FR-08.
- A transação de mudança de status sofre rollback: o evento some junto, porque foi gravado dentro
  dela (`[09:06]` Diego).

**Erros previstos**

- Falha no registro do evento derruba a mudança de status do pedido, consequência intencional da
  atomicidade (`[09:40]` Bruno, `[09:41]` Diego).

**Prioridade:** alta

---

### PRD-FR-02 Cadastrar endpoint de webhook com secret gerada pela plataforma

O cliente cadastra a URL que vai receber as notificações e recebe de volta a secret usada para
assinar as entregas (`[09:31]` Marcos).

**Fluxo principal**

- O usuário envia a URL do endpoint, o cliente ao qual ele pertence e a lista de status de interesse.
- O sistema gera uma secret exclusiva daquele endpoint (`[09:21]` Sofia).
- O sistema devolve o cadastro criado com a secret em texto claro, uma única vez (`[09:31]` Marcos).

**Fluxos alternativos e exceções**

- O `customer_id` é informado no corpo ou no caminho da requisição, e não deduzido do token, porque o
  token é do usuário operador do sistema e não do cliente B2B (`[09:32]` Bruno, `[09:32]` Larissa).
- Qualquer role autenticada pode cadastrar nesta entrega (`[09:37]` Sofia).

**Erros previstos**

- `WEBHOOK_INVALID_URL` quando a URL não usa HTTPS (`[09:23]` Sofia).

**Prioridade:** alta

---

### PRD-FR-03 Escolher quais status de pedido cada endpoint recebe

Cada endpoint declara os status que quer ouvir, e recebe apenas eventos dessas transições
(`[09:33]` Bruno e Marcos).

**Fluxo principal**

- O usuário informa a lista de status de interesse no cadastro ou na edição do endpoint.
- Quando um pedido muda de status, o sistema seleciona os endpoints daquele cliente que assinam
  aquele status.
- O evento é registrado apenas para os endpoints selecionados (`[09:34]` Bruno).

**Fluxos alternativos e exceções**

- Nenhum endpoint assina o status: o evento não chega a ser criado, o filtro é aplicado no registro e
  não no envio (`[09:34]` Bruno, concordado por Diego no mesmo minuto).
- O cliente tem vários endpoints assinando o mesmo status: cada um recebe o próprio evento
  (`[09:44]` Sofia).

**Erros previstos**

- Status informado fora da máquina de estados do pedido, validado contra o conjunto de status já
  existente em `src/modules/orders/order.status.ts`.

**Prioridade:** alta

---

### PRD-FR-04 Listar, editar e remover os webhooks de um cliente

O usuário consulta os endpoints cadastrados de um cliente, altera a configuração de um deles e remove
os que não quer mais (`[09:33]` Bruno).

**Fluxo principal**

- O usuário lista os endpoints de um cliente e recebe URL, status assinados e estado de ativação.
- O usuário altera a URL ou a lista de status de um endpoint.
- O usuário remove um endpoint que não deve mais receber eventos.

**Fluxos alternativos e exceções**

- A secret **não** é devolvida na listagem, só na criação e na rotação (`[09:31]` Marcos).
- Um endpoint pode ser mantido cadastrado e inativo, em vez de removido, já que o cadastro guarda
  estado de ativação (`[09:21]` Bruno e Sofia).

**Erros previstos**

- `WEBHOOK_NOT_FOUND` quando o identificador não existe (`[09:28]` Bruno).
- `WEBHOOK_INVALID_URL` quando a edição tenta gravar uma URL que não é HTTPS (`[09:23]` Sofia).

**Prioridade:** média

---

### PRD-FR-05 Rotacionar a secret de um endpoint com convivência de 24 horas

O cliente troca a secret de um endpoint sem interromper as entregas, porque a anterior continua
válida por 24 horas (`[09:21]` Sofia).

**Fluxo principal**

- O usuário aciona a rotação da secret de um endpoint.
- O sistema gera a nova secret, devolve na resposta e mantém a anterior válida em paralelo.
- Passadas 24 horas, a secret antiga expira e apenas a nova permanece (`[09:22]` Sofia).

**Fluxos alternativos e exceções**

- Durante a janela de convivência, o cliente pode validar a assinatura com qualquer uma das duas
  secrets, o que dá tempo de migrar a configuração dele (`[09:21]` Sofia).

**Erros previstos**

- `WEBHOOK_NOT_FOUND` para identificador inexistente.
- `WEBHOOK_ENDPOINT_INACTIVE` na tentativa de rotacionar secret de endpoint inativo (`[09:21]` Bruno).

**Prioridade:** média

---

### PRD-FR-06 Assinar e identificar cada entrega

Toda requisição enviada ao cliente carrega assinatura e identificação, para que ele consiga verificar
origem, integridade e duplicidade (`[09:19]`, `[09:20]` Sofia).

**Fluxo principal**

- O sistema calcula HMAC-SHA256 sobre o corpo do evento, com a secret daquele endpoint
  (`[09:20]` Sofia).
- O envio leva a assinatura, o identificador único do evento, o horário do envio e o identificador do
  cadastro de webhook (`[09:44]` Diego e Sofia, `[09:45]` Diego).
- O cliente recalcula a assinatura com a secret dele e compara.

**Fluxos alternativos e exceções**

- O identificador do evento é o mesmo em todas as tentativas do mesmo evento, inclusive no
  reprocessamento manual, e é o que permite ao cliente descartar duplicata (`[09:25]` Diego).
- O horário do envio permite ao cliente detectar tentativa de repetição maliciosa da requisição
  (`[09:44]` Diego).
- Durante a convivência de secrets de PRD-FR-05, a entrega carrega as duas assinaturas.

**Erros previstos**

- `WEBHOOK_SECRET_REQUIRED` quando o endpoint não tem secret utilizável no momento do envio. Nenhum
  corpo sai da plataforma sem assinatura (`[09:19]` Sofia).

**Prioridade:** alta

---

### PRD-FR-07 Recusar endpoint que não seja HTTPS

O cadastro e a edição só aceitam URL com HTTPS, porque o evento carrega dados de pedido para fora da
infraestrutura (`[09:23]` Sofia).

**Fluxo principal**

- O usuário envia a URL do endpoint.
- O sistema valida o protocolo e recusa o que não for HTTPS.

**Fluxos alternativos e exceções**

- A regra vale igualmente na criação e na edição, para que não exista caminho de escape por atualização.

**Erros previstos**

- `WEBHOOK_INVALID_URL` (`[09:23]` Sofia, `[09:28]` Bruno).

**Prioridade:** alta

---

### PRD-FR-08 Retentar automaticamente entregas que falharem

Entrega que não recebe `2xx` é retentada com espera crescente, até cinco tentativas
(`[09:15]`, `[09:17]` Diego).

**Fluxo principal**

- A entrega falha e o sistema registra a tentativa com o motivo.
- O sistema agenda a próxima tentativa respeitando as esperas de 1 minuto, 5 minutos, 30 minutos,
  2 horas e 12 horas (`[09:17]` Diego).
- Qualquer tentativa que receba `2xx` encerra o ciclo e marca o evento como entregue.

**Fluxos alternativos e exceções**

- O cliente demora mais de 10 segundos para responder: o envio é abortado e conta como falha
  (`[09:42]` Diego).
- Esgotadas as cinco tentativas, o evento segue para PRD-FR-09.
- A janela total entre a primeira falha e a última tentativa é de aproximadamente 15 horas, o que
  cobre indisponibilidades prolongadas como a manutenção de duas horas já observada em cliente
  (`[09:16]`, `[09:17]` Diego).

**Erros previstos**

- `WEBHOOK_DELIVERY_TIMEOUT` quando o cliente não responde em 10 segundos (`[09:42]` Diego).
- `WEBHOOK_MAX_RETRIES_EXCEEDED` quando a quinta tentativa falha (`[09:17]` Diego).

**Prioridade:** alta

---

### PRD-FR-09 Persistir em fila de erro o evento que esgotar as tentativas

Depois da quinta falha, o evento é preservado em uma fila de erro separada, com o payload, o motivo da
falha e o horário (`[09:18]` Diego).

**Fluxo principal**

- A quinta tentativa falha.
- O sistema copia o evento para a fila de erro, guardando payload, motivo e horário.
- O evento sai do fluxo automático de entrega.

**Fluxos alternativos e exceções**

- A fila de erro fica em armazenamento separado do fluxo normal, para manter limpa a leitura dos
  eventos pendentes e servir de evidência para diagnóstico (`[09:18]` Diego).
- Nesta entrega não há aviso automático de acúmulo, porque o e-mail foi adiado (`[09:37]` Larissa) e o
  painel visual foi descartado (`[09:40]` Larissa). O acompanhamento é por métrica interna do time.

**Erros previstos**

- Não se aplica. Este requisito é o tratamento terminal da falha de entrega.

**Prioridade:** alta

---

### PRD-FR-10 Reprocessar manualmente um evento da fila de erro

Um usuário com role `ADMIN` reenvia um evento que esgotou as tentativas, depois que a causa da falha
foi resolvida (`[09:35]` Diego, `[09:36]` Larissa).

**Fluxo principal**

- O administrador identifica o evento na fila de erro.
- O administrador aciona o reprocessamento pelo endpoint administrativo.
- O evento volta a ser pendente e o ciclo de entrega recomeça (`[09:18]` Diego).
- O sistema registra em log quem executou a operação, para auditoria (`[09:36]` Sofia).

**Fluxos alternativos e exceções**

- Usuário sem a role `ADMIN` tem a operação recusada, reusando o controle de autorização já existente
  em `src/middlewares/auth.middleware.ts` (`[09:36]` Larissa).
- O evento reprocessado mantém o mesmo identificador de evento, então o cliente que já o tiver
  processado consegue descartá-lo como duplicata (`[09:25]` Diego).

**Erros previstos**

- `WEBHOOK_DEAD_LETTER_NOT_FOUND` para identificador inexistente na fila de erro (`[09:35]` Diego).

**Prioridade:** média

---

### PRD-FR-11 Consultar o histórico de entregas de um endpoint

O cliente consulta as últimas 100 entregas de um endpoint, com resultado, payload enviado, resposta
recebida e tempo de resposta (`[09:34]` Marcos).

**Fluxo principal**

- O usuário consulta o histórico de um endpoint cadastrado.
- O sistema devolve no máximo os 100 registros mais recentes, do mais novo para o mais antigo.

**Fluxos alternativos e exceções**

- É por esse histórico que o cliente enxerga o próprio estado de integração, já que não haverá painel
  visual nesta entrega (`[09:40]` Larissa e Marcos).

**Erros previstos**

- `WEBHOOK_NOT_FOUND` quando o endpoint não existe (`[09:28]` Bruno).

**Prioridade:** média

---

### PRD-FR-12 Recusar evento cujo payload ultrapasse 64 KB

Evento com corpo acima de 64 KB é recusado com erro, em vez de enviado (`[09:23]` Sofia,
`[09:24]` Diego e Larissa).

**Fluxo principal**

- O sistema renderiza o corpo do evento no momento do registro.
- O sistema compara o tamanho com o teto de 64 KB.
- Acima do teto, o registro é recusado com erro.

**Fluxos alternativos e exceções**

- O corpo do evento não inclui os itens do pedido justamente para não inflar. O cliente que precisar
  do detalhe consulta o pedido depois (`[09:43]` Diego, `[09:44]` Bruno). Com esse formato, Diego
  avaliou que nenhum evento chegará perto do teto (`[09:24]`).
- Como o registro acontece dentro da transação de mudança de status, o estouro do teto derruba a
  transição do pedido, e não apenas a notificação (`[09:40]` Bruno).

**Erros previstos**

- `WEBHOOK_PAYLOAD_TOO_LARGE` (`[09:24]` Diego e Larissa).

**Prioridade:** média

---

## Requisitos não funcionais

> **Adaptação do modelo do curso.** O esqueleto de PRD do curso pede metas padrão de performance e
> disponibilidade, com valores sugeridos de p95 abaixo de 150 ms e 99.9 por cento de uptime. Esses
> números não foram ditos na reunião e não entram aqui: o critério deste desafio é que nada exista sem
> origem rastreável. Onde a reunião não definiu meta, o item registra a ausência em vez de inventar
> um número.

### Performance

- Latência aceita pelo cliente para a notificação: abaixo de 10 segundos (`[09:02]` Marcos).
- Intervalo de verificação de eventos pendentes: 2 segundos (`[09:09]` Diego).
- Latência mínima decorrente desse intervalo, no pior caso: 2 segundos, aceita explicitamente por
  Larissa (`[09:10]`).
- Tempo máximo de espera por resposta do cliente em cada tentativa: 10 segundos (`[09:42]` Diego).

### Disponibilidade

- A reunião **não definiu meta de disponibilidade** para a feature nem para o Order Management System.
  Nenhum número é assumido aqui.
- O que a reunião fechou é o comportamento sob indisponibilidade: se a transação de mudança de status
  commitou, o evento está registrado e será entregue quando o processo de entrega estiver disponível
  (`[09:06]` Diego). Um pedido de mudança de status nunca depende da disponibilidade do cliente
  (`[09:04]` Bruno).
- Indisponibilidade do cliente é tolerada por aproximadamente 15 horas antes de o evento sair do
  fluxo automático (`[09:17]` Diego).

### Confiabilidade e integridade de dados

- Não existe status alterado sem evento correspondente registrado, porque o registro roda dentro da
  mesma transação (`[09:06]` Diego, `[09:40]` Bruno).
- A garantia de entrega é **at-least-once**. O cliente pode receber o mesmo evento mais de uma vez e é
  responsável pela deduplicação, usando o identificador do evento (`[09:24]`, `[09:25]` Diego,
  fechado por Larissa em `[09:26]`).
- O corpo entregue é o retrato do pedido no instante da transição, mesmo que a entrega ocorra horas
  depois (`[09:52]` Larissa).
- Número de tentativas: 5, com progressão de 1 minuto, 5 minutos, 30 minutos, 2 horas e 12 horas
  (`[09:15]`, `[09:17]` Diego).
- **Limitação assumida:** não há garantia de ordem global entre pedidos diferentes. A ordem é
  garantida por pedido e apenas enquanto houver um único processo de entrega
  (`[09:12]` Diego, `[09:13]` Larissa). Marcos registrou que os clientes nunca pediram ordem global
  (`[09:14]`).

### Segurança e autorização

- Toda entrega é assinada com HMAC-SHA256 sobre o corpo da requisição (`[09:20]` Sofia).
- A secret é exclusiva por endpoint, e não global da plataforma: "se vaza uma, vaza tudo"
  (`[09:21]` Sofia).
- A secret é rotacionável, com a anterior válida por 24 horas em paralelo (`[09:21]`, `[09:22]` Sofia).
- Transporte obrigatoriamente HTTPS (`[09:23]` Sofia).
- O reprocessamento da fila de erro exige role `ADMIN` e registra quem executou (`[09:36]` Sofia e
  Larissa).
- O CRUD de configuração aceita qualquer role autenticada nesta entrega, por decisão explícita e
  temporária (`[09:37]` Sofia).
- O identificador do cliente não vem do token de autenticação, porque o token é do usuário operador
  do sistema (`[09:32]` Bruno, `[09:32]` Larissa).

### Observabilidade

- Logs estruturados pelo logger Pino já configurado em `src/shared/logger/index.ts`, sem introduzir
  ferramenta nova (`[09:30]` Larissa).
- Correlação do ciclo de vida de um evento pelo identificador do evento, presente em todas as
  tentativas (`[09:25]` Diego).
- Acompanhamento do volume de eventos na fila de erro, já que não haverá aviso automático nesta fase
  (`[09:37]`, `[09:40]` Larissa).
- Nenhuma secret e nenhuma assinatura podem aparecer em log, dado que já houve cliente que vazou
  secret exatamente por log de aplicação (`[09:22]` Diego).

### Compatibilidade

- Nenhum endpoint existente da API muda de contrato. A feature apenas acrescenta rotas.
- Nenhuma infraestrutura nova entra no ambiente: mesmo banco MySQL, mesma stack, mais um processo
  Node (`[09:07]`, `[09:11]` Diego).
- O corpo do evento carrega o tipo de evento, o que permite acrescentar tipos novos depois sem
  quebrar quem já consome (`[09:43]` Diego).

### Compliance e auditoria

- Toda operação de reprocessamento da fila de erro é registrada com o autor, para auditoria
  (`[09:36]` Sofia).
- O histórico de entregas guarda payload enviado, resposta recebida e tempo de resposta, o que permite
  reconstituir o que foi entregue a cada cliente (`[09:34]` Marcos).
- A reunião não levantou exigência regulatória externa. Nenhuma é assumida aqui.

### Acessibilidade

- Não se aplica. A feature não tem interface de usuário: o painel visual foi descartado desta entrega
  e o cliente interage apenas por API (`[09:40]` Larissa e Marcos).

---

## Arquitetura e abordagem

Esta seção resume a abordagem em nível de produto. A proposta técnica completa, com as alternativas
descartadas, está no [RFC](RFC.md), e o detalhamento de implementação está no [FDD](FDD.md).

### Abordagem

Padrão **Outbox** sobre o MySQL que a aplicação já usa. A transação que muda o status do pedido
registra também o evento a ser notificado, e um processo separado faz as chamadas HTTP fora do
caminho crítico (`[09:06]`, `[09:09]` Diego, fechado por Larissa em `[09:08]` e `[09:10]`).

### Componentes

- **API existente**, que passa a registrar o evento dentro da transação de `changeStatus` e a expor os
  endpoints de configuração (`[09:41]` Bruno).
- **Processo de entrega em execução separada**, com entry-point próprio, que lê os eventos pendentes a
  cada 2 segundos e executa os envios (`[09:11]` Diego e Larissa).
- **Quatro tabelas novas no MySQL**: configuração dos endpoints, eventos a entregar, histórico de
  tentativas e fila de erro (`[09:08]`, `[09:18]` Diego, `[09:21]` Bruno, `[09:34]` Marcos).
- **Módulo `src/modules/webhooks/`**, na mesma estrutura de arquivos dos módulos existentes
  (`[09:27]` Bruno).

### Integrações

- Endpoints HTTPS dos clientes B2B, chamados com `POST` assinado (`[09:20]`, `[09:23]` Sofia).
- Portal do desenvolvedor, onde Marcos documentará a exigência de deduplicação e o modo de integração
  por API (`[09:26]`, `[09:40]` Marcos).

---

## Decisões e trade-offs

As seis decisões abaixo são as que moldam o produto. Cada uma tem o ADR correspondente com contexto
completo e alternativas descartadas.

### Decisão: registrar o evento na mesma transação da mudança de status

- **Justificativa:** se a transação commitou, o evento existe; se sofreu rollback, o evento some
  junto, e não há inconsistência possível entre "o pedido mudou" e "o cliente foi avisado"
  (`[09:06]` Diego).
- **Trade-off:** a mudança de status passa a poder falhar por causa do módulo de webhooks, o que antes
  não acontecia. Bruno e Diego aceitaram explicitamente a consequência em `[09:40]` e `[09:41]`.
- Ver [ADR-001](adrs/ADR-001-outbox-no-mysql.md).

### Decisão: entrega por processo separado, verificando eventos a cada 2 segundos

- **Justificativa:** se a API reinicia, perde o processo de entrega junto (`[09:11]` Diego). O
  intervalo de 2 segundos cabe com folga no teto de 10 segundos aceito pelo cliente (`[09:10]`
  Larissa).
- **Trade-off:** acrescenta 2 segundos de latência no pior caso e um processo a mais para implantar e
  monitorar. Larissa aceitou o custo em `[09:10]`.
- Ver [ADR-002](adrs/ADR-002-worker-separado-em-polling.md).

### Decisão: 5 tentativas com backoff exponencial e fila de erro persistida

- **Justificativa:** 3 tentativas matariam o evento em cerca de 30 minutos, insuficiente diante do
  cliente que já ficou 2 horas fora do ar em manutenção planejada. Retry sem teto deixaria o evento
  pendurado para sempre se o cliente sumisse (`[09:15]`, `[09:16]` Diego).
- **Trade-off:** um evento pode levar até aproximadamente 15 horas entre a primeira falha e a última
  tentativa, e depois disso só volta por ação manual (`[09:17]` Diego, aceito por Marcos no mesmo
  minuto).
- Ver [ADR-003](adrs/ADR-003-retry-com-backoff-e-dlq.md).

### Decisão: HMAC-SHA256 com secret por endpoint e rotação com convivência de 24 horas

- **Justificativa:** o cliente precisa provar que a requisição veio da plataforma e que ninguém
  adulterou o corpo (`[09:19]` Sofia). Secret por endpoint limita o estrago de um vazamento a um único
  cliente (`[09:21]` Sofia).
- **Trade-off:** mais secrets para gerenciar e rotacionar do que uma única chave de plataforma, e a
  convivência de 24 horas obriga a validar duas assinaturas durante a janela.
- Ver [ADR-004](adrs/ADR-004-hmac-sha256-secret-por-endpoint.md).

### Decisão: entrega at-least-once, com deduplicação pelo cliente

- **Justificativa:** exactly-once exigiria coordenação dos dois lados e ficaria muito mais complexo.
  At-least-once com identificador de evento resolve a grande maioria dos casos e é o que Stripe e
  GitHub fazem (`[09:25]` Diego).
- **Trade-off:** transfere responsabilidade para o cliente. Sofia registrou a ressalva em `[09:25]` e
  a decisão foi mantida, com Marcos assumindo documentar a exigência no portal (`[09:26]`).
- Ver [ADR-005](adrs/ADR-005-at-least-once-com-x-event-id.md).

### Decisão: reusar os padrões que a codebase já tem

- **Justificativa:** manter a feature indistinguível do resto do sistema, sem padrão novo para o time
  aprender (`[09:30]` Larissa). O módulo espelha `src/modules/customers/`, os erros estendem o
  `AppError` existente e o tratamento centralizado de erros absorve os códigos novos sem alteração.
- **Trade-off:** abre mão de escolhas potencialmente melhores em isolamento para preservar coerência
  do conjunto, e amarra a feature às limitações dos padrões atuais.
- Ver [ADR-006](adrs/ADR-006-reuso-dos-padroes-existentes.md).

### Decisão: gravar o corpo do evento no momento do registro

- **Justificativa:** se o pedido mudar depois, o evento ainda reflete o estado de quando o status
  mudou (`[09:52]` Larissa, concordado por Diego e Bruno no mesmo minuto).
- **Trade-off:** cada linha de evento fica maior, com o corpo repetido em vez de apenas o
  identificador do pedido.
- Ver [ADR-007](adrs/ADR-007-snapshot-do-payload-na-insercao.md).

---

## Dependências

### Organizacional: revisão de segurança antes do deploy

Sofia reservou no mínimo dois dias úteis para revisar o código de segurança antes da subida, com foco
em HMAC e geração de secret (`[09:46]`). A revisão está dentro da estimativa de 3 sprints e é
bloqueante para o deploy (`[09:47]` Larissa).

### Organizacional: documentação no portal do desenvolvedor

Marcos assumiu documentar duas coisas no portal: a necessidade de o cliente deduplicar pelo
identificador do evento (`[09:26]`) e como integrar por API, já que não haverá painel visual
(`[09:40]`). Sem isso, o contrato at-least-once fica sem contraparte do lado do cliente.

### Organizacional: sessão de revisão do design antes de codar

Larissa vai abrir o documento de design e marcar uma sessão com Bruno e Diego para revisar antes de a
implementação começar (`[09:50]`).

### Técnica: endpoint HTTPS disponível do lado do cliente

O cliente precisa expor um endpoint acessível por HTTPS para receber as notificações. URL sem HTTPS é
recusada no cadastro (`[09:23]` Sofia).

### Técnica: implantação de um segundo processo

O ambiente precisa comportar um processo adicional, com o mesmo banco e a mesma configuração de
conexão da API, executando de forma contínua e independente do ciclo de reinício dela
(`[09:11]` Diego, `[09:30]` Bruno).

### Técnica: nenhuma infraestrutura nova

A solução foi desenhada para não exigir broker, cache ou serviço externo. Larissa e Diego descartaram
Redis Streams em `[09:07]` justamente pelo custo de operação para um time pequeno, o que remove
qualquer dependência de provisionamento.

---

## Riscos e mitigação

> **Derivação deste documento.** Probabilidade e impacto são classificações editoriais deste PRD, não
> falas da reunião. Os fatos que as sustentam estão ancorados em cada item, e os planos de contingência
> usam apenas mecanismos que a reunião fechou.

### RISCO-01. O cliente não implementa deduplicação e processa o mesmo evento mais de uma vez

- **Probabilidade:** média
- **Impacto:** alto para o cliente, com efeito colateral no processo dele, por exemplo faturar o
  mesmo pedido duas vezes. A ressalva foi levantada por Sofia em `[09:25]`.
- **Mitigação:**
  - identificador estável do evento em todas as tentativas, inclusive no reprocessamento manual
    (`[09:25]` Diego)
  - documentação destacada no portal do desenvolvedor, assumida por Marcos (`[09:26]`)
- **Plano de contingência:** o histórico das últimas 100 entregas (`[09:34]` Marcos) permite
  reconstituir exatamente o que foi enviado e quando, para conciliar com o cliente afetado.

### RISCO-02. Vazamento da secret de um cliente

- **Probabilidade:** média. Não é hipótese: já houve cliente que vazou a secret em log da aplicação
  dele (`[09:22]` Diego).
- **Impacto:** alto. Quem tem a secret consegue forjar requisições que o cliente aceitará como
  legítimas.
- **Mitigação:**
  - secret exclusiva por endpoint, o que limita o alcance de um vazamento a um cliente
    (`[09:21]` Sofia)
  - rotação disponível pela API, sem intervenção do time de plataforma (`[09:21]` Sofia)
  - nenhuma secret e nenhuma assinatura em log, dado o histórico de `[09:22]`
- **Plano de contingência:** rotacionar imediatamente a secret do endpoint afetado. A convivência de
  24 horas mantém o cliente funcionando durante a troca (`[09:21]`, `[09:22]` Sofia).

### RISCO-03. A entrega não sai até o fim de novembro e a Atlas migra para o concorrente

- **Probabilidade:** média. A estimativa de 3 sprints inclui a revisão de segurança e não tem folga
  declarada (`[09:47]` Larissa).
- **Impacto:** alto, comercial. Marcos registrou o risco de perder a Atlas se a entrega não sair até o
  fim do trimestre (`[09:00]`).
- **Mitigação:**
  - escopo sem infraestrutura nova, o que remove tempo de provisionamento (`[09:07]` Diego)
  - reuso dos padrões existentes, o que reduz decisão de desenho durante a implementação
    (`[09:30]` Larissa)
  - itens de menor prioridade já identificados e descartados nesta fase, como e-mail e painel
    (`[09:37]`, `[09:40]` Larissa)
- **Plano de contingência:** priorizar na ordem que Larissa deu ao estimar em `[09:46]`, entregando
  primeiro a modelagem, o processo de entrega e o retry, e deixando o histórico de entregas e o
  reprocessamento manual para o fim.

### RISCO-04. Uma falha no módulo de webhooks bloqueia mudanças de status de pedidos

- **Probabilidade:** baixa. A escrita acrescentada é local ao MySQL, sem chamada de rede
  (`[09:06]` Diego).
- **Impacto:** alto. É a operação central do Order Management System que para, e não apenas a
  notificação.
- **Mitigação:**
  - o evento só é registrado quando algum endpoint do cliente assina aquele status, o que reduz a
    frequência da escrita (`[09:34]` Bruno)
  - testes ponta a ponta da integração no service de pedidos, previstos na estimativa de Larissa
    (`[09:46]`)
- **Plano de contingência:** desativar os endpoints de webhook do cliente afetado, usando o estado de
  ativação do cadastro (`[09:21]` Bruno e Sofia). Sem endpoint ativo assinando o status, nenhum evento
  é registrado e a transação volta ao comportamento atual (`[09:34]` Bruno).

### RISCO-05. Eventos acumulados na fila de erro passam despercebidos

- **Probabilidade:** média. Nesta fase não existe aviso automático: o e-mail foi adiado (`[09:37]`
  Larissa) e o painel visual foi descartado (`[09:40]` Larissa).
- **Impacto:** médio. O cliente deixa de receber eventos e ninguém percebe até ele reclamar.
- **Mitigação:**
  - acompanhamento do volume da fila de erro pelo time de plataforma
  - histórico de entregas disponível ao cliente por API (`[09:34]` Marcos)
- **Plano de contingência:** reprocessamento manual dos eventos acumulados pelo endpoint
  administrativo, restrito a `ADMIN` (`[09:35]` Diego, `[09:36]` Larissa).

### RISCO-06. Uma segunda instância do processo de entrega quebra a ordem por pedido

- **Probabilidade:** média. A garantia depende de uma escolha operacional que o código não impõe.
- **Impacto:** médio. O cliente pode receber transições de um mesmo pedido fora de ordem. Marcos
  registrou que os clientes nunca pediram ordem global (`[09:14]`), o que limita o alcance do
  problema.
- **Mitigação:**
  - operação com instância única, condição sob a qual a ordem por pedido é garantida
    (`[09:12]` Diego)
  - limitação declarada abertamente em vez de tratada como promessa (`[09:13]` Larissa)
- **Plano de contingência:** voltar à instância única. As soluções de escala citadas por Diego,
  particionamento por pedido ou lock pessimista, ficaram classificadas como problema do futuro
  (`[09:13]`).

---

## Critérios de aceitação

Checklist de produto. Os critérios técnicos correspondentes, com códigos de erro, status HTTP e
verificações de banco, estão na seção 9 do [FDD](FDD.md).

- Um cliente consegue cadastrar um endpoint HTTPS por API e recebe a secret na resposta da criação
  (`[09:31]` Marcos).
- Um cadastro com URL que não seja HTTPS é recusado com erro (`[09:23]` Sofia).
- Uma mudança de status de pedido gera notificação apenas para os endpoints do cliente que assinam
  aquele status (`[09:34]` Bruno).
- No caminho feliz, o endpoint do cliente recebe a notificação em menos de 10 segundos a partir do
  commit da mudança de status (`[09:02]` Marcos, `[09:09]` Diego).
- Toda requisição recebida pelo cliente carrega assinatura HMAC-SHA256 verificável com a secret do
  endpoint, mais o identificador do evento, o horário do envio e o identificador do cadastro
  (`[09:20]` Sofia, `[09:44]` Diego).
- Após a rotação, as entregas continuam verificáveis com a secret anterior por 24 horas, e depois
  disso apenas com a nova (`[09:21]`, `[09:22]` Sofia).
- Um endpoint indisponível provoca 5 tentativas nos intervalos de 1 minuto, 5 minutos, 30 minutos,
  2 horas e 12 horas, e o evento é entregue se o cliente voltar dentro dessa janela (`[09:17]` Diego).
- Um cliente que não responde em 10 segundos tem a tentativa abortada e registrada como falha
  (`[09:42]` Diego).
- Esgotadas as 5 tentativas, o evento aparece na fila de erro com payload, motivo e horário
  (`[09:18]` Diego).
- Um usuário `ADMIN` reprocessa um evento da fila de erro e o cliente o recebe com o mesmo
  identificador de evento da entrega original (`[09:25]`, `[09:35]` Diego).
- Um usuário sem a role `ADMIN` tem o reprocessamento recusado (`[09:36]` Sofia e Larissa).
- O histórico devolve no máximo as 100 entregas mais recentes, com resultado, payload, resposta e
  tempo de resposta (`[09:34]` Marcos).
- Um evento entregue horas depois carrega o estado do pedido no instante da transição, mesmo que o
  pedido tenha mudado no intervalo (`[09:52]` Larissa).
- A mudança de status de um pedido cujo cliente não tem nenhum endpoint cadastrado continua
  funcionando exatamente como hoje.
- Nenhuma secret e nenhuma assinatura aparecem em log (`[09:22]` Diego).
- A revisão de segurança conduzida por Sofia foi concluída antes do deploy (`[09:46]`).

---

## Testes e validação

### Tipos de teste obrigatórios

- **Testes unitários** das regras críticas: cálculo da assinatura HMAC-SHA256 (`[09:20]` Sofia),
  progressão do backoff e limite de 5 tentativas (`[09:17]` Diego), seleção dos endpoints que assinam
  um status (`[09:34]` Bruno) e validação do teto de 64 KB (`[09:24]` Diego e Larissa).
- **Testes de integração** dos endpoints de configuração, rotação, histórico e reprocessamento, no
  padrão já usado em `tests/orders.test.ts` e `tests/auth.test.ts`, com `vitest` e `supertest` sobre a
  aplicação real e os helpers de `tests/helpers/factories.ts`.
- **Testes ponta a ponta** da integração no service de pedidos, cobrindo a mudança de status, o
  registro do evento dentro da transação e a entrega. Larissa incluiu explicitamente esse item na
  estimativa: "integração no order.service e testes ponta a ponta é mais meio [sprint]" (`[09:46]`).
- **Teste de rollback**: forçar falha no registro do evento e verificar que a mudança de status não
  persiste, que é o invariante fechado por Bruno em `[09:40]`.
- **Teste de autorização**: reprocessamento da fila de erro recusado para role diferente de `ADMIN`,
  exercitando o `requireRole` existente em `src/middlewares/auth.middleware.ts` (`[09:36]` Larissa).
- **Revisão de segurança**, conduzida por Sofia, com no mínimo dois dias úteis reservados e foco em
  HMAC e geração de secret (`[09:46]`).
- **Teste de não regressão**: as suítes existentes em `tests/orders.test.ts` e `tests/auth.test.ts`
  precisam continuar passando sem alteração, o que comprova que a extensão de `changeStatus` não mudou
  o comportamento atual.

### Estratégia de validação

- Revisão do documento de design com Bruno e Diego antes do início da implementação, conforme
  encaminhamento de Larissa em `[09:50]`.
- Validação da assinatura pelo lado do consumidor: recalcular o HMAC de forma independente, com a
  secret devolvida no cadastro, e comparar com o header recebido (`[09:20]` Sofia).
- Validação do ciclo de falha com endpoint controlado que devolve erro e depois volta a responder,
  confirmando que o evento é entregue dentro da janela de aproximadamente 15 horas (`[09:17]` Diego).
- Revisão de segurança de Sofia como porta de entrada do deploy, bloqueante e no fim das 3 sprints
  (`[09:46]` Sofia, `[09:47]` Larissa).

> A reunião não definiu teste de carga nem meta de throughput. Nenhum é assumido aqui. O ponto mais
> próximo é a preocupação de Diego com volume de saída em `[09:38]`, que ficou registrada como questão
> em aberto no [RFC](RFC.md) e não como requisito.

---

## Documentos relacionados

- [RFC](RFC.md): proposta técnica, alternativas consideradas e questões em aberto
- [FDD](FDD.md): contratos dos endpoints, matriz de erros `WEBHOOK_*`, fluxos detalhados e integração
  com o código existente
- [ADRs](adrs/README.md): as sete decisões arquiteturais fechadas na reunião
- [Tracker de rastreabilidade](TRACKER.md): origem de cada item deste documento
