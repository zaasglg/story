from uuid import UUID

import pytest
from conftest import login
from sqlalchemy import select
from test_operations_api import auth

from backend.core.crypto import PiiCipher
from backend.identity.models import AuditLog, UserRole
from backend.workforce.models import EmployeePrivateData

DETAILS = {
    "birth_date": "1990-04-12",
    "birth_place": "Astana",
    "gender": "MALE",
    "iin": "900412345678",
    "citizenship": "Kazakhstan",
    "identity_document_type": "PASSPORT",
    "document_series": "AB",
    "passport_number": "N123456789",
    "document_issued_by": "Identity Office",
    "document_issue_date": "2020-04-12",
    "document_expiry_date": "2030-04-12",
    "registration_address": "Private Address 123",
}


async def test_identity_details_roundtrip_encryption_partial_update_and_public_redaction(context):
    admin = auth(await login(context, UserRole.ADMIN))
    created = await context.client.post(
        "/api/v1/admin/workers",
        headers=admin,
        json={
            "full_name": "Identity Employee",
            "phone": "+77071234099",
            **DETAILS,
        },
    )
    assert created.status_code == 201, created.text
    identity = created.json()["id"]
    for key, value in DETAILS.items():
        assert created.json()[key] == value
    async with context.database.session_factory() as session:
        private = await session.scalar(
            select(EmployeePrivateData).where(EmployeePrivateData.user_id == UUID(identity))
        )
        assert private.identity_details_encrypted
        assert DETAILS["iin"] not in private.identity_details_encrypted
        assert DETAILS["registration_address"] not in private.identity_details_encrypted
        assert private.passport_encrypted != DETAILS["passport_number"]
        cipher = PiiCipher(context.settings.pii_encryption_key.get_secret_value())
        assert DETAILS["iin"] in cipher.decrypt(private.identity_details_encrypted)
        audits = (await session.scalars(select(AuditLog))).all()
        audit_text = repr([(row.old_value, row.new_value, row.metadata_json) for row in audits])
        assert DETAILS["iin"] not in audit_text
        assert DETAILS["passport_number"] not in audit_text
    updated = await context.client.patch(
        f"/api/v1/admin/workers/{identity}",
        headers=admin,
        json={"document_issued_by": "Updated Office", "iin": None},
    )
    assert updated.status_code == 200, updated.text
    assert updated.json()["iin"] is None
    assert updated.json()["birth_date"] == DETAILS["birth_date"]
    assert updated.json()["document_issued_by"] == "Updated Office"
    assert updated.json()["passport_number"] == DETAILS["passport_number"]
    for role in [UserRole.WORKER, UserRole.MASTER]:
        headers = auth(await login(context, role))
        response = await context.client.get("/api/v1/workers/public", headers=headers)
        assert response.status_code == 200
        assert not set(DETAILS) & set(response.json()[0])
        assert DETAILS["iin"] not in response.text
        assert "Updated Office" not in response.text


@pytest.mark.parametrize(
    "changed",
    [
        {"iin": "123"},
        {"iin": "ABCDEFGHIJKL"},
        {"birth_date": "2999-01-01"},
        {"document_issue_date": "2030-01-01", "document_expiry_date": "2020-01-01"},
        {"birth_date": "2000-01-01", "document_issue_date": "1990-01-01"},
    ],
)
async def test_invalid_identity_fields_are_rejected_without_echoing_private_values(
    context, changed
):
    response = await context.client.post(
        "/api/v1/admin/workers",
        headers=auth(await login(context, UserRole.ADMIN)),
        json={
            "full_name": "Bad Details",
            "phone": "+77071234098",
            **DETAILS,
            **changed,
        },
    )
    assert response.status_code == 422
    assert DETAILS["iin"] not in response.text
    assert DETAILS["passport_number"] not in response.text


async def test_partial_update_validates_against_saved_document_dates(context):
    admin = auth(await login(context, UserRole.ADMIN))
    created = await context.client.post(
        "/api/v1/admin/workers",
        headers=admin,
        json={
            "full_name": "Identity Employee",
            "phone": "+77071234097",
            **DETAILS,
        },
    )
    identity = created.json()["id"]
    response = await context.client.patch(
        f"/api/v1/admin/workers/{identity}",
        headers=admin,
        json={"document_expiry_date": "2010-01-01"},
    )
    assert response.status_code == 422
    assert response.json()["error"]["code"] == "invalid_identity_details"
