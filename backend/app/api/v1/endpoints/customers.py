
import httpx
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Query

from app.core.config import settings
from app.core.security import get_current_user
from app.core.tenancy import get_current_membership

router = APIRouter()


@router.get(
    "/businesses/{business_id}/customers",
    tags=["Customers"],
)
async def list_customers(
    business_id: UUID,
    limit: int = Query(default=20, ge=1, le=100),
    offset: int = Query(default=0, ge=0),
    user: dict = Depends(get_current_user),
    membership: dict = Depends(get_current_membership),
):
    headers = {
        "apikey": settings.SUPABASE_PUBLISHABLE_KEY,
        "Authorization": f"Bearer {user['access_token']}",
    }

    params = {
        "select": (
            "id,business_id,name,phone_e164,email,city,"
            "preferred_language,marketing_consent,"
            "consent_updated_at,notes,created_at,updated_at"
        ),
        "business_id": f"eq.{business_id}",
        "order": "created_at.desc",
        "limit": limit,
        "offset": offset,
    }

    try:
        async with httpx.AsyncClient(timeout=10.0) as client:
            response = await client.get(
                f"{settings.SUPABASE_URL}/rest/v1/customers",
                headers=headers,
                params=params,
            )
    except httpx.RequestError:
        raise HTTPException(
            status_code=503,
            detail="Customer service unavailable",
        )

    if response.status_code == 401:
        raise HTTPException(
            status_code=401,
            detail="Invalid or expired access token",
        )

    if response.status_code != 200:
        raise HTTPException(
            status_code=503,
            detail="Unable to retrieve customers",
        )

    try:
        customers = response.json()
    except ValueError:
        raise HTTPException(
            status_code=503,
            detail="Invalid customer service response",
        )

    if not isinstance(customers, list):
        raise HTTPException(
            status_code=503,
            detail="Invalid customer service response",
        )

    return customers
