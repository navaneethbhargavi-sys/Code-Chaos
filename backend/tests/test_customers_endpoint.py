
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


def test_list_customers_with_active_membership():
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

    customers = [{
        "id": str(uuid4()),
        "business_id": str(business_id),
        "name": "Test Customer",
        "phone_e164": "+212600000000",
        "email": "test@example.com",
        "city": "Casablanca",
        "preferred_language": "en",
        "marketing_consent": False,
        "consent_updated_at": None,
        "notes": None,
        "created_at": "2026-12-20T00:00:00Z",
        "updated_at": "2026-12-20T00:00:00Z",
    }]

    app.dependency_overrides[get_current_user] = lambda: user

    try:
        with patch(
            "app.core.tenancy.httpx.AsyncClient"
        ) as client_class:
            mock_client = AsyncMock()
            mock_client.get.side_effect = [
                make_response(membership),
                make_response(customers),
            ]
            client_class.return_value.__aenter__.return_value = mock_client

            response = client.get(
                f"/api/v1/businesses/{business_id}/customers",
                params={"limit": 10, "offset": 5},
            )

        assert response.status_code == 200
        assert response.json() == customers
        assert mock_client.get.call_count == 2

        customer_params = mock_client.get.call_args_list[1].kwargs["params"]
        assert customer_params["business_id"] == f"eq.{business_id}"
        assert customer_params["limit"] == 10
        assert customer_params["offset"] == 5
        assert customer_params["order"] == "created_at.desc"

    finally:
        app.dependency_overrides.pop(get_current_user, None)


def test_list_customers_without_membership():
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

            response = client.get(
                f"/api/v1/businesses/{business_id}/customers"
            )

        assert response.status_code == 403
        assert mock_client.get.call_count == 1

    finally:
        app.dependency_overrides.pop(get_current_user, None)


def test_list_customers_when_empty():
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

    app.dependency_overrides[get_current_user] = lambda: user

    try:
        with patch(
            "app.core.tenancy.httpx.AsyncClient"
        ) as client_class:
            mock_client = AsyncMock()
            mock_client.get.side_effect = [
                make_response(membership),
                make_response([]),
            ]
            client_class.return_value.__aenter__.return_value = mock_client

            response = client.get(
                f"/api/v1/businesses/{business_id}/customers"
            )

        assert response.status_code == 200
        assert response.json() == []

    finally:
        app.dependency_overrides.pop(get_current_user, None)
