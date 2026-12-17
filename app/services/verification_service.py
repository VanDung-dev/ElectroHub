import hashlib
import hmac
import json
import secrets
from datetime import UTC, datetime, timedelta
from typing import Literal

from fastapi import HTTPException
from sqlalchemy import delete, select, update
from sqlalchemy.orm import Session

from app.core.config import get_settings
from app.models.verification import VerificationCode

Purpose = Literal["register", "reset"]

CODE_TTL_MINUTES = 10
RESEND_COOLDOWN_SECONDS = 30
MAX_ATTEMPTS = 5

INVALID_CODE_MESSAGE = "Mã xác thực không đúng hoặc đã hết hạn. Vui lòng yêu cầu mã mới."


def _now() -> datetime:
    return datetime.now(UTC).replace(tzinfo=None)


def _code_hash(email: str, purpose: Purpose, code: str) -> str:
    secret = get_settings().secret_key.get_secret_value().encode()
    message = f"otp:{purpose}:{email.lower()}:{code}".encode()
    return hmac.new(secret, message, hashlib.sha256).hexdigest()


def generate_code() -> str:
    return f"{secrets.randbelow(1_000_000):06d}"


def _latest_code(db: Session, email: str, purpose: Purpose) -> VerificationCode | None:
    return db.scalar(
        select(VerificationCode)
        .where(
            VerificationCode.email == email,
            VerificationCode.purpose == purpose,
            VerificationCode.consumed_at.is_(None),
        )
        .order_by(VerificationCode.id.desc())
    )


def issue_code(
    db: Session,
    email: str,
    purpose: Purpose,
    payload: dict | None = None,
) -> str:
    email = email.lower()
    now = _now()
    latest = _latest_code(db, email, purpose)
    if latest is not None and latest.created_at is not None:
        waited = (now - latest.created_at).total_seconds()
        if waited < RESEND_COOLDOWN_SECONDS:
            remaining = int(RESEND_COOLDOWN_SECONDS - waited) + 1
            raise HTTPException(
                429,
                f"Vui lòng chờ {remaining} giây trước khi yêu cầu mã xác thực mới.",
            )

    db.execute(
        delete(VerificationCode).where(VerificationCode.created_at < now - timedelta(days=1))
    )
    db.execute(
        update(VerificationCode)
        .where(
            VerificationCode.email == email,
            VerificationCode.purpose == purpose,
            VerificationCode.consumed_at.is_(None),
        )
        .values(consumed_at=now)
    )
    code = generate_code()
    db.add(
        VerificationCode(
            email=email,
            purpose=purpose,
            code_hash=_code_hash(email, purpose, code),
            payload=json.dumps(payload, ensure_ascii=False) if payload else None,
            attempts=0,
            expires_at=now + timedelta(minutes=CODE_TTL_MINUTES),
            created_at=now,
        )
    )
    db.commit()
    return code


def verify_code(db: Session, email: str, purpose: Purpose, code: str) -> dict:
    email = email.lower()
    now = _now()
    record = _latest_code(db, email, purpose)
    if record is None or record.expires_at <= now:
        if record is not None:
            record.consumed_at = now
            db.commit()
        raise HTTPException(400, INVALID_CODE_MESSAGE)

    if record.attempts >= MAX_ATTEMPTS:
        record.consumed_at = now
        db.commit()
        raise HTTPException(429, "Bạn đã nhập sai quá nhiều lần. Vui lòng yêu cầu mã mới.")

    record.attempts += 1
    if not hmac.compare_digest(record.code_hash, _code_hash(email, purpose, code)):
        db.commit()
        remaining = MAX_ATTEMPTS - record.attempts
        raise HTTPException(400, f"Mã xác thực không đúng. Bạn còn {remaining} lần thử.")

    record.consumed_at = now
    db.commit()
    if not record.payload:
        return {}
    try:
        payload = json.loads(record.payload)
    except (TypeError, ValueError):
        return {}
    return payload if isinstance(payload, dict) else {}
