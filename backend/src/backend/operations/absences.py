"""Approved employee absences, independent of recorded work and payroll."""

from datetime import date
from typing import Annotated, Literal, Self
from uuid import UUID
from zoneinfo import ZoneInfo

from fastapi import APIRouter, Depends, Response
from pydantic import BaseModel, ConfigDict, Field, model_validator
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from backend.audit.service import add_audit_event
from backend.authorization.dependencies import require_permission
from backend.authorization.permissions import Permission
from backend.core.errors import ApiError
from backend.core.time import utc_now
from backend.identity.dependencies import CurrentUser, get_db_session
from backend.identity.models import EmployeeProfile, User, UserRole
from backend.operations.models import AttendanceRecord, EmployeeAbsence
from backend.workforce.models import City

Session = Annotated[AsyncSession, Depends(get_db_session)]

KINDS = ("VACATION", "SICK_LEAVE", "DAY_OFF")
router = APIRouter(tags=["employee absences"])
Admin = Annotated[CurrentUser, Depends(require_permission(Permission.WORKDAY_MANAGE))]


class AbsenceWrite(BaseModel):
    model_config = ConfigDict(extra="forbid")
    kind: Literal["VACATION", "SICK_LEAVE", "DAY_OFF"]
    date_from: date
    date_to: date
    comment: str | None = Field(default=None, max_length=1000)

    @model_validator(mode="after")
    def dates(self) -> Self:
        if self.date_to < self.date_from:
            raise ValueError("End date must be on or after start date")
        return self


def absence_read(row: EmployeeAbsence) -> dict:
    return {
        key: getattr(row, key)
        for key in (
            "id",
            "worker_user_id",
            "kind",
            "date_from",
            "date_to",
            "comment",
        )
    }


async def absence_map(
    session: AsyncSession, start: date, end: date, worker_ids: list[UUID] | set[UUID] | None = None
) -> dict[UUID, list[EmployeeAbsence]]:
    query = select(EmployeeAbsence).where(
        EmployeeAbsence.archived_at.is_(None),
        EmployeeAbsence.date_from <= end,
        EmployeeAbsence.date_to >= start,
    )
    if worker_ids is not None:
        query = query.where(EmployeeAbsence.worker_user_id.in_(worker_ids))
    rows = (await session.scalars(query)).all()
    result = {}
    for row in rows:
        result.setdefault(row.worker_user_id, []).append(row)
    return result


def absence_on(
    mapping: dict[UUID, list[EmployeeAbsence]], worker_id: UUID, day: date
) -> EmployeeAbsence | None:
    return next(
        (row for row in mapping.get(worker_id, []) if row.date_from <= day <= row.date_to), None
    )


async def lock_employee(session: AsyncSession, worker_id: UUID) -> User:
    user = await session.scalar(select(User).where(User.id == worker_id).with_for_update())
    if user is None or user.archived_at or user.role not in (UserRole.WORKER, UserRole.MASTER):
        raise ApiError(404, "employee_not_found", "Employee not found")
    return user


async def validate_period(
    session: AsyncSession, worker_id: UUID, payload: AbsenceWrite, exclude: UUID | None = None
) -> None:
    query = select(EmployeeAbsence.id).where(
        EmployeeAbsence.worker_user_id == worker_id,
        EmployeeAbsence.archived_at.is_(None),
        EmployeeAbsence.date_from <= payload.date_to,
        EmployeeAbsence.date_to >= payload.date_from,
    )
    if exclude is not None:
        query = query.where(EmployeeAbsence.id != exclude)
    if await session.scalar(query.limit(1)) is not None:
        raise ApiError(409, "absence_overlap", "An approved absence already covers these dates")
    # An absence never hides actual attendance, including an overnight shift.
    if (
        await session.scalar(
            select(AttendanceRecord.id)
            .where(
                AttendanceRecord.worker_user_id == worker_id,
                AttendanceRecord.archived_at.is_(None),
                AttendanceRecord.check_in.is_not(None),
                AttendanceRecord.work_date.between(payload.date_from, payload.date_to),
            )
            .limit(1)
        )
        is not None
    ):
        raise ApiError(409, "absence_attendance_conflict", "Attendance exists within these dates")
    opened = await session.scalar(
        select(AttendanceRecord.id)
        .where(
            AttendanceRecord.worker_user_id == worker_id,
            AttendanceRecord.archived_at.is_(None),
            AttendanceRecord.check_in.is_not(None),
            AttendanceRecord.check_out.is_(None),
            AttendanceRecord.work_date <= payload.date_to,
        )
        .limit(1)
    )
    timezone = await session.scalar(
        select(City.timezone)
        .join(EmployeeProfile, EmployeeProfile.city_id == City.id)
        .where(EmployeeProfile.user_id == worker_id)
    )
    today = utc_now().astimezone(ZoneInfo(timezone or "Europe/Moscow")).date()
    if opened is not None and payload.date_from <= today <= payload.date_to:
        raise ApiError(409, "absence_open_shift", "Close the employee's open shift first")


@router.get("/admin/workers/{worker_id}/absences")
async def list_absences(worker_id: UUID, session: Session, actor: Admin) -> list[dict]:
    await lock_employee(session, worker_id)
    rows = (
        await session.scalars(
            select(EmployeeAbsence)
            .where(
                EmployeeAbsence.worker_user_id == worker_id,
                EmployeeAbsence.archived_at.is_(None),
            )
            .order_by(EmployeeAbsence.date_from.desc())
        )
    ).all()
    return [absence_read(row) for row in rows]


@router.post("/admin/workers/{worker_id}/absences", status_code=201)
async def create_absence(
    worker_id: UUID, payload: AbsenceWrite, session: Session, actor: Admin
) -> dict:
    await lock_employee(session, worker_id)
    await validate_period(session, worker_id, payload)
    now = utc_now()
    row = EmployeeAbsence(
        worker_user_id=worker_id,
        **payload.model_dump(),
        created_by=actor.id,
        updated_by=actor.id,
        created_at=now,
        updated_at=now,
    )
    session.add(row)
    await session.flush()
    add_audit_event(
        session,
        actor_user_id=actor.id,
        action="EMPLOYEE_ABSENCE_CREATED",
        entity_type="employee_absence",
        entity_id=row.id,
        new_value=absence_read(row),
    )
    from backend.access.rating import sync_attendance_rating

    await sync_attendance_rating(session, worker_id, actor.id)
    await session.commit()
    return absence_read(row)


async def get_absence(session: AsyncSession, worker_id: UUID, absence_id: UUID) -> EmployeeAbsence:
    row = await session.get(EmployeeAbsence, absence_id)
    if row is None or row.archived_at or row.worker_user_id != worker_id:
        raise ApiError(404, "absence_not_found", "Absence not found")
    return row


@router.put("/admin/workers/{worker_id}/absences/{absence_id}")
async def update_absence(
    worker_id: UUID, absence_id: UUID, payload: AbsenceWrite, session: Session, actor: Admin
) -> dict:
    await lock_employee(session, worker_id)
    row = await get_absence(session, worker_id, absence_id)
    await validate_period(session, worker_id, payload, exclude=absence_id)
    before = absence_read(row)
    for key, value in payload.model_dump().items():
        setattr(row, key, value)
    row.updated_by, row.updated_at = actor.id, utc_now()
    add_audit_event(
        session,
        actor_user_id=actor.id,
        action="EMPLOYEE_ABSENCE_UPDATED",
        entity_type="employee_absence",
        entity_id=row.id,
        old_value=before,
        new_value=absence_read(row),
    )
    from backend.access.rating import sync_attendance_rating

    await sync_attendance_rating(session, worker_id, actor.id)
    await session.commit()
    return absence_read(row)


@router.delete("/admin/workers/{worker_id}/absences/{absence_id}", status_code=204)
async def cancel_absence(
    worker_id: UUID, absence_id: UUID, session: Session, actor: Admin
) -> Response:
    await lock_employee(session, worker_id)
    row = await get_absence(session, worker_id, absence_id)
    before = absence_read(row)
    row.archived_at = row.updated_at = utc_now()
    row.updated_by = actor.id
    add_audit_event(
        session,
        actor_user_id=actor.id,
        action="EMPLOYEE_ABSENCE_CANCELLED",
        entity_type="employee_absence",
        entity_id=row.id,
        old_value=before,
    )
    from backend.access.rating import sync_attendance_rating

    await sync_attendance_rating(session, worker_id, actor.id)
    await session.commit()
    return Response(status_code=204)


async def require_no_absence(session: AsyncSession, worker_id: UUID, day: date) -> None:
    if absence_on(await absence_map(session, day, day, [worker_id]), worker_id, day):
        raise ApiError(
            409,
            "employee_on_leave",
            "Cancel or change the approved absence before recording attendance",
        )
