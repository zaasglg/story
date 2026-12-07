"""Assign unique short worker numbers and preserve the previous values in audit."""

import re
from datetime import UTC, datetime
from uuid import uuid4

import sqlalchemy as sa

from alembic import op

revision = "20261109_0051"
down_revision = "20261109_0050"
branch_labels = None
depends_on = None

profiles = sa.table(
    "employee_profiles",
    sa.column("id", sa.Uuid()),
    sa.column("user_id", sa.Uuid()),
    sa.column("employee_id", sa.String(64)),
    sa.column("created_at", sa.DateTime(timezone=True)),
)
users = sa.table("users", sa.column("id", sa.Uuid()), sa.column("role", sa.String(16)))
audit = sa.table(
    "audit_logs",
    sa.column("id", sa.Uuid()),
    sa.column("actor_role", sa.String(16)),
    sa.column("action", sa.String(96)),
    sa.column("entity_type", sa.String(96)),
    sa.column("entity_id", sa.Uuid()),
    sa.column("old_value", sa.JSON()),
    sa.column("new_value", sa.JSON()),
    sa.column("metadata", sa.JSON()),
    sa.column("created_at", sa.DateTime(timezone=True)),
    sa.column("succeeded", sa.Boolean()),
)


def _apply(connection, changes, action):
    # Temporary values avoid collisions while moving existing unique numbers.
    for identity, _, _ in changes:
        connection.execute(
            profiles.update()
            .where(profiles.c.id == identity)
            .values(employee_id=f"__numbering_{uuid4().hex}")
        )
    for identity, old, new in changes:
        connection.execute(
            profiles.update().where(profiles.c.id == identity).values(employee_id=new)
        )
        connection.execute(
            audit.insert().values(
                id=uuid4(),
                actor_role="SYSTEM",
                action=action,
                entity_type="employee_profile",
                entity_id=identity,
                old_value={"employee_id": old},
                new_value={"employee_id": new},
                metadata={"migration": revision},
                created_at=datetime.now(UTC),
                succeeded=True,
            )
        )


def upgrade() -> None:
    connection = op.get_bind()
    rows = connection.execute(
        sa.select(profiles.c.id, profiles.c.employee_id)
        .join(
            users,
            profiles.c.user_id == users.c.id,
        )
        .where(users.c.role == "WORKER")
        .order_by(profiles.c.created_at, profiles.c.id)
    ).all()
    worker_ids = {row.id for row in rows}
    used = set(
        connection.scalars(
            sa.select(profiles.c.employee_id).where(profiles.c.id.not_in(worker_ids))
        ).all()
    )
    assigned = {}
    # Preserve familiar WORKER-001 -> 001 when that number is available.
    for row in rows:
        match = re.fullmatch(r"WORKER-(\d+)", row.employee_id)
        if match and int(match[1]) > 0:
            number = f"{int(match[1]):03d}"
            if number not in used:
                assigned[row.id] = number
                used.add(number)
    candidate = 1
    for row in rows:
        if row.id in assigned:
            continue
        while f"{candidate:03d}" in used:
            candidate += 1
        assigned[row.id] = f"{candidate:03d}"
        used.add(assigned[row.id])
    changes = [
        (row.id, row.employee_id, assigned[row.id])
        for row in rows
        if row.employee_id != assigned[row.id]
    ]
    _apply(connection, changes, "EMPLOYEE_NUMBER_ASSIGNED")


def downgrade() -> None:
    connection = op.get_bind()
    events = connection.execute(
        sa.select(audit.c.entity_id, audit.c.old_value, audit.c.new_value).where(
            audit.c.action == "EMPLOYEE_NUMBER_ASSIGNED"
        )
    ).all()
    events = {row.entity_id: row for row in events}.values()
    current = dict(connection.execute(sa.select(profiles.c.id, profiles.c.employee_id)).all())
    changes = [
        (row.entity_id, current[row.entity_id], row.old_value["employee_id"])
        for row in events
        if current.get(row.entity_id) == row.new_value["employee_id"]
    ]
    changing = {identity for identity, _, _ in changes}
    occupied = {number for identity, number in current.items() if identity not in changing}
    if any(old in occupied for _, _, old in changes):
        raise RuntimeError("A previous employee number is in use; reconcile it before downgrade")
    _apply(connection, changes, "EMPLOYEE_NUMBER_RESTORED")
