"""Approved leave, sick leave and days off."""

import sqlalchemy as sa

from alembic import op

revision = "20261109_0050"
down_revision = "20261106_0049"
branch_labels = None
depends_on = None


def upgrade():
    op.create_table(
        "employee_absences",
        sa.Column("id", sa.Uuid(), primary_key=True),
        sa.Column(
            "worker_user_id",
            sa.Uuid(),
            sa.ForeignKey("users.id", ondelete="RESTRICT"),
            nullable=False,
        ),
        sa.Column("kind", sa.String(16), nullable=False),
        sa.Column("date_from", sa.Date(), nullable=False),
        sa.Column("date_to", sa.Date(), nullable=False),
        sa.Column("comment", sa.Text()),
        sa.Column(
            "created_by", sa.Uuid(), sa.ForeignKey("users.id", ondelete="RESTRICT"), nullable=False
        ),
        sa.Column(
            "updated_by", sa.Uuid(), sa.ForeignKey("users.id", ondelete="RESTRICT"), nullable=False
        ),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("archived_at", sa.DateTime(timezone=True)),
        sa.CheckConstraint("date_to >= date_from", name="ck_employee_absences_dates"),
        sa.CheckConstraint(
            "kind IN ('VACATION', 'SICK_LEAVE', 'DAY_OFF')", name="ck_employee_absences_kind"
        ),
    )
    op.create_index(
        "ix_employee_absences_worker_dates",
        "employee_absences",
        ["worker_user_id", "date_from", "date_to"],
    )


def downgrade():
    op.drop_table("employee_absences")
