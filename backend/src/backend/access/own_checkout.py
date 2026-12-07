"""Workers can close their own recorded shift using the server clock."""

from typing import Annotated
from uuid import UUID

from fastapi import APIRouter, Depends
from sqlalchemy import func, select, text

from backend.access.attendance_views import attendance_read, events_for
from backend.access.models import ShiftScanEvent
from backend.access.rating import sync_attendance_rating
from backend.access.routes import Session
from backend.audit.service import add_audit_event
from backend.authorization.dependencies import require_permission
from backend.authorization.permissions import Permission
from backend.core.errors import ApiError
from backend.core.time import ensure_utc, utc_now
from backend.identity.dependencies import CurrentUser
from backend.identity.models import EmployeeProfile, User
from backend.operations.models import AttendanceRecord

router = APIRouter(tags=["attendance"])


@router.post("/workers/me/shifts/{attendance_id}/check-out")
async def own_check_out(
    attendance_id: UUID,
    session: Session,
    actor: Annotated[CurrentUser, Depends(require_permission(Permission.SHIFT_CLOSE_OWN))],
) -> dict:
    if session.bind.dialect.name == "postgresql":
        await session.execute(text("SELECT pg_advisory_xact_lock(1917, 35)"))
    await session.scalar(select(User).where(User.id == actor.id).with_for_update())
    item = await session.scalar(
        select(AttendanceRecord)
        .where(
            AttendanceRecord.id == attendance_id,
            AttendanceRecord.worker_user_id == actor.id,
            AttendanceRecord.archived_at.is_(None),
        )
        .with_for_update()
    )
    if item is None:
        raise ApiError(404, "shift_not_found", "Shift not found")
    if item.check_in is None:
        raise ApiError(409, "shift_not_started", "Arrival has not been recorded")
    events = await events_for(session, [item.id])
    # Repeated requests return the saved departure and never change its time.
    if item.check_out is not None:
        return attendance_read(item, events.get(item.id, []))
    opened = (
        await session.scalars(
            select(AttendanceRecord.id).where(
                AttendanceRecord.worker_user_id == actor.id,
                AttendanceRecord.archived_at.is_(None),
                AttendanceRecord.check_in.is_not(None),
                AttendanceRecord.check_out.is_(None),
            )
        )
    ).all()
    if len(opened) != 1:
        raise ApiError(409, "shift_conflict", "Administrator must correct multiple open shifts")
    start_event = next(
        (event for event in events.get(item.id, []) if event.action == "CHECK_IN"), None
    )
    if start_event is None:
        raise ApiError(
            409, "shift_context_required", "Administrator must reconcile the shift context"
        )
    now = utc_now()
    seconds = (now - ensure_utc(item.check_in)).total_seconds()
    if not 0 <= seconds <= 86400:
        raise ApiError(409, "shift_conflict", "An old open shift requires administrator correction")
    profile = await session.scalar(
        select(EmployeeProfile).where(EmployeeProfile.user_id == actor.id)
    )
    item.check_out = now
    item.updated_by, item.updated_at = actor.id, now
    context = {
        key: getattr(start_event, key)
        for key in (
            "master_user_id",
            "brigade_id",
            "object_id",
            "city_id",
            "worker_name",
            "brigade_name",
            "object_name",
            "timezone",
        )
    }
    event = ShiftScanEvent(
        attendance_id=item.id,
        worker_user_id=actor.id,
        actor_user_id=actor.id,
        actor_name=profile.full_name if profile else start_event.worker_name,
        action="CHECK_OUT",
        work_date=item.work_date,
        recorded_at=now,
        **context,
        **(
            {
                "event_sequence": (
                    await session.scalar(
                        select(func.coalesce(func.max(ShiftScanEvent.event_sequence), 0))
                    )
                )
                + 1
            }
            if session.bind.dialect.name == "sqlite"
            else {}
        ),
    )
    session.add(event)
    await sync_attendance_rating(session, actor.id, actor.id)
    add_audit_event(
        session,
        actor_user_id=actor.id,
        action="CHECK_OUT",
        entity_type="attendance",
        entity_id=item.id,
        new_value={"source": "WORKER", "work_date": str(item.work_date), "check_out": now},
    )
    await session.commit()
    return attendance_read(item, [*events.get(item.id, []), event], now=now)
