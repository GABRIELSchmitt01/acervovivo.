from __future__ import annotations

import hashlib
import hmac
import os
import secrets
import time
from contextlib import asynccontextmanager
from datetime import date, datetime, timezone
from typing import Annotated, Literal

from fastapi import Depends, FastAPI, Header, HTTPException, Query, Request
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from pydantic import BaseModel, ConfigDict, EmailStr, Field
from sqlalchemy import (Boolean, CheckConstraint, Date, DateTime, ForeignKey,
                        ForeignKeyConstraint, Index, Integer, String, Text, UniqueConstraint, create_engine,
                        func, select)
from sqlalchemy.orm import (DeclarativeBase, Mapped, Session, mapped_column,
                           sessionmaker)

DATABASE_URL = os.getenv("DATABASE_URL", "postgresql+psycopg://acervovivo:CHANGE_ME@db:5432/acervovivo")
SECRET_KEY = os.getenv("APP_SECRET_KEY", "")
if len(SECRET_KEY) < 32:
    raise RuntimeError("APP_SECRET_KEY precisa ter pelo menos 32 caracteres.")
TOKEN_TTL = 604800
TERMS_VERSION = os.getenv("TERMS_VERSION", "rascunho-2026-11-29")
PRIVACY_VERSION = os.getenv("PRIVACY_VERSION", "rascunho-2026-11-29")
engine = create_engine(DATABASE_URL, pool_pre_ping=True)
SessionLocal = sessionmaker(bind=engine, autoflush=False, expire_on_commit=False)


class Base(DeclarativeBase):
    pass


class Institution(Base):
    __tablename__ = "institutions"
    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    name: Mapped[str] = mapped_column(String(180), nullable=False)
    phone: Mapped[str | None] = mapped_column(String(40))
    email: Mapped[str | None] = mapped_column(String(254))
    address: Mapped[str | None] = mapped_column(String(240))
    city: Mapped[str | None] = mapped_column(String(120))
    state: Mapped[str | None] = mapped_column(String(120))
    postal_code: Mapped[str | None] = mapped_column(String(24))
    country: Mapped[str | None] = mapped_column(String(80))
    website: Mapped[str | None] = mapped_column(String(240))
    institution_type: Mapped[str | None] = mapped_column(String(100))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now(), nullable=False)


class User(Base):
    __tablename__ = "users"
    __table_args__ = (
        CheckConstraint("role IN ('reader', 'librarian', 'platform_admin')", name="ck_users_role"),
        CheckConstraint("(role = 'platform_admin' AND library_id IS NULL) OR (role <> 'platform_admin' AND library_id IS NOT NULL)", name="ck_users_library_role"),
        UniqueConstraint("library_id", "registration_code", name="uq_users_library_registration_code"),
        UniqueConstraint("id", "library_id", name="uq_users_id_library"),
    )
    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    name: Mapped[str] = mapped_column(String(140), nullable=False)
    email: Mapped[str] = mapped_column(String(254), unique=True, index=True, nullable=False)
    phone: Mapped[str | None] = mapped_column(String(40))
    registration_code: Mapped[str | None] = mapped_column(String(60))
    password_hash: Mapped[str] = mapped_column(String(256), nullable=False)
    role: Mapped[str] = mapped_column(String(20), default="reader", nullable=False)
    active: Mapped[bool] = mapped_column(Boolean, default=True, nullable=False)
    library_id: Mapped[int | None] = mapped_column(ForeignKey("institutions.id", ondelete="RESTRICT"), index=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now(), nullable=False)


class Book(Base):
    __tablename__ = "books"
    __table_args__ = (
        CheckConstraint("total_copies >= 0", name="ck_books_total_copies"),
        CheckConstraint("publication_year IS NULL OR (publication_year >= 0 AND publication_year <= 2100)", name="ck_books_publication_year"),
        UniqueConstraint("id", "library_id", name="uq_books_id_library"),
    )
    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    title: Mapped[str] = mapped_column(String(240), index=True, nullable=False)
    author: Mapped[str] = mapped_column(String(240), nullable=False)
    isbn: Mapped[str | None] = mapped_column(String(20))
    category: Mapped[str | None] = mapped_column(String(100), index=True)
    publication_year: Mapped[int | None] = mapped_column(Integer)
    total_copies: Mapped[int] = mapped_column(Integer, default=1, nullable=False)
    publisher: Mapped[str | None] = mapped_column(String(180))
    description: Mapped[str | None] = mapped_column(Text)
    library_id: Mapped[int] = mapped_column(ForeignKey("institutions.id", ondelete="RESTRICT"), index=True, nullable=False)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now(), nullable=False)


class Loan(Base):
    __tablename__ = "loans"
    __table_args__ = (
        CheckConstraint("due_date >= loan_date", name="ck_loans_due_after_loan"),
        CheckConstraint("returned_at IS NULL OR returned_at >= loan_date", name="ck_loans_return_after_loan"),
        ForeignKeyConstraint(["book_id", "library_id"], ["books.id", "books.library_id"], name="fk_loans_book_library", ondelete="RESTRICT"),
        ForeignKeyConstraint(["user_id", "library_id"], ["users.id", "users.library_id"], name="fk_loans_user_library", ondelete="RESTRICT"),
    )
    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    book_id: Mapped[int] = mapped_column(Integer, index=True, nullable=False)
    user_id: Mapped[int] = mapped_column(Integer, index=True, nullable=False)
    library_id: Mapped[int] = mapped_column(ForeignKey("institutions.id", ondelete="RESTRICT"), index=True, nullable=False)
    loan_date: Mapped[date] = mapped_column(Date, default=date.today, nullable=False)
    due_date: Mapped[date] = mapped_column(Date, nullable=False)
    returned_at: Mapped[date | None] = mapped_column(Date)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now(), nullable=False)


Index("uq_books_library_isbn", Book.library_id, Book.isbn, unique=True, postgresql_where=Book.isbn.is_not(None), sqlite_where=Book.isbn.is_not(None))
Index("ix_books_isbn", Book.isbn)


class LibraryRegistrationRequest(Base):
    __tablename__ = "library_registration_requests"
    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    institution_name: Mapped[str] = mapped_column(String(180), nullable=False)
    institution_type: Mapped[str] = mapped_column(String(100), nullable=False)
    institution_email: Mapped[str | None] = mapped_column(String(254))
    institution_phone: Mapped[str] = mapped_column(String(40), nullable=False)
    address: Mapped[str] = mapped_column(String(240), nullable=False)
    city: Mapped[str] = mapped_column(String(120), nullable=False)
    state: Mapped[str] = mapped_column(String(120), nullable=False)
    postal_code: Mapped[str | None] = mapped_column(String(24))
    country: Mapped[str] = mapped_column(String(80), nullable=False)
    website: Mapped[str | None] = mapped_column(String(240))
    justification: Mapped[str] = mapped_column(Text, nullable=False)
    applicant_name: Mapped[str] = mapped_column(String(140), nullable=False)
    applicant_email: Mapped[str] = mapped_column(String(254), nullable=False)
    password_hash: Mapped[str | None] = mapped_column(String(256))
    status_token_hash: Mapped[str] = mapped_column(String(64), nullable=False)
    terms_version: Mapped[str] = mapped_column(String(80), nullable=False)
    terms_accepted_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    privacy_version: Mapped[str] = mapped_column(String(80), nullable=False)
    privacy_acknowledged_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    status: Mapped[str] = mapped_column(String(20), default="pending", nullable=False, index=True)
    decision_reason: Mapped[str | None] = mapped_column(Text)
    decided_by_user_id: Mapped[int | None] = mapped_column(ForeignKey("users.id", ondelete="RESTRICT"))
    decided_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    resulting_user_id: Mapped[int | None] = mapped_column(ForeignKey("users.id", ondelete="RESTRICT"), unique=True)
    resulting_library_id: Mapped[int | None] = mapped_column(ForeignKey("institutions.id", ondelete="RESTRICT"))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now(), nullable=False)


Index("uq_library_request_pending_email", LibraryRegistrationRequest.applicant_email,
      unique=True, postgresql_where=LibraryRegistrationRequest.status == "pending",
      sqlite_where=LibraryRegistrationRequest.status == "pending")
Index("uq_library_request_status_token_hash", LibraryRegistrationRequest.status_token_hash, unique=True)
Index("ix_library_registration_requests_created_at", LibraryRegistrationRequest.created_at)


class UserCreate(BaseModel):
    name: str = Field(min_length=2, max_length=140)
    email: EmailStr
    password: str = Field(min_length=10, max_length=128)
    phone: str | None = None
    registration_code: str | None = None
    role: Literal["reader"] = "reader"


class UserOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: int
    name: str
    email: EmailStr
    phone: str | None
    registration_code: str | None
    role: str
    active: bool
    library_id: int | None


class LoginIn(BaseModel):
    email: EmailStr
    password: str


class PasswordChange(BaseModel):
    current_password: str
    new_password: str = Field(min_length=10, max_length=128)


class BookCreate(BaseModel):
    title: str = Field(min_length=1, max_length=240)
    author: str = Field(min_length=1, max_length=240)
    isbn: str | None = None
    category: str | None = None
    publication_year: int | None = Field(default=None, ge=0, le=2100)
    total_copies: int = Field(default=1, ge=0, le=100000)
    publisher: str | None = None
    description: str | None = None


class BookOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: int
    title: str
    author: str
    isbn: str | None
    category: str | None
    publication_year: int | None
    total_copies: int
    publisher: str | None
    description: str | None
    library_id: int


class BookAvailability(BookOut):
    available_copies: int


class LoanCreate(BaseModel):
    book_id: int
    user_id: int
    due_date: date


class LoanOut(BaseModel):
    id: int
    book_id: int
    user_id: int
    library_id: int
    loan_date: date
    due_date: date
    returned_at: date | None
    book_title: str
    user_name: str


class LibraryRequestCreate(BaseModel):
    institution_name: str = Field(min_length=2, max_length=180)
    institution_type: str = Field(min_length=2, max_length=100)
    institution_email: EmailStr | None = None
    institution_phone: str = Field(min_length=7, max_length=40)
    address: str = Field(min_length=5, max_length=240)
    city: str = Field(min_length=2, max_length=120)
    state: str = Field(min_length=2, max_length=120)
    postal_code: str | None = Field(default=None, max_length=24)
    country: str = Field(min_length=2, max_length=80)
    website: str | None = Field(default=None, max_length=240)
    justification: str = Field(min_length=10, max_length=2000)
    applicant_name: str = Field(min_length=2, max_length=140)
    applicant_email: EmailStr
    password: str = Field(min_length=10, max_length=128)
    password_confirmation: str
    terms_accepted: bool
    privacy_acknowledged: bool


class LibraryRequestStatusIn(BaseModel):
    status_token: str = Field(min_length=20, max_length=200)


class LibraryRequestDecision(BaseModel):
    reason: str | None = Field(default=None, max_length=1000)


class LibraryRequestOut(BaseModel):
    id: int
    institution_name: str
    institution_type: str
    institution_email: str | None
    institution_phone: str
    address: str
    city: str
    state: str
    postal_code: str | None
    country: str
    website: str | None
    justification: str
    applicant_name: str
    applicant_email: EmailStr
    terms_version: str
    terms_accepted_at: datetime
    privacy_version: str
    privacy_acknowledged_at: datetime
    status: str
    decision_reason: str | None
    decided_at: datetime | None
    created_at: datetime
    resulting_library_id: int | None = None


@asynccontextmanager
async def lifespan(application: FastAPI):
    startup()
    yield


app = FastAPI(title="AcervoVivo API", version="2.0.0", description="API central do AcervoVivo.", lifespan=lifespan)


@app.exception_handler(RequestValidationError)
async def validation_error_handler(request: Request, exc: RequestValidationError):
    # Do not echo submitted passwords or tokens in validation responses.
    errors = [{"loc": error.get("loc"), "msg": error.get("msg"), "type": error.get("type")} for error in exc.errors()]
    return JSONResponse(status_code=422, content={"detail": errors})


origins = [x.strip() for x in os.getenv("CORS_ORIGINS", "*").split(",") if x.strip()]
app.add_middleware(CORSMiddleware, allow_origins=origins or ["*"], allow_credentials=False, allow_methods=["*"], allow_headers=["*"])
bearer = HTTPBearer(auto_error=False)


def get_db():
    with SessionLocal() as db:
        yield db


Db = Annotated[Session, Depends(get_db)]


def hash_password(password: str) -> str:
    salt = secrets.token_bytes(16)
    digest = hashlib.pbkdf2_hmac("sha256", password.encode(), salt, 310000)
    return "pbkdf2_sha256$310000$" + salt.hex() + "$" + digest.hex()


def verify_password(password: str, encoded: str) -> bool:
    try:
        scheme, rounds, salt, digest = encoded.split("$")
        if scheme != "pbkdf2_sha256":
            return False
        check = hashlib.pbkdf2_hmac("sha256", password.encode(), bytes.fromhex(salt), int(rounds)).hex()
        return hmac.compare_digest(check, digest)
    except (ValueError, TypeError):
        return False


def token_for(user: User) -> str:
    exp = int(time.time()) + TOKEN_TTL
    body = f"{user.id}:{user.role}:{user.library_id or 0}:{exp}:{secrets.token_hex(8)}"
    sig = hmac.new(SECRET_KEY.encode(), body.encode(), hashlib.sha256).hexdigest()
    return f"{body}:{sig}"


def get_current(credentials: Annotated[HTTPAuthorizationCredentials | None, Depends(bearer)], db: Db) -> User:
    if credentials is None:
        raise HTTPException(401, "Faça login para continuar.")
    try:
        uid, role, library_id, exp, nonce, sig = credentials.credentials.split(":")
        body = ":".join((uid, role, library_id, exp, nonce))
        expected = hmac.new(SECRET_KEY.encode(), body.encode(), hashlib.sha256).hexdigest()
        if not hmac.compare_digest(sig, expected) or int(exp) < int(time.time()):
            raise ValueError
    except (ValueError, TypeError):
        raise HTTPException(401, "Sessão inválida ou expirada.")
    user = db.get(User, int(uid))
    if (not user or not user.active or user.role != role
            or str(user.library_id or 0) != library_id):
        raise HTTPException(401, "Conta inativa ou sessão inválida.")
    return user


Current = Annotated[User, Depends(get_current)]


def require_librarian(user: Current) -> User:
    if user.role != "librarian":
        raise HTTPException(403, "Apenas bibliotecários podem realizar esta operação.")
    return user


def require_platform_admin(user: Current) -> User:
    if user.role != "platform_admin":
        raise HTTPException(403, "Apenas administradores da plataforma podem realizar esta operação.")
    return user


Librarian = Annotated[User, Depends(require_librarian)]
PlatformAdmin = Annotated[User, Depends(require_platform_admin)]


def as_loan(db: Session, loan: Loan) -> LoanOut:
    book = db.get(Book, loan.book_id)
    reader = db.get(User, loan.user_id)
    return LoanOut(id=loan.id, book_id=loan.book_id, user_id=loan.user_id, library_id=loan.library_id,
                   loan_date=loan.loan_date, due_date=loan.due_date, returned_at=loan.returned_at,
                   book_title=book.title if book else "", user_name=reader.name if reader else "")


def request_out(row: LibraryRegistrationRequest) -> LibraryRequestOut:
    return LibraryRequestOut.model_validate({column.name: getattr(row, column.name)
                                             for column in LibraryRegistrationRequest.__table__.columns
                                             if column.name in LibraryRequestOut.model_fields})


def startup():
    # Schema changes are installed explicitly with `alembic upgrade head`.
    # Never run create_all or migrations automatically against production.
    with SessionLocal() as db:
        legacy_email = os.getenv("BOOTSTRAP_LIBRARIAN_EMAIL", "").strip().lower()
        legacy_password = os.getenv("BOOTSTRAP_LIBRARIAN_PASSWORD", "")
        if legacy_email and legacy_password and legacy_password != "CHANGE_ME_NOW":
            existing_librarian = db.scalar(select(User).where(User.email == legacy_email))
            if existing_librarian and existing_librarian.role != "librarian":
                raise RuntimeError("BOOTSTRAP_LIBRARIAN_EMAIL está associado a um perfil que não é bibliotecário.")
            if not existing_librarian:
                library = db.scalar(select(Institution).order_by(Institution.id).limit(1))
                if library:
                    db.add(User(name=os.getenv("BOOTSTRAP_LIBRARIAN_NAME", "Bibliotecário"), email=legacy_email,
                                password_hash=hash_password(legacy_password), role="librarian", active=True,
                                library_id=library.id))
                    db.commit()
        admin_email = os.getenv("BOOTSTRAP_PLATFORM_ADMIN_EMAIL", "").strip().lower()
        admin_password = os.getenv("BOOTSTRAP_PLATFORM_ADMIN_PASSWORD", "")
        if not admin_email or not admin_password or admin_password == "CHANGE_ME_NOW":
            raise RuntimeError("Configure BOOTSTRAP_PLATFORM_ADMIN_EMAIL e uma senha forte no servidor.")
        if len(admin_password) < 16:
            raise RuntimeError("A senha bootstrap do administrador da plataforma deve ter pelo menos 16 caracteres.")
        if admin_email == legacy_email:
            raise RuntimeError("A conta administrativa da plataforma deve ser diferente do bibliotecário inicial.")
        existing_admin = db.scalar(select(User).where(User.email == admin_email))
        if existing_admin and existing_admin.role != "platform_admin":
            raise RuntimeError("BOOTSTRAP_PLATFORM_ADMIN_EMAIL já pertence a um perfil diferente.")
        if not existing_admin:
            db.add(User(name=os.getenv("BOOTSTRAP_PLATFORM_ADMIN_NAME", "Administrador AcervoVivo"),
                        email=admin_email, password_hash=hash_password(admin_password),
                        role="platform_admin", active=True, library_id=None))
            db.commit()


@app.get("/health")
def health():
    return {"status": "ok", "service": "acervovivo-api"}


@app.post("/auth/login")
def login(data: LoginIn, db: Db):
    user = db.scalar(select(User).where(User.email == str(data.email).lower()))
    if not user or not user.active or not verify_password(data.password, user.password_hash):
        raise HTTPException(401, "E-mail ou senha incorretos.")
    return {"access_token": token_for(user), "token_type": "bearer", "expires_in": TOKEN_TTL,
            "user": UserOut.model_validate(user)}


@app.get("/auth/me", response_model=UserOut)
def me(user: Current):
    return user


@app.post("/auth/change-password")
def change_password(data: PasswordChange, db: Db, user: Current):
    if not verify_password(data.current_password, user.password_hash):
        raise HTTPException(400, "Senha atual incorreta.")
    user.password_hash = hash_password(data.new_password)
    db.commit()
    return {"status": "ok"}


def scoped_books(db: Session, user: User, q: str | None, category: str | None, limit: int, offset: int):
    query = select(Book).where(Book.library_id == user.library_id)
    if q:
        pattern = f"%{q.strip()}%"
        query = query.where(Book.title.ilike(pattern) | Book.author.ilike(pattern) | Book.isbn.ilike(pattern))
    if category:
        query = query.where(Book.category.ilike(category.strip()))
    rows = db.scalars(query.order_by(Book.title).limit(limit).offset(offset)).all()
    result = []
    for book in rows:
        count = db.scalar(select(func.count(Loan.id)).where(Loan.book_id == book.id, Loan.library_id == user.library_id,
                                                            Loan.returned_at.is_(None))) or 0
        result.append(BookAvailability(**BookOut.model_validate(book).model_dump(),
                                       available_copies=max(0, book.total_copies - count)))
    return result


@app.get("/books", response_model=list[BookAvailability])
def books(user: Current, db: Db, q: str | None = Query(default=None, max_length=120), category: str | None = None,
          limit: int = Query(default=100, ge=1, le=300), offset: int = Query(default=0, ge=0)):
    return scoped_books(db, user, q, category, limit, offset)


@app.get("/books/{book_id}", response_model=BookAvailability)
def book_detail(book_id: int, db: Db, user: Current):
    book = db.scalar(select(Book).where(Book.id == book_id, Book.library_id == user.library_id))
    if not book:
        raise HTTPException(404, "Livro não encontrado.")
    count = db.scalar(select(func.count(Loan.id)).where(Loan.book_id == book.id,
                                                        Loan.library_id == user.library_id,
                                                        Loan.returned_at.is_(None))) or 0
    return BookAvailability(**BookOut.model_validate(book).model_dump(), available_copies=max(0, book.total_copies - count))


@app.post("/books", response_model=BookOut, status_code=201)
def create_book(data: BookCreate, db: Db, user: Librarian):
    book = Book(**data.model_dump(), library_id=user.library_id)
    db.add(book)
    db.commit()
    db.refresh(book)
    return book


@app.put("/books/{book_id}", response_model=BookOut)
def update_book(book_id: int, data: BookCreate, db: Db, user: Librarian):
    book = db.scalar(select(Book).where(Book.id == book_id, Book.library_id == user.library_id).with_for_update())
    if not book:
        raise HTTPException(404, "Livro não encontrado.")
    active = db.scalar(select(func.count(Loan.id)).where(Loan.book_id == book_id,
                                                         Loan.library_id == user.library_id,
                                                         Loan.returned_at.is_(None))) or 0
    if data.total_copies < active:
        raise HTTPException(409, f"Quantidade inválida: há {active} empréstimo(s) em aberto para este livro.")
    for key, value in data.model_dump().items():
        setattr(book, key, value)
    db.commit()
    db.refresh(book)
    return book


@app.delete("/books/{book_id}", status_code=204)
def delete_book(book_id: int, db: Db, user: Librarian):
    book = db.scalar(select(Book).where(Book.id == book_id, Book.library_id == user.library_id).with_for_update())
    if not book:
        raise HTTPException(404, "Livro não encontrado.")
    if db.scalar(select(Loan.id).where(Loan.book_id == book_id, Loan.library_id == user.library_id,
                                      Loan.returned_at.is_(None)).limit(1)):
        raise HTTPException(409, "Livro possui empréstimo em aberto.")
    if db.scalar(select(Loan.id).where(Loan.book_id == book_id, Loan.library_id == user.library_id).limit(1)):
        raise HTTPException(409, "Livro possui histórico de empréstimos e não pode ser excluído; mantenha o registro para preservar o histórico.")
    db.delete(book)
    db.commit()


@app.post("/users", response_model=UserOut, status_code=201)
def create_user(data: UserCreate, db: Db, user: Librarian):
    email = str(data.email).lower()
    if db.scalar(select(User.id).where(User.email == email)):
        raise HTTPException(409, "E-mail já cadastrado.")
    if data.registration_code and db.scalar(select(User.id).where(
            User.registration_code == data.registration_code, User.library_id == user.library_id)):
        raise HTTPException(409, "Matrícula/código já cadastrado.")
    reader = User(name=data.name.strip(), email=email, phone=data.phone,
                  registration_code=data.registration_code, password_hash=hash_password(data.password),
                  role="reader", active=True, library_id=user.library_id)
    db.add(reader)
    db.commit()
    db.refresh(reader)
    return reader


@app.get("/users", response_model=list[UserOut])
def users(db: Db, user: Librarian, q: str | None = None,
          limit: int = Query(default=100, ge=1, le=300), offset: int = Query(default=0, ge=0)):
    query = select(User).where(User.library_id == user.library_id, User.role == "reader")
    if q:
        pattern = f"%{q.strip()}%"
        query = query.where(User.name.ilike(pattern) | User.email.ilike(pattern) | User.registration_code.ilike(pattern))
    return db.scalars(query.order_by(User.name).limit(limit).offset(offset)).all()


@app.post("/loans", response_model=LoanOut, status_code=201)
def create_loan(data: LoanCreate, db: Db, user: Librarian):
    if data.due_date < date.today():
        raise HTTPException(422, "Data prevista deve ser hoje ou futura.")
    book = db.scalar(select(Book).where(Book.id == data.book_id, Book.library_id == user.library_id).with_for_update())
    reader = db.scalar(select(User).where(User.id == data.user_id, User.library_id == user.library_id,
                                          User.role == "reader", User.active.is_(True)))
    if not book:
        raise HTTPException(404, "Livro não encontrado.")
    if not reader:
        raise HTTPException(404, "Leitor ativo não encontrado.")
    active = db.scalar(select(func.count(Loan.id)).where(Loan.book_id == book.id, Loan.library_id == user.library_id,
                                                         Loan.returned_at.is_(None))) or 0
    if active >= book.total_copies:
        raise HTTPException(409, "Não há exemplares disponíveis.")
    loan = Loan(book_id=book.id, user_id=reader.id, library_id=user.library_id,
                loan_date=date.today(), due_date=data.due_date)
    db.add(loan)
    db.commit()
    db.refresh(loan)
    return as_loan(db, loan)


@app.post("/loans/{loan_id}/return", response_model=LoanOut)
def return_loan(loan_id: int, db: Db, user: Librarian):
    loan = db.scalar(select(Loan).where(Loan.id == loan_id, Loan.library_id == user.library_id))
    if not loan:
        raise HTTPException(404, "Empréstimo não encontrado.")
    if loan.returned_at:
        raise HTTPException(409, "Empréstimo já devolvido.")
    loan.returned_at = date.today()
    db.commit()
    db.refresh(loan)
    return as_loan(db, loan)


@app.get("/loans", response_model=list[LoanOut])
def loans(db: Db, user: Current, open_only: bool = False,
          limit: int = Query(default=100, ge=1, le=300), offset: int = Query(default=0, ge=0)):
    query = select(Loan).where(Loan.library_id == user.library_id)
    if user.role == "reader":
        query = query.where(Loan.user_id == user.id)
    elif user.role != "librarian":
        raise HTTPException(403, "Este perfil não tem acesso aos empréstimos.")
    if open_only:
        query = query.where(Loan.returned_at.is_(None))
    rows = db.scalars(query.order_by(Loan.loan_date.desc(), Loan.id.desc()).limit(limit).offset(offset)).all()
    return [as_loan(db, row) for row in rows]


@app.post("/library-requests", status_code=201)
def submit_library_request(data: LibraryRequestCreate, db: Db):
    if data.password != data.password_confirmation:
        raise HTTPException(422, "A confirmação da senha não confere.")
    if not data.terms_accepted or not data.privacy_acknowledged:
        raise HTTPException(422, "Aceite os Termos de Uso e confirme a ciência da Política de Privacidade.")
    email = str(data.applicant_email).strip().lower()
    if db.scalar(select(User.id).where(User.email == email)) or db.scalar(
            select(LibraryRegistrationRequest.id).where(LibraryRegistrationRequest.applicant_email == email,
                                                         LibraryRegistrationRequest.status == "pending")):
        raise HTTPException(409, "Já existe uma conta ou solicitação pendente para este e-mail.")
    status_token = secrets.token_urlsafe(32)
    now = datetime.now(timezone.utc)
    row = LibraryRegistrationRequest(
        institution_name=data.institution_name.strip(), institution_type=data.institution_type.strip(),
        institution_email=str(data.institution_email).lower() if data.institution_email else None,
        institution_phone=data.institution_phone.strip(), address=data.address.strip(), city=data.city.strip(),
        state=data.state.strip(), postal_code=data.postal_code, country=data.country.strip(), website=data.website,
        justification=data.justification.strip(), applicant_name=data.applicant_name.strip(),
        applicant_email=email, password_hash=hash_password(data.password),
        status_token_hash=hashlib.sha256(status_token.encode()).hexdigest(),
        terms_version=TERMS_VERSION, terms_accepted_at=now, privacy_version=PRIVACY_VERSION,
        privacy_acknowledged_at=now, status="pending")
    db.add(row)
    db.commit()
    return {"id": row.id, "status": row.status, "status_token": status_token}


@app.post("/library-requests/status")
def library_request_status(data: LibraryRequestStatusIn, db: Db):
    token_hash = hashlib.sha256(data.status_token.encode()).hexdigest()
    row = db.scalar(select(LibraryRegistrationRequest).where(LibraryRegistrationRequest.status_token_hash == token_hash))
    if not row:
        raise HTTPException(404, "Solicitação não encontrada.")
    result = {"status": row.status, "institution_name": row.institution_name,
              "decision_reason": row.decision_reason}
    if row.status == "approved":
        result["message"] = "Solicitação aprovada. Você já pode entrar como bibliotecário."
    elif row.status == "rejected":
        result["message"] = "Solicitação não aprovada. Consulte o motivo informado pela equipe AcervoVivo."
    else:
        result["message"] = "Solicitação recebida e aguardando análise."
    return result


@app.get("/admin/library-requests", response_model=list[LibraryRequestOut])
def pending_library_requests(db: Db, user: PlatformAdmin,
                             status: Literal["pending", "approved", "rejected"] = "pending",
                             limit: int = Query(default=100, ge=1, le=300), offset: int = Query(default=0, ge=0)):
    rows = db.scalars(select(LibraryRegistrationRequest).where(LibraryRegistrationRequest.status == status)
                      .order_by(LibraryRegistrationRequest.created_at).limit(limit).offset(offset)).all()
    return [request_out(row) for row in rows]


@app.post("/admin/library-requests/{request_id}/approve", response_model=LibraryRequestOut)
def approve_library_request(request_id: int, db: Db, user: PlatformAdmin):
    row = db.scalar(select(LibraryRegistrationRequest).where(LibraryRegistrationRequest.id == request_id).with_for_update())
    if not row:
        raise HTTPException(404, "Solicitação não encontrada.")
    if row.status != "pending":
        raise HTTPException(409, "Esta solicitação já foi analisada.")
    if row.applicant_email == user.email.lower():
        raise HTTPException(403, "O solicitante não pode aprovar a própria solicitação.")
    if not row.password_hash:
        raise HTTPException(409, "A solicitação não contém credencial pendente válida.")
    if db.scalar(select(User.id).where(User.email == row.applicant_email)):
        raise HTTPException(409, "Já existe uma conta com o e-mail do solicitante.")
    library = Institution(name=row.institution_name, phone=row.institution_phone,
                          email=row.institution_email, address=row.address, city=row.city,
                          state=row.state, postal_code=row.postal_code, country=row.country,
                          website=row.website, institution_type=row.institution_type)
    db.add(library)
    db.flush()
    librarian = User(name=row.applicant_name, email=row.applicant_email, phone=row.institution_phone,
                     password_hash=row.password_hash, role="librarian", active=True, library_id=library.id)
    db.add(librarian)
    db.flush()
    row.status = "approved"
    row.decided_by_user_id = user.id
    row.decided_at = datetime.now(timezone.utc)
    row.resulting_library_id = library.id
    row.resulting_user_id = librarian.id
    row.password_hash = None
    db.commit()
    db.refresh(row)
    return request_out(row)


@app.post("/admin/library-requests/{request_id}/reject", response_model=LibraryRequestOut)
def reject_library_request(request_id: int, data: LibraryRequestDecision, db: Db, user: PlatformAdmin):
    row = db.scalar(select(LibraryRegistrationRequest).where(LibraryRegistrationRequest.id == request_id).with_for_update())
    if not row:
        raise HTTPException(404, "Solicitação não encontrada.")
    if row.status != "pending":
        raise HTTPException(409, "Esta solicitação já foi analisada.")
    if row.applicant_email == user.email.lower():
        raise HTTPException(403, "O solicitante não pode rejeitar a própria solicitação.")
    row.status = "rejected"
    row.decided_by_user_id = user.id
    row.decided_at = datetime.now(timezone.utc)
    row.decision_reason = data.reason.strip() if data.reason else None
    row.password_hash = None
    db.commit()
    db.refresh(row)
    return request_out(row)
