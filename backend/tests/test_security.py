from unittest.mock import AsyncMock, MagicMock, patch

import httpx
import pytest
from fastapi import HTTPException

from app.core.security import get_current_user
from app.core.config import settings
from fastapi.security import HTTPAuthorizationCredentials


@pytest.mark.anyio
async def test_missing_token():
    with pytest.raises(HTTPException) as exc:
        await get_current_user(None)

    assert exc.value.status_code == 401


@pytest.mark.anyio
async def test_invalid_token():
    credentials = HTTPAuthorizationCredentials(
        scheme="Bearer",
        credentials="invalid-token",
    )

    response = MagicMock()
    response.status_code = 401

    with patch(
        "app.core.security.httpx.AsyncClient"
    ) as client_class:
        client = AsyncMock()
        client.get.return_value = response
        client_class.return_value.__aenter__.return_value = client

        with pytest.raises(HTTPException) as exc:
            await get_current_user(credentials)

    assert exc.value.status_code == 401


@pytest.mark.anyio
async def test_valid_token():
    credentials = HTTPAuthorizationCredentials(
        scheme="Bearer",
        credentials="valid-token",
    )

    response = MagicMock()
    response.status_code = 200
    response.json.return_value = {
        "id": "test-user-id",
        "email": "test@example.com",
    }

    with patch(
        "app.core.security.httpx.AsyncClient"
    ) as client_class:
        client = AsyncMock()
        client.get.return_value = response
        client_class.return_value.__aenter__.return_value = client

        user = await get_current_user(credentials)

    assert user["id"] == "test-user-id"
    assert user["email"] == "test@example.com"


@pytest.mark.anyio
async def test_supabase_unavailable():
    credentials = HTTPAuthorizationCredentials(
        scheme="Bearer",
        credentials="valid-token",
    )

    with patch(
        "app.core.security.httpx.AsyncClient"
    ) as client_class:
        client = AsyncMock()
        client.get.side_effect = httpx.ConnectError("Connection failed")
        client_class.return_value.__aenter__.return_value = client

        with pytest.raises(HTTPException) as exc:
            await get_current_user(credentials)

    assert exc.value.status_code == 503


@pytest.mark.anyio
async def test_auth_not_configured():
    credentials = HTTPAuthorizationCredentials(
        scheme="Bearer",
        credentials="valid-token",
    )

    with patch.object(settings, "SUPABASE_URL", None):
        with pytest.raises(HTTPException) as exc:
            await get_current_user(credentials)

    assert exc.value.status_code == 503


@pytest.fixture
def anyio_backend():
    return "asyncio"
