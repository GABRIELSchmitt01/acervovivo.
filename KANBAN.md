# Kanban — AcervoVivo

> Quadro atualizado em 11/12/2026 com base nas Issues, README, registros documentais e PRs integrados à branch principal. O status descreve entregas verificadas no repositório; não representa, por si só, validação acadêmica do orientador.

## Escopo e tecnologia

O AcervoVivo é um **aplicativo mobile Flutter/Dart**, com backend FastAPI e banco PostgreSQL compartilhado. O produto contempla catálogo, autenticação por perfil, gestão de livros e leitores, empréstimos, devoluções e histórico pessoal.

A autorização comunicada pelo estudante para usar Flutter está registrada em [docs/registro-de-decisao-flutter-2026-11-13.md](docs/registro-de-decisao-flutter-2026-11-13.md). A arquitetura de API e PostgreSQL foi implementada posteriormente e integrada à branch principal.

## Concluído — decisões e entregas implementadas

- [x] **#1 — Confirmar uso de Flutter:** decisão comunicada pelo estudante em 13/11/2026 e registrada documentalmente.
- [x] **#8 — Prototipação Figma:** tela inicial, nove telas complementares, fluxos de usuário e bibliotecário e componentes-base.
- [x] **#2 — Autenticação e perfis:** login obrigatório e separação de acesso entre leitor e bibliotecário implementados na aplicação integrada.
- [x] **#7 — Arquitetura de dados compartilhados:** Flutter/Dart + API FastAPI + PostgreSQL; endpoint HTTPS configurado no cliente.
- [x] **#10 — Persistência:** PostgreSQL com volume persistente e API executada por Docker Compose.
- [x] **#11 — Livros:** painel do bibliotecário com cadastro, edição e exclusão; catálogo Flutter conectado à API.
- [x] **#12 — Leitores/usuários:** cadastro de leitores pelo painel e autenticação por perfil.
- [x] **#13 — Empréstimos e devoluções:** operações no painel do bibliotecário com regras de disponibilidade e integridade no backend.
- [x] **#14 — Histórico:** histórico pessoal de empréstimos associado ao usuário autenticado.

### Evidências de integração

- [PR #21 — PostgreSQL, API, autenticação e funcionalidades de circulação](https://github.com/GABRIELSchmitt01/acervovivo./pull/21).
- [PR #22 — configurar o aplicativo para usar a API implantada](https://github.com/GABRIELSchmitt01/acervovivo./pull/22).
- [Código Flutter](app_flutter/).
- [Backend](backend/).
- [Guia de implantação](backend/DEPLOY_HOSTINGER.md).

## Em andamento — validações e preparação

- [ ] **#9 — Validar a base Flutter nas plataformas-alvo:** há validação anterior de CI e execução no Chrome; ainda é necessário documentar a validação nativa Android/Windows e o estado atual dos testes locais.
- [ ] **#15 — Testes funcionais e integridade:** completar a bateria ponta a ponta para login, perfis, livros, leitores, empréstimos, devoluções, histórico, autorização e persistência; registrar resultados reproduzíveis.
- [ ] **#20 — Preparação Android/Google Play:** scripts e guia de preparação existem, mas build, testes em dispositivo, assinatura, declarações e publicação não estão concluídos.
- [ ] **#16 — Documentação e evidências finais:** atualizar os documentos para refletir a arquitetura e funcionalidades realmente integradas; anexar evidências e resultados de testes.
- [ ] **#18 — Revisão da especificação funcional:** alinhar a especificação v0.1 com o aplicativo e backend atuais.

## Pendências de requisitos que precisam de decisão/validação

- [ ] **#3 — Campos e validações do cadastro de usuários:** confirmar campos obrigatórios, unicidade e validações de negócio.
- [ ] **#4 — Regras operacionais de empréstimo/devolução:** confirmar prazos, limites, renovação e tratamento de atrasos.
- [ ] **#5 — Controle por quantidade ou exemplar individual:** conferir se a implementação atual atende à regra final aprovada.
- [ ] **#6 — Exclusão/inativação de livros com histórico:** validar a política final e os cenários de integridade.
- [ ] **#17 — Reserva de livros:** ideia opcional; fora do escopo confirmado até decisão expressa.

## Relação com o estágio

O Kanban registra **entregas e estado do desenvolvimento**, enquanto a planilha de estágio registra **datas, atividades e horas efetivamente apontadas**. Não atribuir horas às Issues por estimativa nem inferir que uma Issue corresponde a determinado lançamento sem evidência. A soma de 60 horas está registrada na planilha de horas corrigida; este quadro não substitui o registro de frequência nem a validação acadêmica do orientador.

## Conciliação com a planilha de horas

A planilha principal registra 60 horas em 15 lançamentos preenchidos (REG-001 a REG-003 e REG-005 a REG-016; REG-004 não aparece). A distribuição abaixo é feita **pelos códigos ATV que já constam na planilha**, sem criar horas para Issues:

| Atividade da planilha | Horas registradas | Lançamentos |
|---|---:|---|
| ATV-001 — Levantamento de requisitos | 3h | REG-013 |
| ATV-002 — Planejamento do projeto | 3h | REG-001 |
| ATV-003 — Modelagem do banco de dados | 3h | REG-002 |
| ATV-004 — Desenvolvimento do backend | 16h | REG-011 (6h), REG-012 (5h), REG-014 (5h) |
| ATV-005 — Desenvolvimento dos cadastros | 3h | REG-005 |
| ATV-006 — Implementação de empréstimos | 3h | REG-008 |
| ATV-007 — Desenvolvimento da interface | 7h | REG-003 (1h), REG-006 (6h) |
| ATV-008 — Testes e correções | 13h | REG-007 (5h), REG-010 (5h), REG-016 (3h) |
| ATV-009 — Documentação do projeto | 9h | REG-009 (4h), REG-015 (5h) |
| **Total registrado** | **60h** | **15 lançamentos preenchidos** |

### Como relacionar as atividades às Issues sem duplicar horas

- **Issues #2, #7 e #10 (autenticação/perfis, arquitetura e persistência):** relacionam-se tecnicamente ao backend/API e às entregas integradas no PR #21. A planilha não separa horas individuais para cada funcionalidade; não dividir as 16h de ATV-004 entre essas Issues sem evidência adicional.
- **Issues #11 e #12 (livros e usuários):** o registro REG-005/ATV-005 (3h) descreve telas funcionais/cadastros, mas não discrimina quanto foi dedicado a cada módulo. O PR #21 comprova as funcionalidades integradas.
- **Issue #13 (empréstimos/devoluções):** REG-008/ATV-006 registra 3h para implementação de empréstimos. O PR #21 comprova a entrega técnica integrada.
- **Issue #14 (histórico):** o PR #21 comprova a funcionalidade, mas a planilha não contém lançamento separado que identifique o histórico pessoal. Não atribuir horas exclusivas a essa Issue.
- **Issue #9 (base Flutter/interface):** REG-003 e REG-006, ambos de interface, totalizam 7h; REG-005 registra mais 3h em telas funcionais/cadastros. O PR #21 e o repositório comprovam o estado atual do aplicativo.
- **Issue #15 (testes):** ATV-008 totaliza 13h apontadas. REG-010 descreve explicitamente uma correção não concluída; REG-016 registra testes finais concluídos. Portanto, as 13h são tempo apontado na planilha, não prova de que cada tarefa de teste foi concluída.
- **Issue #16 (documentação):** ATV-009 totaliza 9h apontadas entre REG-009 e REG-015. As descrições são genéricas e devem ser lidas como os registros originais, sem criar entregas ou horas adicionais.
- **Issue #18 (especificação/requisitos):** ATV-001, ATV-002 e ATV-003 totalizam 9h de levantamento, planejamento e modelagem. REG-013 descreve atividade em aula; não o tratar como revisão documental concluída.

### Pontos de conferência antes da avaliação

- REG-011 está classificado como ATV-004/backend, mas sua descrição fala em alterações nas telas e conclusão do frontend. Manter o lançamento como foi registrado e pedir confirmação/correção do vínculo, sem reclassificar por suposição.
- REG-011 (25/11, 21:00–03:00) e REG-012 (26/11, 00:00–05:00) apresentam sobreposição de horário entre 00:00 e 03:00. Confirmar se houve trabalho simultâneo em atividades distintas ou erro de apontamento; não deduzir nem acrescentar horas automaticamente.
- REG-013 traz no texto “28 novembro 2027”, embora a data do lançamento seja 28/11/2026. Conferir o ano na descrição.
- REG-010 está descrito como “Correção não concluída”; não deve aparecer como entrega concluída.
- A planilha registra 60h apontadas, mas 0h validadas pelo orientador. O Kanban não altera esse campo nem substitui a validação acadêmica.

**Regra de leitura:** as horas pertencem aos lançamentos REG da planilha e às atividades ATV. As Issues registram escopo/entregas de software. Não somar as horas novamente por Issue, nem transformar o fechamento de uma Issue em validação automática de horas.

## Observação sobre GitHub Projects

Este arquivo KANBAN.md e os estados das Issues são registros do repositório. A posição visual dos cartões no quadro nativo GitHub Projects pode precisar de atualização separada, caso o projeto use campos/colunas próprios.

## Referências

- [README](README.md)
- [Análise de requisitos](docs/analise-de-requisitos.md)
- [Planejamento](docs/planejamento-do-projeto.md)
- [Especificação funcional](docs/especificacao-funcional-e-fluxos.md)
- [Registros de atividade](docs/)
- [Workflow Flutter](.github/workflows/flutter.yml)
- [Issues](https://github.com/GABRIELSchmitt01/acervovivo./issues)