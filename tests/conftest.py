import os
import secrets

import pytest
from alembic.config import Config
from fastapi.testclient import TestClient

from alembic import command

# Never connect tests to the developer's .env database.
os.environ["DATABASE_URL"] = "sqlite://"
os.environ["SECRET_KEY"] = secrets.token_urlsafe(48)
os.environ["COOKIE_SECURE"] = "false"
# Keep the deterministic simulated flow even if the developer's .env enables sandbox.
os.environ["PAYMENT_MODE"] = "mock"
os.environ["REFUND_HOLD_HOURS"] = "72"

from app.core.config import ROOT, get_settings  # noqa: E402
from app.core.database import get_engine  # noqa: E402
from app.main import create_app  # noqa: E402


@pytest.fixture
def database(tmp_path, monkeypatch):
    monkeypatch.setenv("DATABASE_URL", f"sqlite:///{tmp_path / 'test.db'}")
    get_settings.cache_clear()
    get_engine.cache_clear()
    command.upgrade(Config(str(ROOT / "alembic.ini")), "head")
    engine = get_engine()
    yield engine
    engine.dispose()
    get_engine.cache_clear()
    get_settings.cache_clear()


@pytest.fixture
def client(database):
    with TestClient(create_app()) as client:
        yield client


def csrf_headers(client):
    response = client.get("/api/v1/auth/csrf")
    assert response.status_code == 200
    return {"X-CSRF-Token": response.json()["csrf_token"]}


_verification_codes: dict[tuple[str, str], str] = {}


@pytest.fixture(autouse=True)
def capture_verification_codes(monkeypatch):
    from app.routers import auth as auth_router

    _verification_codes.clear()

    def fake_send(email: str, code: str, purpose: str) -> None:
        _verification_codes[(email.lower(), purpose)] = code

    monkeypatch.setattr(auth_router, "send_verification_code_background", fake_send)
    yield


def latest_code(email: str, purpose: str = "register") -> str:
    code = _verification_codes.get((email.lower(), purpose))
    assert code, f"no {purpose} verification code was dispatched to {email}"
    return code


def register(client, **overrides):
    payload = {
        "email": "customer@example.com",
        "password": "ExamplePassword123!",
        "name": "Nguyễn Lê Văn Dũng",
        **overrides,
    }
    response = client.post("/api/v1/auth/register", json=payload, headers=csrf_headers(client))
    if response.status_code != 202:
        return response
    return client.post(
        "/api/v1/auth/register/verify",
        json={"email": payload["email"], "code": latest_code(payload["email"])},
        headers=csrf_headers(client),
    )


def login(client, **overrides):
    return client.post(
        "/api/v1/auth/login",
        json={"email": "customer@example.com", "password": "ExamplePassword123!", **overrides},
        headers=csrf_headers(client),
    )
