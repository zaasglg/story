"""Allocate short, unique employee numbers without reusing archived numbers."""

from sqlalchemy import select, text
from sqlalchemy.ext.asyncio import AsyncSession

from backend.identity.models import EmployeeProfile


async def assign_employee_number(session: AsyncSession, requested: str | None = None) -> str:
    # All application creates use the same lock, including older clients that
    # still submit an explicit number. The unique DB constraint is the final guard.
    if session.bind.dialect.name == "postgresql":
        await session.execute(text("SELECT pg_advisory_xact_lock(1917, 52)"))
    if requested is not None:
        return requested
    identifiers = (await session.scalars(select(EmployeeProfile.employee_id))).all()
    used = {int(value) for value in identifiers if value.isascii() and value.isdecimal()}
    number = 1
    while number in used:
        number += 1
    return f"{number:03d}"
