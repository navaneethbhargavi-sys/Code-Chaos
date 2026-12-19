import httpx
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException

from app.core.config import settings
from app.core.security import get_current_user
from app.core.tenancy import get_current_membership

router = APIRouter()


@router.get("/businesses/{business_id}/settings", tags=["Business Settings"])
async def get_business_settings(
    business_id: UUID,
    user: dict = Depends(get_current_user),
    membership: dict = Depends(get_current_membership),
):
    headers = {
        "apikey": settings.SUPABASE_PUBLISHABLE_KEY,
        "Authorization": f"Bearer {user['access_token']}",
    }

    params = {
        "select": (
            "business_id,opening_hours,delivery_policy,"
            "return_policy,notification_preferences,"
            "regional_settings,created_at,updated_at"
        ),
        "business_id": f"eq.{business_id}",
        "limit": "1",
    }

    try:
        async with httpx.AsyncClient(timeout=10.0) as client:
            response = await client.get(
                f"{settings.SUPABASE_URL}/rest/v1/business_settings",
                headers=headers,
                params=params,
            )
    except httpx.RequestError:
        raise HTTPException(
            status_code=503,
            detail="Business settings service unavailable",
        )

    if response.status_code == 401:
        raise HTTPException(
            status_code=401,
            detail="Invalid or expired access token",
        )

    if response.status_code != 200:
        raise HTTPException(
            status_code=503,
            detail="Unable to retrieve business settings",
        )

    try:
        settings_data = response.json()
    except ValueError:
        raise HTTPException(
            status_code=503,
            detail="Invalid business settings response",
        )

    if not isinstance(settings_data, list):
        raise HTTPException(
            status_code=503,
            detail="Invalid business settings response",
        )

    if not settings_data:
        raise HTTPException(
            status_code=404,
            detail="Business settings not found",
        )

    return settings_data[0]
