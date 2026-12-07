"""Encrypted identity-document details for private employee projections."""

import json
from uuid import UUID

from pydantic import ValidationError
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from backend.core.crypto import PiiCipher
from backend.core.errors import ApiError
from backend.core.time import utc_now
from backend.workforce.models import EmployeePrivateData
from backend.workforce.schemas import IdentityDetails

IDENTITY_FIELDS = frozenset(IdentityDetails.model_fields)


def read_identity(private: EmployeePrivateData | None, cipher: PiiCipher) -> dict:
    if private is None or not private.identity_details_encrypted:
        return {}
    return json.loads(cipher.decrypt(private.identity_details_encrypted))


async def save_identity(
    session: AsyncSession, worker_id: UUID, values: dict, cipher: PiiCipher
) -> None:
    changes = {key: value for key, value in values.items() if key in IDENTITY_FIELDS}
    if not changes:
        return
    private = await session.scalar(
        select(EmployeePrivateData).where(EmployeePrivateData.user_id == worker_id)
    )
    merged = {**read_identity(private, cipher), **changes}
    try:
        validated = IdentityDetails.model_validate(merged).model_dump(mode="json")
    except ValidationError as exc:
        raise ApiError(
            422, "invalid_identity_details", "Check identity document dates and fields"
        ) from exc
    if private is None:
        private = EmployeePrivateData(user_id=worker_id, updated_at=utc_now())
        session.add(private)
    private.identity_details_encrypted = cipher.encrypt(json.dumps(validated, ensure_ascii=False))
    private.updated_at = utc_now()
