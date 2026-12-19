import httpx
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException

from app.core.config import settings
from app.core.security import get_current_user
from app.core.tenancy import get_current_membership

router = APIRouter()


@router.get("/businesses/{business_id}", tags=["Businesses"])
async def get_business(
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
            "id,name,description,industry,status,"
            "default_currency,default_language,timezone,"
            "created_at,updated_at"
        ),
        "id": f"eq.{business_id}",
        "limit": "1",
    }

    try:
        async with httpx.AsyncClient(timeout=10.0) as client:
            response = await client.get(
                f"{settings.SUPABASE_URL}/rest/v1/businesses",
                headers=headers,
                params=params,
            )
    except httpx.RequestError:
        raise HTTPException(
            status_code=503,
            detail="Business service unavailable",
        )

    if response.status_code == 401:
        raise HTTPException(
            status_code=401,
            detail="Invalid or expired access token",
        )

    if response.status_code != 200:
        raise HTTPException(
            status_code=503,
            detail="Unable to retrieve business",
        )

    try:
        businesses = response.json()
    except ValueError:
        raise HTTPException(
            status_code=503,
            detail="Invalid business service response",
        )

    if not isinstance(businesses, list):
        raise HTTPException(
            status_code=503,
            detail="Invalid business service response",
        )

    if not businesses:
        raise HTTPException(
            status_code=404,
            detail="Business not found",
        )

    return businesses[0]
