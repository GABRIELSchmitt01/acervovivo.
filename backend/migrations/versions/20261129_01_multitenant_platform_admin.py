"""Add institution ownership and the library request workflow."""
from alembic import op
import sqlalchemy as sa

revision = "20261129_01"
down_revision = "20261129_00"
branch_labels = None
depends_on = None


def upgrade():
    bind = op.get_bind()
    inspector = sa.inspect(bind)
    if not {"users", "books", "loans"}.issubset(set(inspector.get_table_names())):
        raise RuntimeError("Migração interrompida: tabelas AcervoVivo existentes não foram encontradas.")

    op.create_table(
        "institutions",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column("name", sa.String(180), nullable=False),
        sa.Column("phone", sa.String(40)), sa.Column("email", sa.String(254)),
        sa.Column("address", sa.String(240)), sa.Column("city", sa.String(120)),
        sa.Column("state", sa.String(120)), sa.Column("postal_code", sa.String(24)),
        sa.Column("country", sa.String(80)), sa.Column("website", sa.String(240)),
        sa.Column("institution_type", sa.String(100)),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
    )
    op.execute(sa.text("INSERT INTO institutions (id, name) VALUES (1, 'Biblioteca Principal')"))
    op.execute(sa.text("SELECT setval(pg_get_serial_sequence('institutions', 'id'), 1, true)"))
    op.add_column("users", sa.Column("library_id", sa.Integer(), nullable=True))
    op.add_column("books", sa.Column("library_id", sa.Integer(), nullable=True))
    op.add_column("loans", sa.Column("library_id", sa.Integer(), nullable=True))
    op.execute(sa.text("UPDATE users SET library_id = 1 WHERE role <> 'platform_admin' OR role IS NULL"))
    op.execute(sa.text("UPDATE books SET library_id = 1"))
    op.execute(sa.text("UPDATE loans SET library_id = (SELECT books.library_id FROM books WHERE books.id = loans.book_id)"))

    checks = {c["name"] for c in inspector.get_check_constraints("users")}
    if "ck_users_role" in checks:
        op.drop_constraint("ck_users_role", "users", type_="check")
    op.create_check_constraint("ck_users_role", "users", "role IN ('reader', 'librarian', 'platform_admin')")
    op.create_check_constraint("ck_users_library_role", "users",
        "(role = 'platform_admin' AND library_id IS NULL) OR (role <> 'platform_admin' AND library_id IS NOT NULL)")

    for constraint in inspector.get_unique_constraints("users"):
        if set(constraint.get("column_names") or []) == {"registration_code"}:
            op.drop_constraint(constraint["name"], "users", type_="unique")
    op.create_unique_constraint("uq_users_library_registration_code", "users", ["library_id", "registration_code"])
    for constraint in inspector.get_unique_constraints("books"):
        if set(constraint.get("column_names") or []) == {"isbn"}:
            op.drop_constraint(constraint["name"], "books", type_="unique")
    if "ix_books_isbn" in {i["name"] for i in inspector.get_indexes("books")}:
        op.drop_index("ix_books_isbn", table_name="books")
    op.create_index("ix_books_isbn", "books", ["isbn"])
    op.create_index("uq_books_library_isbn", "books", ["library_id", "isbn"], unique=True,
                     postgresql_where=sa.text("isbn IS NOT NULL"))

    op.alter_column("books", "library_id", existing_type=sa.Integer(), nullable=False)
    op.alter_column("loans", "library_id", existing_type=sa.Integer(), nullable=False)
    op.create_foreign_key("fk_users_library_id", "users", "institutions", ["library_id"], ["id"], ondelete="RESTRICT")
    op.create_foreign_key("fk_books_library_id", "books", "institutions", ["library_id"], ["id"], ondelete="RESTRICT")
    op.create_foreign_key("fk_loans_library_id", "loans", "institutions", ["library_id"], ["id"], ondelete="RESTRICT")
    op.create_unique_constraint("uq_users_id_library", "users", ["id", "library_id"])
    op.create_unique_constraint("uq_books_id_library", "books", ["id", "library_id"])
    for foreign_key in inspector.get_foreign_keys("loans"):
        if foreign_key.get("referred_table") in {"books", "users"}:
            op.drop_constraint(foreign_key["name"], "loans", type_="foreignkey")
    op.create_foreign_key("fk_loans_book_library", "loans", "books", ["book_id", "library_id"], ["id", "library_id"], ondelete="RESTRICT")
    op.create_foreign_key("fk_loans_user_library", "loans", "users", ["user_id", "library_id"], ["id", "library_id"], ondelete="RESTRICT")
    op.create_index("ix_users_library_id", "users", ["library_id"])
    op.create_index("ix_books_library_id", "books", ["library_id"])
    op.create_index("ix_loans_library_id", "loans", ["library_id"])

    op.create_table(
        "library_registration_requests",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column("institution_name", sa.String(180), nullable=False),
        sa.Column("institution_type", sa.String(100), nullable=False),
        sa.Column("institution_email", sa.String(254)),
        sa.Column("institution_phone", sa.String(40), nullable=False),
        sa.Column("address", sa.String(240), nullable=False),
        sa.Column("city", sa.String(120), nullable=False),
        sa.Column("state", sa.String(120), nullable=False),
        sa.Column("postal_code", sa.String(24)), sa.Column("country", sa.String(80), nullable=False),
        sa.Column("website", sa.String(240)), sa.Column("justification", sa.Text(), nullable=False),
        sa.Column("applicant_name", sa.String(140), nullable=False),
        sa.Column("applicant_email", sa.String(254), nullable=False),
        sa.Column("password_hash", sa.String(256)), sa.Column("status_token_hash", sa.String(64), nullable=False),
        sa.Column("terms_version", sa.String(80), nullable=False),
        sa.Column("terms_accepted_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("privacy_version", sa.String(80), nullable=False),
        sa.Column("privacy_acknowledged_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("status", sa.String(20), server_default="pending", nullable=False),
        sa.Column("decision_reason", sa.Text()),
        sa.Column("decided_by_user_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="RESTRICT")),
        sa.Column("decided_at", sa.DateTime(timezone=True)),
        sa.Column("resulting_user_id", sa.Integer(), sa.ForeignKey("users.id", ondelete="RESTRICT"), unique=True),
        sa.Column("resulting_library_id", sa.Integer(), sa.ForeignKey("institutions.id", ondelete="RESTRICT")),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
        sa.CheckConstraint("status IN ('pending', 'approved', 'rejected')", name="ck_library_request_status"),
    )
    op.create_index("ix_library_registration_requests_status", "library_registration_requests", ["status"])
    op.create_index("ix_library_registration_requests_created_at", "library_registration_requests", ["created_at"])
    op.create_index("uq_library_request_pending_email", "library_registration_requests", ["applicant_email"],
                    unique=True, postgresql_where=sa.text("status = 'pending'"))
    op.create_index("uq_library_request_status_token_hash", "library_registration_requests", ["status_token_hash"], unique=True)

    invalid = bind.execute(sa.text(
        "SELECT (SELECT count(*) FROM users WHERE role <> 'platform_admin' AND library_id IS NULL) + "
        "(SELECT count(*) FROM books WHERE library_id IS NULL) + "
        "(SELECT count(*) FROM loans WHERE library_id IS NULL) + "
        "(SELECT count(*) FROM loans JOIN books ON books.id = loans.book_id "
        "JOIN users ON users.id = loans.user_id "
        "WHERE loans.library_id <> books.library_id OR loans.library_id <> users.library_id)"
    )).scalar_one()
    if invalid:
        raise RuntimeError("Migração interrompida: existem registros sem instituição ou empréstimos com vínculos inconsistentes.")


def downgrade():
    bind = op.get_bind()
    if bind.execute(sa.text("SELECT count(*) FROM institutions WHERE id <> 1")).scalar_one():
        raise RuntimeError("Downgrade bloqueado: existem novas instituições; restaure um backup validado.")
    if bind.execute(sa.text("SELECT count(*) FROM library_registration_requests")).scalar_one():
        raise RuntimeError("Downgrade bloqueado: existem solicitações; restaure um backup validado.")
    if bind.execute(sa.text("SELECT count(*) FROM users WHERE role = 'platform_admin'")).scalar_one():
        raise RuntimeError("Downgrade bloqueado: existe administrador da plataforma; restaure um backup validado.")
    inspector = sa.inspect(bind)
    op.drop_table("library_registration_requests")
    for foreign_key in inspector.get_foreign_keys("loans"):
        if foreign_key.get("name") in {"fk_loans_book_library", "fk_loans_user_library"}:
            op.drop_constraint(foreign_key["name"], "loans", type_="foreignkey")
    op.create_foreign_key("loans_book_id_fkey", "loans", "books", ["book_id"], ["id"], ondelete="RESTRICT")
    op.create_foreign_key("loans_user_id_fkey", "loans", "users", ["user_id"], ["id"], ondelete="RESTRICT")
    op.drop_constraint("uq_books_id_library", "books", type_="unique")
    op.drop_constraint("uq_users_id_library", "users", type_="unique")
    for table in ("loans", "books", "users"):
        for foreign_key in inspector.get_foreign_keys(table):
            if foreign_key.get("referred_table") == "institutions":
                op.drop_constraint(foreign_key["name"], table, type_="foreignkey")
        index_name = f"ix_{table}_library_id"
        if index_name in {i["name"] for i in inspector.get_indexes(table)}:
            op.drop_index(index_name, table_name=table)
        op.drop_column(table, "library_id")
    op.drop_constraint("ck_users_library_role", "users", type_="check")
    op.drop_constraint("ck_users_role", "users", type_="check")
    op.create_check_constraint("ck_users_role", "users", "role IN ('reader', 'librarian')")
    op.drop_constraint("uq_users_library_registration_code", "users", type_="unique")
    op.create_unique_constraint("users_registration_code_key", "users", ["registration_code"])
    op.drop_index("uq_books_library_isbn", table_name="books")
    op.drop_index("ix_books_isbn", table_name="books")
    op.create_index("ix_books_isbn", "books", ["isbn"], unique=True)
    op.drop_table("institutions")
