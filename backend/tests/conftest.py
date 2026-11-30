import sys
from pathlib import Path
from sqlalchemy import create_engine, event
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

import pytest
from fastapi.testclient import TestClient
from app import main
from app.main import app


@pytest.fixture(scope="module")
def client():
    # In-memory isolation ensures the suite never connects to a production database.
    test_engine = create_engine("sqlite+pysqlite://", connect_args={"check_same_thread": False}, poolclass=StaticPool)

    @event.listens_for(test_engine, "connect")
    def enable_foreign_keys(connection, record):
        cursor = connection.cursor()
        cursor.execute("PRAGMA foreign_keys=ON")
        cursor.close()

    main.Base.metadata.create_all(test_engine)
    test_session = sessionmaker(bind=test_engine, autoflush=False, expire_on_commit=False)
    main.engine = test_engine
    main.SessionLocal = test_session
    with test_session() as db:
        db.add(main.Institution(id=1, name="Biblioteca Principal"))
        db.commit()
    with TestClient(app) as test_client:
        yield test_client
    test_engine.dispose()
