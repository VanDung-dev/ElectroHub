"""Store one-time email verification codes for registration and password reset."""

import sqlalchemy as sa
from sqlalchemy.dialects.mssql import DATETIME2

from alembic import op

revision = "0016_verification_codes"
down_revision = "0015_user_block"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_table(
        "verification_codes",
        sa.Column("id", sa.Integer(), autoincrement=True, nullable=False),
        sa.Column("email", sa.Unicode(254), nullable=False),
        sa.Column("purpose", sa.String(16), nullable=False),
        sa.Column("code_hash", sa.String(64), nullable=False),
        sa.Column("payload", sa.UnicodeText(), nullable=True),
        sa.Column("attempts", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("expires_at", sa.DateTime().with_variant(DATETIME2(), "mssql"), nullable=False),
        sa.Column("created_at", sa.DateTime().with_variant(DATETIME2(), "mssql"), nullable=False),
        sa.Column("consumed_at", sa.DateTime().with_variant(DATETIME2(), "mssql"), nullable=True),
        sa.CheckConstraint(
            "purpose IN ('register', 'reset')", name="ck_verification_codes_purpose"
        ),
        sa.PrimaryKeyConstraint("id", name="pk_verification_codes"),
    )
    op.create_index("ix_verification_codes_email", "verification_codes", ["email"], unique=False)
    op.create_index(
        "ix_verification_codes_purpose", "verification_codes", ["purpose"], unique=False
    )


def downgrade() -> None:
    op.drop_index("ix_verification_codes_purpose", table_name="verification_codes")
    op.drop_index("ix_verification_codes_email", table_name="verification_codes")
    op.drop_table("verification_codes")
