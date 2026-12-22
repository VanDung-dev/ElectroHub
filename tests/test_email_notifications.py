from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models.user import User
from app.services import email_service
from tests.conftest import csrf_headers, latest_code, login, register
from tests.test_orders import add_to_cart, checkout, make_product, signed_in

REGISTER_DATA = {
    "email": "otp_user@example.com",
    "password": "ExamplePassword123!",
    "name": "Người dùng OTP",
}


def make_admin(client, database, email="admin@example.com"):
    register(client, email=email, name="Quản trị")
    with Session(database) as db:
        db.scalar(select(User).where(User.email == email)).role = "admin"
        db.commit()
    assert login(client, email=email).status_code == 200
    return csrf_headers(client)


def test_registration_needs_the_six_digit_email_code(client, database):
    headers = csrf_headers(client)
    response = client.post("/api/v1/auth/register", json=REGISTER_DATA, headers=headers)
    assert response.status_code == 202
    assert response.json()["email"] == REGISTER_DATA["email"]
    assert response.json()["expires_in_minutes"] == 10

    with Session(database) as db:
        assert db.scalar(select(User).where(User.email == REGISTER_DATA["email"])) is None

    code = latest_code(REGISTER_DATA["email"])
    wrong = "000001" if code != "000001" else "000002"
    rejected = client.post(
        "/api/v1/auth/register/verify",
        json={"email": REGISTER_DATA["email"], "code": wrong},
        headers=csrf_headers(client),
    )
    assert rejected.status_code == 400
    assert "không đúng" in rejected.json()["detail"]

    verified = client.post(
        "/api/v1/auth/register/verify",
        json={"email": REGISTER_DATA["email"], "code": code},
        headers=csrf_headers(client),
    )
    assert verified.status_code == 201
    assert verified.json()["email"] == REGISTER_DATA["email"]
    assert login(client, email=REGISTER_DATA["email"]).status_code == 200


def test_registration_code_resend_is_rate_limited(client):
    headers = csrf_headers(client)
    first = client.post("/api/v1/auth/register", json=REGISTER_DATA, headers=headers)
    assert first.status_code == 202
    again = client.post("/api/v1/auth/register", json=REGISTER_DATA, headers=csrf_headers(client))
    assert again.status_code == 429
    assert "Vui lòng chờ" in again.json()["detail"]


def test_password_reset_uses_email_code_and_replaces_the_password(client):
    assert register(client, email="forgot_user@example.com").status_code == 201

    unknown = client.post(
        "/api/v1/auth/password/forgot",
        json={"email": "nobody@example.com"},
        headers=csrf_headers(client),
    )
    assert unknown.status_code == 200
    assert "Nếu email tồn tại" in unknown.json()["detail"]

    sent = client.post(
        "/api/v1/auth/password/forgot",
        json={"email": "forgot_user@example.com"},
        headers=csrf_headers(client),
    )
    assert sent.status_code == 200
    code = latest_code("forgot_user@example.com", "reset")

    reset = client.post(
        "/api/v1/auth/password/reset",
        json={
            "email": "forgot_user@example.com",
            "code": code,
            "new_password": "BrandNewPassword456!",
        },
        headers=csrf_headers(client),
    )
    assert reset.status_code == 200
    assert login(client, email="forgot_user@example.com").status_code == 401

    renewed = login(client, email="forgot_user@example.com", password="BrandNewPassword456!")
    assert renewed.status_code == 200


def test_admin_status_update_emails_the_customer(client, database, monkeypatch):
    sent = []

    def fake_send_smtp(to_email, subject, text_content, html_content=None):
        sent.append((to_email, subject, text_content))
        return True

    monkeypatch.setattr(email_service, "send_smtp_message", fake_send_smtp)

    product_id = make_product(database)
    headers = signed_in(client, email="buyer@example.com")
    assert add_to_cart(client, product_id, 1, headers).status_code == 200
    code = checkout(client, headers).json()["code"]
    paid = client.post(
        f"/api/v1/payments/orders/{code}/simulate", json={"result": "paid"}, headers=headers
    )
    assert paid.status_code == 200

    admin_headers = make_admin(client, database)
    updated = client.patch(
        f"/api/v1/admin/orders/{code}",
        json={"status": "confirmed"},
        headers=admin_headers,
    )
    assert updated.status_code == 200
    assert any(
        to_email == "buyer@example.com"
        and code in subject
        and "Đã xác nhận" in subject
        and "Đã xác nhận" in text
        for to_email, subject, text in sent
    )


def test_customer_cancel_emails_the_customer(client, database, monkeypatch):
    sent = []

    def fake_send_smtp(to_email, subject, text_content, html_content=None):
        sent.append((to_email, subject, text_content))
        return True

    monkeypatch.setattr(email_service, "send_smtp_message", fake_send_smtp)

    product_id = make_product(database)
    headers = signed_in(client, email="canceller@example.com")
    assert add_to_cart(client, product_id, 1, headers).status_code == 200
    code = checkout(client, headers).json()["code"]

    cancelled = client.post(
        f"/api/v1/orders/{code}/cancel",
        json={"reason": "Đổi ý"},
        headers=csrf_headers(client),
    )
    assert cancelled.status_code == 200
    assert cancelled.json()["status"] == "cancelled"
    assert any(
        to_email == "canceller@example.com" and "Đã hủy" in subject for to_email, subject, _ in sent
    )
