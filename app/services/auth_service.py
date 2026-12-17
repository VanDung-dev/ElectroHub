from typing import Literal

from fastapi import HTTPException
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.security import hash_password, verify_password
from app.models.newsletter import NewsletterSubscriber
from app.models.user import User
from app.schemas.auth import LoginRequest, RegisterRequest
from app.services import verification_service

DUMMY_PASSWORD_HASH = hash_password("unused-password")


def create_user(
    db: Session, data: RegisterRequest, *, role: Literal["admin", "staff", "customer"] = "customer"
) -> User:
    email_clean = str(data.email).lower()
    user = User(
        email=email_clean,
        password_hash=hash_password(data.password.get_secret_value()),
        name=data.name,
        role=role,
    )
    db.add(user)
    if getattr(data, "is_subscribed_newsletter", False):
        sub = db.scalar(
            select(NewsletterSubscriber).where(NewsletterSubscriber.email == email_clean)
        )
        if not sub:
            db.add(NewsletterSubscriber(email=email_clean))
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(409, "Email đã được sử dụng") from None
    db.refresh(user)
    return user


def request_registration_code(db: Session, data: RegisterRequest) -> str:
    """Send a 6-digit code; the account is only created after verification."""
    email_clean = str(data.email).lower()
    if db.scalar(select(User.id).where(User.email == email_clean)) is not None:
        raise HTTPException(409, "Email đã được sử dụng")
    payload = {
        "name": data.name,
        "password_hash": hash_password(data.password.get_secret_value()),
        "is_subscribed_newsletter": bool(data.is_subscribed_newsletter),
    }
    return verification_service.issue_code(db, email_clean, "register", payload)


def verify_registration(db: Session, email: str, code: str) -> User:
    email_clean = email.lower()
    payload = verification_service.verify_code(db, email_clean, "register", code)
    if not payload.get("password_hash") or not payload.get("name"):
        raise HTTPException(400, verification_service.INVALID_CODE_MESSAGE)
    if db.scalar(select(User.id).where(User.email == email_clean)) is not None:
        raise HTTPException(409, "Email đã được sử dụng")

    user = User(
        email=email_clean,
        password_hash=payload["password_hash"],
        name=payload["name"],
        role="customer",
    )
    db.add(user)
    if payload.get("is_subscribed_newsletter"):
        sub = db.scalar(
            select(NewsletterSubscriber).where(NewsletterSubscriber.email == email_clean)
        )
        if not sub:
            db.add(NewsletterSubscriber(email=email_clean))
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(409, "Email đã được sử dụng") from None
    db.refresh(user)
    return user


def request_password_reset_code(db: Session, email: str) -> str | None:
    """Return a code only when the account exists; callers always answer the same way."""
    email_clean = email.lower()
    user = db.scalar(select(User).where(User.email == email_clean))
    if user is None or user.is_blocked:
        return None
    return verification_service.issue_code(db, email_clean, "reset", {"user_id": user.id})


def reset_password(db: Session, email: str, code: str, new_password: str) -> None:
    email_clean = email.lower()
    payload = verification_service.verify_code(db, email_clean, "reset", code)
    user = db.get(User, int(payload.get("user_id") or 0))
    if user is None or user.email.lower() != email_clean or user.is_blocked:
        raise HTTPException(400, verification_service.INVALID_CODE_MESSAGE)
    user.password_hash = hash_password(new_password)
    db.commit()


def authenticate(db: Session, data: LoginRequest) -> User:
    user = db.scalar(select(User).where(User.email == str(data.email)))
    # Keep the bcrypt cost for unknown emails to avoid a cheap account timing probe.
    password_hash = user.password_hash if user else DUMMY_PASSWORD_HASH
    if not verify_password(data.password.get_secret_value(), password_hash) or user is None:
        raise HTTPException(401, "Email hoặc mật khẩu không đúng")
    if user.is_blocked:
        raise HTTPException(403, "Tài khoản của bạn đã bị khóa. Vui lòng liên hệ quản trị viên.")
    return user
