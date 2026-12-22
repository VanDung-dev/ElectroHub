from datetime import UTC, datetime

from sqlalchemy import CheckConstraint, DateTime, Integer, String, Unicode, UnicodeText
from sqlalchemy.dialects.mssql import DATETIME2
from sqlalchemy.orm import Mapped, mapped_column

from app.core.database import Base


class VerificationCode(Base):
    __tablename__ = "verification_codes"
    __table_args__ = (CheckConstraint("purpose IN ('register', 'reset')", name="purpose"),)

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    email: Mapped[str] = mapped_column(Unicode(254), index=True)
    purpose: Mapped[str] = mapped_column(String(16), index=True)
    code_hash: Mapped[str] = mapped_column(String(64))
    payload: Mapped[str | None] = mapped_column(UnicodeText, nullable=True)
    attempts: Mapped[int] = mapped_column(Integer, default=0)
    expires_at: Mapped[datetime] = mapped_column(DateTime().with_variant(DATETIME2(), "mssql"))
    created_at: Mapped[datetime] = mapped_column(
        DateTime().with_variant(DATETIME2(), "mssql"),
        default=lambda: datetime.now(UTC).replace(tzinfo=None),
    )
    consumed_at: Mapped[datetime | None] = mapped_column(
        DateTime().with_variant(DATETIME2(), "mssql"), nullable=True
    )
