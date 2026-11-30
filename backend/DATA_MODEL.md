# Modelo de dados do AcervoVivo

O banco PostgreSQL é compartilhado pela API; o aplicativo não cria um banco isolado por instalação. O volume Docker `postgres_data` mantém os registros entre reinicializações.

## Tabelas

### `institutions` — bibliotecas isoladas
- Armazena nome e dados institucionais de cada biblioteca.
- “Biblioteca Principal” recebe os registros legados pela migração compatível.

### `users` — leitores, bibliotecários e administração da plataforma
- `id`: chave primária numérica.
- `name`: nome completo.
- `email`: único, usado no login.
- `phone`: telefone opcional.
- `registration_code`: matrícula/código opcional e único.
- `password_hash`: hash PBKDF2-SHA256 com salt; nunca armazena senha em texto.
- `role`: `reader`, `librarian` ou `platform_admin`.
- `library_id`: obrigatório para leitores e bibliotecários; nulo para administradores da plataforma.
- `active`: permite desativar o acesso.
- `created_at`: data de criação.
- Matrículas são únicas dentro de cada instituição; e-mails permanecem únicos globalmente para login.

### `books` — catálogo
- `id`: chave primária.
- `title`, `author`: título e autor, obrigatórios.
- `isbn`: ISBN opcional e único quando informado.
- `category`: categoria/gênero.
- `publication_year`: ano opcional (0 a 2100).
- `total_copies`: quantidade total de exemplares, não negativa.
- `publisher`: editora.
- `description`: descrição opcional.
- `library_id`: instituição proprietária; ISBN pode repetir entre bibliotecas.
- `created_at`: data de criação.

### `loans` — circulação
- `id`: chave primária.
- `book_id`: chave estrangeira para `books.id`.
- `user_id`: chave estrangeira para `users.id`.
- `library_id`: instituição do empréstimo; chaves compostas impedem misturar livro e leitor de instituições diferentes.
- `loan_date`: data do empréstimo.
- `due_date`: data prevista de devolução, não anterior ao empréstimo.
- `returned_at`: data real da devolução; nula enquanto aberto.
- `created_at`: data de registro.

## Relacionamentos
- Um leitor pode ter vários empréstimos.
- Um livro pode aparecer em vários empréstimos ao longo do tempo.
- Um empréstimo pertence a um único livro e a um único leitor.
- Livros e usuários relacionados a empréstimos não são removidos em cascata; o histórico é preservado.

## Regras de negócio
1. O catálogo é consultado por usuários autenticados e limitado à instituição da conta.
2. Apenas bibliotecários podem cadastrar/editar/excluir livros, cadastrar leitores e registrar/devolver empréstimos da própria instituição.
3. O histórico do leitor é filtrado pela conta autenticada; bibliotecários consultam o histórico de sua instituição.
4. A disponibilidade é calculada como `total_copies - empréstimos sem returned_at`.
5. Não é permitido emprestar quando não há exemplares disponíveis.
6. Não é permitido excluir livro com empréstimo em aberto.
7. A API valida dados e o banco também possui restrições de integridade para quantidade, ano, ISBN único e datas.

## Inicialização
As alterações do esquema são aplicadas explicitamente por Alembic. O administrador da plataforma é provisionado no servidor com variáveis `BOOTSTRAP_PLATFORM_ADMIN_*`, diferentes das variáveis de bibliotecário legado. Consulte `DEPLOY_HOSTINGER.md` antes de atualizar uma instalação existente.

Solicitações públicas ficam em `library_registration_requests`, sem conta ativa. A aprovação administrativa cria a instituição e a conta de bibliotecário numa transação. Versão e data/hora dos aceites são mantidas na solicitação e ligadas à conta criada.
