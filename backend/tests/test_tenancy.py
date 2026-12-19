from unittest.mock import AsyncMock, MagicMock, patch
from uuid import uuid4

import httpx
import pytest
from fastapi import HTTPException

from app.core.tenancy import get_current_membership


@pytest.fixture
def anyio_backend():
    return "asyncio"


@pytest.mark.anyio
async def test_active_membership_is_accepted():
    user_id = str(uuid4())
    business_id = uuid4()

    response = MagicMock()
    response.status_code = 200
    response.json.return_value = [{
        "business_id": str(business_id),
        "user_id": user_id,
        "role": "owner",
        "status": "active",
    }]

    with patch("app.core.tenancy.httpx.AsyncClient") as client_class:
        mock_client = AsyncMock()
        mock_client.get.return_value = response
        client_class.return_value.__aenter__.return_value = mock_client

        result = await get_current_membership(
            business_id=business_id,
            user={
                "id": user_id,
                "access_token": "test-token",
            },
        )

    assert result["role"] == "owner"
    assert result["status"] == "active"


@pytest.mark.anyio
async def test_missing_membership_is_rejected():
    response = MagicMock()
    response.status_code = 200
    response.json.return_value = []

    with patch("app.core.tenancy.httpx.AsyncClient") as client_class:
        mock_client = AsyncMock()
        mock_client.get.return_value = response
        client_class.return_value.__aenter__.return_value = mock_client

        with pytest.raises(HTTPException) as exc:
            await get_current_membership(
                business_id=uuid4(),
                user={
                    "id": str(uuid4()),
                    "access_token": "test-token",
                },
            )

    assert exc.value.status_code == 403


@pytest.mark.anyio
async def test_supabase_unavailable_returns_503():
    with patch("app.core.tenancy.httpx.AsyncClient") as client_class:
        mock_client = AsyncMock()
        mock_client.get.side_effect = httpx.ConnectError("Connection failed")
        client_class.return_value.__aenter__.return_value = mock_client

        with pytest.raises(HTTPException) as exc:
            await get_current_membership(
                business_id=uuid4(),
                user={
                    "id": str(uuid4()),
                    "access_token": "test-token",
                },
            )

    assert exc.value.status_code == 503
from app.core.tenancy import require_role


@pytest.mark.anyio
@pytest.mark.parametrize(
    "user_role,minimum_role,expected",
    [
        ("owner", "owner", True),
        ("owner", "admin", True),
        ("owner", "staff", True),
        ("admin", "owner", False),
        ("admin", "admin", True),
        ("admin", "staff", True),
        ("staff", "owner", False),
        ("staff", "admin", False),
        ("staff", "staff", True),
    ],
)
async def test_role_permissions(user_role, minimum_role, expected):
    checker = require_role(minimum_role)

    membership = {
        "role": user_role,
        "status": "active",
    }

    if expected:
        result = await checker(membership)
        assert result == membership
    else:
        with pytest.raises(HTTPException) as exc:
            await checker(membership)

        assert exc.value.status_code == 403

@pytest.mark.anyio
async def test_mismatched_membership_is_rejected():
    business_id = uuid4()
    user_id = str(uuid4())

    response = MagicMock()
    response.status_code = 200
    response.json.return_value = [{
        "business_id": str(business_id),
        "user_id": str(uuid4()),  # Different user
        "role": "owner",
        "status": "active",
    }]

    with patch("app.core.tenancy.httpx.AsyncClient") as client_class:
        mock_client = AsyncMock()
        mock_client.get.return_value = response
        client_class.return_value.__aenter__.return_value = mock_client

        with pytest.raises(HTTPException) as exc:
            await get_current_membership(
                business_id=business_id,
                user={
                    "id": user_id,
                    "access_token": "test-token",
                },
            )

    assert exc.value.status_code == 503
