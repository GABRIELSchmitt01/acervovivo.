import os
import uuid
from datetime import date, timedelta
import pytest
from sqlalchemy.exc import IntegrityError
from app import main
ADMIN_EMAIL = os.environ["BOOTSTRAP_LIBRARIAN_EMAIL"]
ADMIN_PASSWORD = os.environ["BOOTSTRAP_LIBRARIAN_PASSWORD"]
PLATFORM_ADMIN_EMAIL = os.environ["BOOTSTRAP_PLATFORM_ADMIN_EMAIL"]
PLATFORM_ADMIN_PASSWORD = os.environ["BOOTSTRAP_PLATFORM_ADMIN_PASSWORD"]

def token_for(client, email, password):
    response = client.post("/auth/login", json={"email": email, "password": password})
    assert response.status_code == 200, response.text
    return response.json()["access_token"]

def librarian_headers(client):
    return {"Authorization": f"Bearer {token_for(client, ADMIN_EMAIL, ADMIN_PASSWORD)}"}

def platform_admin_headers(client):
    return {"Authorization": f"Bearer {token_for(client, PLATFORM_ADMIN_EMAIL, PLATFORM_ADMIN_PASSWORD)}"}

def create_test_book(client, headers, suffix, copies=1):
    response = client.post("/books", headers=headers, json={
        "title": "Test book " + suffix, "author": "Test author",
        "total_copies": copies
    })
    assert response.status_code == 201, response.text
    return response.json()

def create_test_reader(client, headers, suffix):
    response = client.post("/users", headers=headers, json={
        "name": "Leitor de teste", "email": f"reader-{suffix}@example.com",
        "password": "Test-password-123", "registration_code": "TEST-" + suffix
    })
    assert response.status_code == 201, response.text
    return response.json()

def test_health(client):
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json()["status"] == "ok"

def test_librarian_can_create_book_reader_and_process_loan(client):
    admin_token = token_for(client, ADMIN_EMAIL, ADMIN_PASSWORD)
    admin = {"Authorization": f"Bearer {admin_token}"}
    suffix = uuid.uuid4().hex[:10]
    book_response = client.post("/books", headers=admin, json={
        "title": "Test book " + suffix, "author": "Test author",
        "isbn": None, "category": "Teste", "publication_year": 2024,
        "total_copies": 1, "publisher": "Teste", "description": "Livro para teste automatizado"
    })
    assert book_response.status_code == 201, book_response.text
    book_id = book_response.json()["id"]

    reader_email = f"reader-{suffix}@example.com"
    reader_password = "Test-password-123"
    reader_response = client.post("/users", headers=admin, json={
        "name": "Leitor de teste", "email": reader_email, "password": reader_password,
        "registration_code": "TEST-" + suffix, "role": "reader"
    })
    assert reader_response.status_code == 201, reader_response.text
    reader_id = reader_response.json()["id"]

    loan_response = client.post("/loans", headers=admin, json={
        "book_id": book_id, "user_id": reader_id,
        "due_date": (date.today() + timedelta(days=14)).isoformat()
    })
    assert loan_response.status_code == 201, loan_response.text
    loan_id = loan_response.json()["id"]

    available = client.get("/books", headers=admin)
    assert available.status_code == 200
    book = next(x for x in available.json() if x["id"] == book_id)
    assert book["available_copies"] == 0

    reader_token = token_for(client, reader_email, reader_password)
    reader_loans = client.get("/loans", headers={"Authorization": f"Bearer {reader_token}"})
    assert reader_loans.status_code == 200
    assert any(x["id"] == loan_id for x in reader_loans.json())

    returned = client.post(f"/loans/{loan_id}/return", headers=admin)
    assert returned.status_code == 200, returned.text
    assert returned.json()["returned_at"] is not None

    available_after = client.get("/books", headers=admin).json()
    book_after = next(x for x in available_after if x["id"] == book_id)
    assert book_after["available_copies"] == 1

def test_reader_cannot_create_book(client):
    admin_token = token_for(client, ADMIN_EMAIL, ADMIN_PASSWORD)
    suffix = uuid.uuid4().hex[:10]
    reader = client.post("/users", headers={"Authorization": f"Bearer {admin_token}"}, json={
        "name": "Leitor sem permissão", "email": f"{suffix}@example.com",
        "password": "Test-password-123", "role": "reader"
    })
    assert reader.status_code == 201
    reader_token = token_for(client, reader.json()["email"], "Test-password-123")
    response = client.post("/books", headers={"Authorization": f"Bearer {reader_token}"}, json={
        "title": "Não permitido", "author": "Teste", "total_copies": 1
    })
    assert response.status_code == 403

def test_reader_account_created_by_librarian_can_login_with_password_hash(client):
    headers = librarian_headers(client)
    suffix = uuid.uuid4().hex[:10]
    email = f"reader-login-{suffix}@example.com"
    password = "Reader-password-123"
    created = client.post("/users", headers=headers, json={
        "name": "Leitor com acesso", "email": email,
        "password": password, "registration_code": f"LOGIN-{suffix}",
    })

    assert created.status_code == 201, created.text
    reader = created.json()
    assert reader["role"] == "reader"
    assert reader["library_id"] is not None
    assert "password" not in reader and "password_hash" not in reader
    with main.SessionLocal() as db:
        stored = db.get(main.User, reader["id"])
        assert stored is not None
        assert stored.password_hash != password
        assert main.verify_password(password, stored.password_hash)

    login = client.post("/auth/login", json={"email": email, "password": password})
    assert login.status_code == 200, login.text
    assert login.json()["user"]["role"] == "reader"
    assert login.json()["user"]["library_id"] == reader["library_id"]

    wrong_password = client.post("/auth/login", json={
        "email": email, "password": "Wrong-password-123",
    })
    assert wrong_password.status_code == 401

def test_book_with_returned_loan_history_cannot_be_deleted(client):
    admin = librarian_headers(client)
    suffix = uuid.uuid4().hex[:10]
    book = create_test_book(client, admin, suffix)
    reader = create_test_reader(client, admin, suffix)
    loan = client.post("/loans", headers=admin, json={
        "book_id": book["id"], "user_id": reader["id"],
        "due_date": (date.today() + timedelta(days=14)).isoformat()
    })
    assert loan.status_code == 201, loan.text
    loan_id = loan.json()["id"]
    returned = client.post(f"/loans/{loan_id}/return", headers=admin)
    assert returned.status_code == 200, returned.text

    deleted = client.delete(f"/books/{book['id']}", headers=admin)

    assert deleted.status_code == 409
    assert "histórico" in deleted.json()["detail"]
    history = client.get("/loans", headers=admin)
    assert any(item["id"] == loan_id for item in history.json())
    assert client.get(f"/books/{book['id']}", headers=admin).status_code == 200

def test_book_with_open_loan_cannot_be_deleted(client):
    admin = librarian_headers(client)
    suffix = uuid.uuid4().hex[:10]
    book = create_test_book(client, admin, suffix)
    reader = create_test_reader(client, admin, suffix)
    loan = client.post("/loans", headers=admin, json={
        "book_id": book["id"], "user_id": reader["id"],
        "due_date": (date.today() + timedelta(days=14)).isoformat()
    })
    assert loan.status_code == 201, loan.text

    deleted = client.delete(f"/books/{book['id']}", headers=admin)

    assert deleted.status_code == 409
    assert "empréstimo em aberto" in deleted.json()["detail"]
    history = client.get("/loans", headers=admin)
    assert any(item["id"] == loan.json()["id"] for item in history.json())
    assert client.get(f"/books/{book['id']}", headers=admin).status_code == 200

def test_book_total_copies_cannot_drop_below_open_loans(client):
    admin = librarian_headers(client)
    suffix = uuid.uuid4().hex[:10]
    book = create_test_book(client, admin, suffix, copies=1)
    reader = create_test_reader(client, admin, suffix)
    loan = client.post("/loans", headers=admin, json={
        "book_id": book["id"], "user_id": reader["id"],
        "due_date": (date.today() + timedelta(days=14)).isoformat()
    })
    assert loan.status_code == 201, loan.text

    update = client.put(f"/books/{book['id']}", headers=admin, json={
        "title": book["title"], "author": book["author"],
        "isbn": None, "category": None, "publication_year": None,
        "total_copies": 0, "publisher": None, "description": None
    })

    assert update.status_code == 409
    assert "empréstimo(s) em aberto" in update.json()["detail"]
    assert client.get(f"/books/{book['id']}", headers=admin).json()["total_copies"] == 1

def test_reader_endpoint_rejects_librarian_role_without_echoing_password(client):
    admin = librarian_headers(client)
    password = "Secret-password-that-must-not-echo"
    response = client.post("/users", headers=admin, json={
        "name": "Tentativa de bibliotecário",
        "email": f"role-{uuid.uuid4().hex[:10]}@example.com",
        "password": password,
        "role": "librarian"
    })

    assert response.status_code == 422
    assert password not in response.text


def submit_request(client, suffix):
    return client.post("/library-requests", json={
        "institution_name": "Biblioteca " + suffix,
        "institution_type": "Comunitária",
        "institution_email": None,
        "institution_phone": "+55 11 5555-1234",
        "address": "Rua das Flores, 123",
        "city": "São Paulo",
        "state": "SP",
        "postal_code": "01000-000",
        "country": "Brasil",
        "website": None,
        "justification": "Solicitamos acesso para organizar o acervo comunitário.",
        "applicant_name": "Responsável da Biblioteca",
        "applicant_email": f"{suffix}@example.com",
        "password": "Safe-password-123",
        "password_confirmation": "Safe-password-123",
        "terms_accepted": True,
        "privacy_acknowledged": True,
        "role": "platform_admin",
    })


def test_library_request_requires_terms_and_stays_pending(client):
    payload = submit_request(client, uuid.uuid4().hex[:10]).json()
    assert payload["status"] == "pending"
    assert payload["status_token"]
    assert "password" not in payload

    status = client.post("/library-requests/status", json={"status_token": payload["status_token"]})
    assert status.status_code == 200
    assert status.json()["status"] == "pending"

    blocked = client.post("/admin/library-requests/1/approve", headers=librarian_headers(client))
    assert blocked.status_code == 403
    assert client.get("/admin/library-requests", headers=librarian_headers(client)).status_code == 403


def test_library_request_requires_both_consents_and_matching_password(client):
    missing = submit_request(client, uuid.uuid4().hex[:10]).json()
    # Submit using an unchecked consent is rejected server-side.
    payload = {
        "institution_name": "Biblioteca Sem Aceite", "institution_type": "Pública",
        "institution_phone": "551155551234", "address": "Rua das Flores, 123",
        "city": "São Paulo", "state": "SP", "country": "Brasil",
        "justification": "Pedido de teste com aceite ausente.", "applicant_name": "Pessoa Teste",
        "applicant_email": f"unchecked-{uuid.uuid4().hex[:10]}@example.com",
        "password": "Safe-password-123", "password_confirmation": "Safe-password-123",
        "terms_accepted": False, "privacy_acknowledged": True,
    }
    response = client.post("/library-requests", json=payload)
    assert response.status_code == 422
    payload["terms_accepted"] = True
    payload["password_confirmation"] = "different-password"
    response = client.post("/library-requests", json=payload)
    assert response.status_code == 422
    assert "different-password" not in response.text
    assert missing["status"] == "pending"


def test_platform_admin_approves_request_and_creates_institutional_librarian(client):
    suffix = uuid.uuid4().hex[:10]
    submitted = submit_request(client, suffix)
    assert submitted.status_code == 201
    request_id = submitted.json()["id"]
    token = submitted.json()["status_token"]
    assert client.post("/auth/login", json={"email": f"{suffix}@example.com", "password": "Safe-password-123"}).status_code == 401

    pending = client.get("/admin/library-requests", headers=platform_admin_headers(client))
    item = next(item for item in pending.json() if item["id"] == request_id)
    assert item["terms_version"]
    assert item["terms_accepted_at"]
    assert item["privacy_version"]
    assert item["privacy_acknowledged_at"]
    assert "password_hash" not in item and "status_token_hash" not in item

    approved = client.post(f"/admin/library-requests/{request_id}/approve", headers=platform_admin_headers(client))
    assert approved.status_code == 200
    assert approved.json()["status"] == "approved"
    assert approved.json()["resulting_library_id"] if "resulting_library_id" in approved.json() else True
    assert client.post("/library-requests/status", json={"status_token": token}).json()["status"] == "approved"
    login = client.post("/auth/login", json={"email": f"{suffix}@example.com", "password": "Safe-password-123"})
    assert login.status_code == 200
    assert login.json()["user"]["role"] == "librarian"
    assert login.json()["user"]["library_id"] == approved.json()["resulting_library_id"]


def test_platform_admin_can_reject_and_applicant_sees_reason(client):
    suffix = uuid.uuid4().hex[:10]
    submitted = submit_request(client, suffix)
    request_id = submitted.json()["id"]
    token = submitted.json()["status_token"]
    response = client.post(f"/admin/library-requests/{request_id}/reject",
                           headers=platform_admin_headers(client), json={"reason": "Dados institucionais incompletos."})
    assert response.status_code == 200
    assert response.json()["status"] == "rejected"
    status = client.post("/library-requests/status", json={"status_token": token})
    assert status.json()["status"] == "rejected"
    assert status.json()["decision_reason"] == "Dados institucionais incompletos."
    assert client.post("/auth/login", json={"email": f"{suffix}@example.com", "password": "Safe-password-123"}).status_code == 401


def test_library_data_isolation_and_platform_admin_role_boundaries(client):
    first_suffix, second_suffix = uuid.uuid4().hex[:10], uuid.uuid4().hex[:10]
    first_request = submit_request(client, first_suffix).json()
    second_request = submit_request(client, second_suffix).json()
    for request_id in (first_request["id"], second_request["id"]):
        response = client.post(f"/admin/library-requests/{request_id}/approve", headers=platform_admin_headers(client))
        assert response.status_code == 200

    first_token = token_for(client, f"{first_suffix}@example.com", "Safe-password-123")
    second_token = token_for(client, f"{second_suffix}@example.com", "Safe-password-123")
    first_headers = {"Authorization": f"Bearer {first_token}"}
    second_headers = {"Authorization": f"Bearer {second_token}"}
    book = client.post("/books", headers=first_headers, json={"title": "Livro isolado", "author": "Autora"})
    assert book.status_code == 201
    assert client.get("/books", headers=second_headers).json() == []
    assert client.get(f"/books/{book.json()['id']}", headers=second_headers).status_code == 404
    assert client.put(f"/books/{book.json()['id']}", headers=second_headers,
                      json={"title": "Alterado", "author": "Autora"}).status_code == 404
    assert client.delete(f"/books/{book.json()['id']}", headers=second_headers).status_code == 404

    first_reader = client.post("/users", headers=first_headers, json={
        "name": "Leitor da primeira", "email": f"reader-{first_suffix}@example.com",
        "password": "Safe-password-123", "registration_code": "MATRICULA-COMUM",
    })
    second_reader = client.post("/users", headers=second_headers, json={
        "name": "Leitor da segunda", "email": f"reader-{second_suffix}@example.com",
        "password": "Safe-password-123", "registration_code": "MATRICULA-COMUM",
    })
    assert first_reader.status_code == second_reader.status_code == 201
    assert [u["id"] for u in client.get("/users", headers=second_headers).json()] == [second_reader.json()["id"]]
    cross_tenant_loan = client.post("/loans", headers=second_headers, json={
        "book_id": book.json()["id"], "user_id": second_reader.json()["id"],
        "due_date": (date.today() + timedelta(days=10)).isoformat(),
    })
    assert cross_tenant_loan.status_code == 404
    second_library_id = client.get("/auth/me", headers=second_headers).json()["library_id"]
    with main.SessionLocal() as db:
        db.add(main.Loan(book_id=book.json()["id"], user_id=second_reader.json()["id"],
                    library_id=second_library_id, loan_date=date.today(),
                    due_date=date.today() + timedelta(days=10)))
        with pytest.raises(IntegrityError):
            db.flush()
        db.rollback()

    admin_reader_creation = client.post("/users", headers=platform_admin_headers(client), json={
        "name": "Tentativa", "email": f"cannot-{uuid.uuid4().hex[:10]}@example.com",
        "password": "Safe-password-123", "role": "reader",
    })
    assert admin_reader_creation.status_code == 403
