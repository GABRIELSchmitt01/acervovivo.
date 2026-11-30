# AcervoVivo API

Backend inicial com FastAPI, PostgreSQL e Docker Compose.

Inclui migrações Alembic, administração da plataforma provisionada no servidor, cadastro pendente de bibliotecas, aprovação administrativa, login com hash PBKDF2 e token bearer, e dados isolados por instituição.

## Instalação na VPS
1. Copie `.env.example` para `.env` e preencha segredos fortes e diferentes para bibliotecário legado e administrador da plataforma.
2. Nunca envie `.env` ao GitHub.
3. Aplique Alembic conforme a seção de migração do guia `DEPLOY_HOSTINGER.md` (banco legado exige backup e `stamp` revisado; banco vazio usa `upgrade head`).
4. Execute `docker compose up -d --build`.
5. Verifique `docker compose ps`, `docker compose logs -f api`.
6. Teste `curl http://127.0.0.1:8000/health`.
7. Configure proxy reverso e HTTPS antes de expor publicamente.

A porta do PostgreSQL não é publicada; o banco fica na rede interna do Docker. O serviço API é publicado apenas em localhost na porta 8000 para ser colocado atrás de HTTPS.

## Testes automatizados

Na pasta `backend`, instale as dependências de teste e configure somente valores locais para o bootstrap:

```bash
pip install -r requirements-dev.txt
pytest -q
```

A suíte substitui a sessão pela base SQLite em memória e não usa o `DATABASE_URL` configurado.

## Endpoints
- `GET /health`
- `POST /auth/login`, `GET /auth/me`, `POST /auth/change-password`
- `POST /library-requests`, `POST /library-requests/status`
- `GET /admin/library-requests`, `POST /admin/library-requests/{id}/approve`, `POST /admin/library-requests/{id}/reject`
- `GET /books`, `GET /books/{id}`, `POST/PUT/DELETE /books` (escopo institucional autenticado)
- `POST /users`, `GET /users`
- `POST /loans`, `POST /loans/{id}/return`, `GET /loans`

A aplicação precisa receber as variáveis do administrador no servidor e aplicar Alembic após backup e validação de staging. A migração de produção deve ser executada apenas com autorização e procedimento de backup aprovado.
