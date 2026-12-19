from unittest.mock import AsyncMock, MagicMock, patch
from uuid import uuid4

from fastapi.testclient import TestClient

from app.core.security import get_current_user
from app.main import app

client = TestClient(app)


def make_response(data, status_code=200):
    response = MagicMock()
    response.status_code = status_code
    response.json.return_value = data
    return response


def test_get_business_with_active_membership():
    user_id = str(uuid4())
    business_id = uuid4()

    user = {
        "id": user_id,
        "access_token": "test-token",
    }

    membership = [{
        "business_id": str(business_id),
        "user_id": user_id,
        "role": "owner",
        "status": "active",
    }]

    business = {
        "id": str(business_id),
        "name": "Test Business",
        "description": None,
        "industry": "Retail",
        "status": "active",
        "default_currency": "MAD",
        "default_language": "en",
        "timezone": "Africa/Casablanca",
        "created_at": "2026-12-20T00:00:00Z",
        "updated_at": "2026-12-20T00:00:00Z",
    }

    app.dependency_overrides[get_current_user] = lambda: user

    try:
        with patch(
            "app.core.tenancy.httpx.AsyncClient"
        ) as client_class:
            mock_client = AsyncMock()
            mock_client.get.side_effect = [
                make_response(membership),
                make_response([business]),
            ]
            client_class.return_value.__aenter__.return_value = mock_client

            response = client.get(f"/api/v1/businesses/{business_id}")

        assert response.status_code == 200
        assert response.json() == business

        assert mock_client.get.call_count == 2

        membership_params = mock_client.get.call_args_list[0].kwargs["params"]
        assert membership_params["business_id"] == f"eq.{business_id}"

    finally:
        app.dependency_overrides.pop(get_current_user, None)


def test_get_business_without_membership_is_forbidden():
    user = {
        "id": str(uuid4()),
        "access_token": "test-token",
    }

    business_id = uuid4()

    app.dependency_overrides[get_current_user] = lambda: user

    try:
        with patch(
            "app.core.tenancy.httpx.AsyncClient"
        ) as client_class:
            mock_client = AsyncMock()
            mock_client.get.return_value = make_response([])
            client_class.return_value.__aenter__.return_value = mock_client

            response = client.get(f"/api/v1/businesses/{business_id}")

        assert response.status_code == 403
        assert mock_client.get.call_count == 1

    finally:
        app.dependency_overrides.pop(get_current_user, None)
