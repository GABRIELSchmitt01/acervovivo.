"""Baseline matching the pre-institutions AcervoVivo database schema.

Existing databases must be backed up and stamped at this revision after
schema verification; empty databases can run upgrade head from scratch.
"""
from alembic import op
import sqlalchemy as sa

revision = "20261129_00"
down_revision = None
branch_labels = None
depends_on = None


def upgrade():
    bind = op.get_bind()
    existing_tables = set(sa.inspect(bind).get_table_names()) - {"alembic_version"}
    if existing_tables:
        raise RuntimeError("Baseline recusada: o banco não está vazio. Verifique o esquema e use `alembic stamp 20261129_00` somente após backup.")
    op.create_table(
        "users",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column("name", sa.String(140), nullable=False),
        sa.Column("email", sa.String(254), nullable=False),
        sa.Column("phone", sa.String(40)),
        sa.Column("registration_code", sa.String(60)),
        sa.Column("password_hash", sa.String(256), nullable=False),
        sa.Column("role", sa.String(20), nullable=False),
        sa.Column("active", sa.Boolean(), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
        sa.CheckConstraint("role IN ('reader', 'librarian')", name="ck_users_role"),
        sa.UniqueConstraint("registration_code", name="users_registration_code_key"),
    )
    op.create_index("ix_users_email", "users", ["email"], unique=True)
    op.create_table(
        "books",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column("title", sa.String(240), nullable=False),
        sa.Column("author", sa.String(240), nullable=False),
        sa.Column("isbn", sa.String(20)),
        sa.Column("category", sa.String(100)),
        sa.Column("publication_year", sa.Integer()),
        sa.Column("total_copies", sa.Integer(), nullable=False),
        sa.Column("publisher", sa.String(180)),
        sa.Column("description", sa.Text()),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
        sa.CheckConstraint("total_copies >= 0", name="ck_books_total_copies"),
        sa.CheckConstraint("publication_year IS NULL OR (publication_year >= 0 AND publication_year <= 2100)", name="ck_books_publication_year"),
    )
    op.create_index("ix_books_title", "books", ["title"])
    op.create_index("ix_books_isbn", "books", ["isbn"], unique=True)
    op.create_index("ix_books_category", "books", ["category"])
    op.create_table(
        "loans",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column("book_id", sa.Integer(), sa.ForeignKey("books.id", ondelete="RESTRICT"), nullable=False),
        sa.Column("user_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="RESTRICT"), nullable=False),
        sa.Column("loan_date", sa.Date(), nullable=False),
        sa.Column("due_date", sa.Date(), nullable=False),
        sa.Column("returned_at", sa.Date()),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
        sa.CheckConstraint("due_date >= loan_date", name="ck_loans_due_after_loan"),
        sa.CheckConstraint("returned_at IS NULL OR returned_at >= loan_date", name="ck_loans_return_after_loan"),
    )
    op.create_index("ix_loans_book_id", "loans", ["book_id"])
    op.create_index("ix_loans_user_id", "loans", ["user_id"])


def downgrade():
    raise RuntimeError("Downgrade da linha de base bloqueado para preservar dados; restaure um backup validado.")
