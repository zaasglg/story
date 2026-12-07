import importlib.util
from pathlib import Path

from alembic.migration import MigrationContext
from alembic.operations import Operations
from conftest import login
from sqlalchemy import select
from test_operations_api import auth

from backend.identity.models import AuditLog, EmployeeProfile, User, UserRole

spec = importlib.util.spec_from_file_location(
    "employee_numbers_migration",
    Path(__file__).parents[1] / "alembic/versions/20261109_0051_numeric_employee_ids.py",
)
assert spec and spec.loader
migration = importlib.util.module_from_spec(spec)
spec.loader.exec_module(migration)


async def create(context, headers, suffix, employee_id=None):
    data = {"full_name": f"Employee {suffix}", "phone": f"+770712340{suffix:02d}"}
    if employee_id is not None:
        data["employee_id"] = employee_id
    response = await context.client.post("/api/v1/admin/workers", headers=headers, json=data)
    assert response.status_code == 201, response.text
    return response.json()


async def test_automatic_numbers_are_unique_and_archived_numbers_are_not_reused(context):
    headers = auth(await login(context, UserRole.ADMIN))
    first = await create(context, headers, 1)
    second = await create(context, headers, 2)
    assert first["employee_id"] == "001"
    assert second["employee_id"] == "002"
    removed = await context.client.delete(f"/api/v1/admin/workers/{first['id']}", headers=headers)
    assert removed.status_code == 204, removed.text
    third = await create(context, headers, 3)
    assert third["employee_id"] == "003"


async def test_short_ids_skip_numbers_reserved_by_other_roles_and_older_clients(context):
    headers = auth(await login(context, UserRole.ADMIN))
    async with context.database.session_factory() as session:
        master = await session.scalar(
            select(EmployeeProfile)
            .join(User, User.id == EmployeeProfile.user_id)
            .where(User.role == UserRole.MASTER)
        )
        master.employee_id = "001"
        await session.commit()
    await create(context, headers, 4, "CUSTOM-ID")
    worker = await create(context, headers, 5)
    assert worker["employee_id"] == "002"


async def test_migration_assigns_short_ids_with_audit_and_preserves_user_identity(context):
    headers = auth(await login(context, UserRole.ADMIN))
    await create(context, headers, 6, "EMP-101")
    await create(context, headers, 7, "234234")
    async with context.database.session_factory() as session:
        worker = await session.scalar(
            select(User).where(User.role == UserRole.WORKER).order_by(User.created_at)
        )
        profile = await session.scalar(
            select(EmployeeProfile).where(EmployeeProfile.user_id == worker.id)
        )
        profile.employee_id = "WORKER-001"
        original_worker_id = worker.id
        credentials = (worker.phone, worker.password_hash, worker.auth_version)
        await session.commit()
        before = dict(
            (await session.execute(select(EmployeeProfile.id, EmployeeProfile.employee_id))).all()
        )

    def upgrade(connection):
        with Operations.context(MigrationContext.configure(connection)):
            migration.upgrade()

    async with context.database.engine.begin() as connection:
        await connection.run_sync(upgrade)
    async with context.database.session_factory() as session:
        worker = await session.get(User, original_worker_id)
        assert (worker.phone, worker.password_hash, worker.auth_version) == credentials
        rows = (
            (
                await session.execute(
                    select(EmployeeProfile)
                    .join(User, User.id == EmployeeProfile.user_id)
                    .where(User.role == UserRole.WORKER)
                )
            )
            .scalars()
            .all()
        )
        assert {row.employee_id for row in rows} == {"001", "002", "003"}
        assert next(row for row in rows if row.user_id == original_worker_id).employee_id == "001"
        events = (
            await session.scalars(
                select(AuditLog).where(AuditLog.action == "EMPLOYEE_NUMBER_ASSIGNED")
            )
        ).all()
        assert len(events) == 3

    def downgrade(connection):
        with Operations.context(MigrationContext.configure(connection)):
            migration.downgrade()

    async with context.database.engine.begin() as connection:
        await connection.run_sync(downgrade)
    async with context.database.session_factory() as session:
        after = dict(
            (await session.execute(select(EmployeeProfile.id, EmployeeProfile.employee_id))).all()
        )
        assert after == before
