from datetime import datetime, timedelta
from uuid import UUID

import pytest
from sqlalchemy import select
from test_operations_api import auth
from test_shift_scans import qr, scan, setup_shift

from backend.access import own_checkout, shifts
from backend.access import routes as pass_routes
from backend.access.models import ShiftScanEvent
from backend.core.time import utc_now
from backend.identity.models import UserRole
from backend.operations import dashboard
from backend.operations.models import AttendanceRecord


async def open_shift(context, monkeypatch, hour=6, minute=0):
    admin, worker, master, worker_id, _ = await setup_shift(context)
    clock = (utc_now() + timedelta(days=1)).replace(
        hour=hour, minute=minute, second=0, microsecond=0
    )
    monkeypatch.setattr(shifts, "utc_now", lambda: clock)
    monkeypatch.setattr(pass_routes, "utc_now", lambda: clock)
    arrived = await scan(context, master, await qr(context, worker))
    assert arrived.status_code == 200, arrived.text
    async with context.database.session_factory() as session:
        attendance_id = str(
            await session.scalar(
                select(AttendanceRecord.id).where(
                    AttendanceRecord.worker_user_id == UUID(worker_id)
                )
            )
        )
    return admin, worker, master, worker_id, attendance_id, clock


async def test_worker_departure_uses_server_clock_is_idempotent_and_updates_tabular_data(
    context, monkeypatch
):
    admin, worker, _, worker_id, attendance_id, start = await open_shift(context, monkeypatch)
    end = start + timedelta(hours=8, minutes=15)
    monkeypatch.setattr(own_checkout, "utc_now", lambda: end)
    monkeypatch.setattr(dashboard, "utc_now", lambda: end)
    path = f"/api/v1/workers/me/shifts/{attendance_id}/check-out"
    # Client timestamps and identities never choose who leaves or when.
    response = await context.client.post(
        path,
        headers=worker,
        json={"check_out": "2099-01-01T00:00:00Z", "worker_user_id": str(UUID(int=0))},
    )
    assert response.status_code == 200, response.text
    assert response.json()["state"] == "FINISHED"
    assert response.json()["worked_minutes"] == 495
    assert datetime.fromisoformat(response.json()["check_out"]) == end
    monkeypatch.setattr(own_checkout, "utc_now", lambda: end + timedelta(hours=1))
    repeated = await context.client.post(path, headers=worker)
    assert repeated.status_code == 200
    assert repeated.json()["check_out"] == response.json()["check_out"]
    async with context.database.session_factory() as session:
        events = list(
            (
                await session.scalars(
                    select(ShiftScanEvent).where(
                        ShiftScanEvent.attendance_id == UUID(attendance_id)
                    )
                )
            ).all()
        )
        assert len(events) == 2
        assert next(event for event in events if event.action == "CHECK_OUT").actor_user_id == UUID(
            worker_id
        )
    tab = await context.client.get(
        "/api/v1/admin/attendance-summary",
        headers=auth(admin),
        params={"work_date": start.date().isoformat()},
    )
    row = next(row for row in tab.json()["items"] if row["worker_user_id"] == worker_id)
    assert row["state"] == "FINISHED"
    assert row["worked_minutes"] == 495
    own = await context.client.get("/api/v1/workers/me/dashboard", headers=worker)
    assert own.status_code == 200, own.text
    assert own.json()["state"] == "FINISHED"
    assert own.json()["can_check_out"] is False


@pytest.mark.parametrize("role", [UserRole.MASTER, UserRole.ADMIN, UserRole.BOSS])
async def test_other_roles_cannot_use_worker_departure(context, monkeypatch, role):
    from conftest import login

    _, _, _, _, attendance_id, _ = await open_shift(context, monkeypatch)
    response = await context.client.post(
        f"/api/v1/workers/me/shifts/{attendance_id}/check-out",
        headers=auth(await login(context, role)),
    )
    assert response.status_code == 403


async def test_worker_cannot_close_another_employee_shift(context, monkeypatch):
    admin, _, _, _, attendance_id, _ = await open_shift(context, monkeypatch)
    created = await context.client.post(
        "/api/v1/admin/workers",
        headers=auth(admin),
        json={
            "phone": "+77070000099",
            "password": "Test-password-123",
            "full_name": "Another Worker",
            "employee_id": "OTHER-OUT",
        },
    )
    assert created.status_code == 201, created.text
    result = await context.client.post(
        "/api/v1/auth/login",
        json={"phone": "+77070000099", "password": "Test-password-123", "device_name": "test"},
    )
    assert result.status_code == 200
    response = await context.client.post(
        f"/api/v1/workers/me/shifts/{attendance_id}/check-out", headers=auth(result.json())
    )
    assert response.status_code == 404


async def test_old_open_shift_needs_admin_correction(context, monkeypatch):
    _, worker, _, _, attendance_id, start = await open_shift(context, monkeypatch)
    monkeypatch.setattr(own_checkout, "utc_now", lambda: start + timedelta(hours=25))
    response = await context.client.post(
        f"/api/v1/workers/me/shifts/{attendance_id}/check-out", headers=worker
    )
    assert response.status_code == 409
    assert response.json()["error"]["code"] == "shift_conflict"


async def test_worker_can_close_overnight_shift(context, monkeypatch):
    _, worker, _, _, attendance_id, start = await open_shift(
        context, monkeypatch, hour=20, minute=30
    )
    end = start + timedelta(hours=8)
    monkeypatch.setattr(dashboard, "utc_now", lambda: end)
    monkeypatch.setattr(own_checkout, "utc_now", lambda: end)
    before = await context.client.get("/api/v1/workers/me/dashboard", headers=worker)
    assert before.json()["attendance_id"] == attendance_id
    assert before.json()["can_check_out"] is True
    result = await context.client.post(
        f"/api/v1/workers/me/shifts/{attendance_id}/check-out", headers=worker
    )
    assert result.status_code == 200, result.text
    assert result.json()["worked_minutes"] == 480
    assert result.json()["work_date"] == start.date().isoformat()
    after = await context.client.get("/api/v1/workers/me/dashboard", headers=worker)
    assert after.json()["state"] == "FINISHED"
    assert after.json()["can_check_out"] is False


async def test_worker_cannot_record_departure_without_arrival(context):
    admin, worker, _, worker_id, _ = await setup_shift(context)
    item = await context.client.post(
        "/api/v1/admin/attendance",
        headers=auth(admin),
        json={
            "worker_user_id": worker_id,
            "work_date": utc_now().date().isoformat(),
            "status": "ABSENT",
        },
    )
    assert item.status_code == 201, item.text
    response = await context.client.post(
        f"/api/v1/workers/me/shifts/{item.json()['id']}/check-out", headers=worker
    )
    assert response.status_code == 409
    assert response.json()["error"]["code"] == "shift_not_started"
