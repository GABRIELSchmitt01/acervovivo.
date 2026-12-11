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