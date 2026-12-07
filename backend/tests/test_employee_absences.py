from datetime import timedelta
from decimal import Decimal
from uuid import UUID

import pytest
from conftest import AppContext, login
from sqlalchemy import select
from test_operations_api import auth
from test_shift_scans import setup_shift

from backend.core.time import utc_now
from backend.identity.models import User, UserRole
from backend.operations.models import AttendanceRecord, AttendanceStatus


async def worker_id(context):
    async with context.database.session_factory() as session:
        return str(await session.scalar(select(User.id).where(User.role == UserRole.WORKER)))


def payload(kind="VACATION", day=None):
    day = day or utc_now().date()
    return {
        "kind": kind,
        "date_from": day.isoformat(),
        "date_to": (day + timedelta(days=2)).isoformat(),
    }


@pytest.mark.parametrize("role", list(UserRole))
async def test_absence_management_permissions(context: AppContext, role):
    identity = await worker_id(context)
    headers = auth(await login(context, role))
    path = f"/api/v1/admin/workers/{identity}/absences"
    created = await context.client.post(path, headers=headers, json=payload())
    assert created.status_code == (201 if role == UserRole.ADMIN else 403), created.text
    listed = await context.client.get(path, headers=headers)
    assert listed.status_code == (200 if role == UserRole.ADMIN else 403)
    if role != UserRole.ADMIN:
        created = await context.client.post(
            path, headers=auth(await login(context, UserRole.ADMIN)), json=payload()
        )
    absence_id = created.json()["id"]
    updated = await context.client.put(
        f"{path}/{absence_id}", headers=headers, json=payload("DAY_OFF")
    )
    assert updated.status_code == (200 if role == UserRole.ADMIN else 403)
    cancelled = await context.client.delete(f"{path}/{absence_id}", headers=headers)
    assert cancelled.status_code == (204 if role == UserRole.ADMIN else 403)


@pytest.mark.parametrize("kind", ["VACATION", "SICK_LEAVE", "DAY_OFF"])
async def test_absence_visible_across_views_and_can_be_edited_and_cancelled(context, kind):
    admin, worker, master, identity, _ = await setup_shift(context)
    headers = auth(admin)
    today = utc_now().date()
    path = f"/api/v1/admin/workers/{identity}/absences"
    created = await context.client.post(path, headers=headers, json=payload(kind, today))
    assert created.status_code == 201, created.text
    absence_id = created.json()["id"]
    response = await context.client.get(
        "/api/v1/admin/attendance-summary", headers=headers, params={"work_date": today.isoformat()}
    )
    assert response.status_code == 200, response.text
    data = response.json()
    row = next(row for row in data["items"] if row["worker_user_id"] == identity)
    assert row["state"] == kind
    assert row["absence"]["id"] == absence_id
    assert data["on_leave"] == 1
    assert data["counts"][kind] == 1
    for endpoint, reader in [
        ("/workers/me/dashboard", worker),
        ("/master/attendance-summary", master),
    ]:
        response = await context.client.get(f"/api/v1{endpoint}", headers=reader)
        assert response.status_code == 200, response.text
        data = response.json()
        state = data["state"] if "state" in data else data["items"][0]["state"]
        assert state == kind
    directory = await context.client.get("/api/v1/directory/workers", headers=worker)
    assert directory.status_code == 200, directory.text
    assert (
        next(row for row in directory.json()["items"] if row["id"] == identity)["work_status"]
        == kind
    )
    for role, reader in [("admin", headers), ("boss", auth(await login(context, UserRole.BOSS)))]:
        report = await context.client.get(f"/api/v1/{role}/dashboard", headers=reader)
        assert report.status_code == 200, report.text
        assert report.json()["today"]["absent"] == 0
        assert report.json()["today"][kind.lower()] == 1
    changed = await context.client.put(
        f"{path}/{absence_id}", headers=headers, json=payload("DAY_OFF", today)
    )
    assert changed.status_code == 200, changed.text
    deleted = await context.client.delete(f"{path}/{absence_id}", headers=headers)
    assert deleted.status_code == 204, deleted.text
    listed = await context.client.get(path, headers=headers)
    assert listed.json() == []
    after = await context.client.get(
        "/api/v1/admin/attendance-summary", headers=headers, params={"work_date": today.isoformat()}
    )
    assert after.json()["on_leave"] == 0


async def test_absence_date_validation_overlap_and_boundaries(context):
    identity = await worker_id(context)
    headers = auth(await login(context, UserRole.ADMIN))
    path = f"/api/v1/admin/workers/{identity}/absences"
    day = utc_now().date()
    invalid = await context.client.post(
        path, headers=headers, json={**payload(), "date_to": (day - timedelta(days=1)).isoformat()}
    )
    assert invalid.status_code == 422
    first = await context.client.post(path, headers=headers, json=payload())
    assert first.status_code == 201, first.text
    overlap = await context.client.post(
        path, headers=headers, json=payload("SICK_LEAVE", day + timedelta(days=2))
    )
    assert overlap.status_code == 409
    assert overlap.json()["error"]["code"] == "absence_overlap"
    adjacent = await context.client.post(
        path, headers=headers, json=payload("DAY_OFF", day + timedelta(days=3))
    )
    assert adjacent.status_code == 201
    for date, expected in [
        (day - timedelta(days=1), "UNSCHEDULED"),
        (day, "VACATION"),
        (day + timedelta(days=2), "VACATION"),
        (day + timedelta(days=3), "DAY_OFF"),
    ]:
        response = await context.client.get(
            "/api/v1/admin/attendance-summary",
            headers=headers,
            params={"work_date": date.isoformat(), "q": "Worker User"},
        )
        assert response.json()["items"][0]["state"] == expected
    foreign_id = str(UUID(int=0))
    invalid_update = await context.client.put(
        f"{path}/{foreign_id}", headers=headers, json=payload()
    )
    assert invalid_update.status_code == 404


async def test_leave_reverses_absence_rating_and_cancellation_restores_it(context):
    from backend.access.rating import current_rating, sync_attendance_rating

    identity = await worker_id(context)
    admin = await login(context, UserRole.ADMIN)
    today = utc_now().date() - timedelta(days=1)
    async with context.database.session_factory() as session:
        record = AttendanceRecord(
            worker_user_id=UUID(identity),
            work_date=today,
            status=AttendanceStatus.ABSENT,
            created_by=UUID(admin["user"]["id"]),
            updated_by=UUID(admin["user"]["id"]),
            created_at=utc_now(),
            updated_at=utc_now(),
        )
        session.add(record)
        await sync_attendance_rating(session, UUID(identity), UUID(admin["user"]["id"]))
        await session.commit()
        assert await current_rating(session, UUID(identity)) == Decimal("4.9")
    path = f"/api/v1/admin/workers/{identity}/absences"
    created = await context.client.post(path, headers=auth(admin), json=payload(day=today))
    assert created.status_code == 201, created.text
    async with context.database.session_factory() as session:
        assert await current_rating(session, UUID(identity)) == 5
        record = await session.scalar(
            select(AttendanceRecord).where(AttendanceRecord.worker_user_id == UUID(identity))
        )
        assert record.status == AttendanceStatus.ABSENT  # original history preserved
    await context.client.delete(f"{path}/{created.json()['id']}", headers=auth(admin))
    async with context.database.session_factory() as session:
        assert await current_rating(session, UUID(identity)) == Decimal("4.9")


async def test_actual_attendance_conflicts_with_leave(context):
    identity = await worker_id(context)
    admin = await login(context, UserRole.ADMIN)
    today = utc_now().date()
    async with context.database.session_factory() as session:
        session.add(
            AttendanceRecord(
                worker_user_id=UUID(identity),
                work_date=today,
                status=AttendanceStatus.PRESENT,
                check_in=utc_now(),
                created_by=UUID(admin["user"]["id"]),
                updated_by=UUID(admin["user"]["id"]),
                created_at=utc_now(),
                updated_at=utc_now(),
            )
        )
        await session.commit()
    response = await context.client.post(
        f"/api/v1/admin/workers/{identity}/absences", headers=auth(admin), json=payload()
    )
    assert response.status_code == 409
    assert response.json()["error"]["code"] == "absence_attendance_conflict"


async def test_approved_leave_prevents_automatic_absence(context):
    from test_attendance_automation import prepare

    from backend.access.attendance_job import reconcile_attendance
    from backend.access.rating import current_rating

    admin, identity, today = await prepare(context)
    yesterday = today - timedelta(days=1)
    created = await context.client.post(
        f"/api/v1/admin/workers/{identity}/absences",
        headers=auth(admin),
        json=payload("SICK_LEAVE", yesterday),
    )
    assert created.status_code == 201, created.text
    cfg = context.settings.model_copy(
        update={"attendance_auto_enabled": True, "attendance_auto_from": yesterday}
    )
    async with context.database.session_factory() as session:
        assert await reconcile_attendance(session, cfg) == 0
        assert (
            await session.scalar(
                select(AttendanceRecord.id).where(AttendanceRecord.worker_user_id == UUID(identity))
            )
            is None
        )
        assert await current_rating(session, UUID(identity)) == 5


async def test_approved_leave_blocks_qr_and_manual_check_in(context):
    from test_shift_scans import qr, scan

    admin, worker, master, identity, _ = await setup_shift(context)
    path = f"/api/v1/admin/workers/{identity}/absences"
    created = await context.client.post(path, headers=auth(admin), json=payload())
    assert created.status_code == 201
    result = await scan(context, master, await qr(context, worker))
    assert result.status_code == 409, result.text
    assert result.json()["error"]["code"] == "employee_on_leave"
    manual = await context.client.post(
        "/api/v1/admin/attendance",
        headers=auth(admin),
        json={
            "worker_user_id": identity,
            "work_date": utc_now().date().isoformat(),
            "status": "PRESENT",
            "check_in": utc_now().isoformat(),
        },
    )
    assert manual.status_code == 409
    assert manual.json()["error"]["code"] == "employee_on_leave"
