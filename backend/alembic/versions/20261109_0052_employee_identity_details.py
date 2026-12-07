"""Encrypted employee identity-document details."""

import sqlalchemy as sa

from alembic import op

revision = "20261109_0052"
down_revision = "20261109_0051"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column(
        "employee_private_data", sa.Column("identity_details_encrypted", sa.Text(), nullable=True)
    )


def downgrade() -> None:
    op.drop_column("employee_private_data", "identity_details_encrypted")
