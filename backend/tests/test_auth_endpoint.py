from unittest.mock import AsyncMock, MagicMock, patch

from fastapi.testclient import TestClient

from app.main import app

client = TestClient(app)


def test_auth_me_with_valid_token():
    response = MagicMock()
    response.status_code = 200
    response.json.return_value = {
        "id": "test-user-id",
        "email": "test@example.com",
    }

    with patch(
        "app.core.security.httpx.AsyncClient"
    ) as client_class:
        mock_client = AsyncMock()
        mock_client.get.return_value = response
        client_class.return_value.__aenter__.return_value = mock_client

        result = client.get(
            "/api/v1/auth/me",
            headers={"Authorization": "Bearer fake-test-token"},
        )

    assert result.status_code == 200
    assert result.json() == {
        "id": "test-user-id",
        "email": "test@example.com",
    }
