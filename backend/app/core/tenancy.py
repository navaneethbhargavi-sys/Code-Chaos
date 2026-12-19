import httpx
from uuid import UUID

from fastapi import Depends, HTTPException

from app.core.config import settings
from app.core.security import get_current_user


async def get_current_membership(
    business_id: UUID,
    user: dict = Depends(get_current_user),
):
    if not settings.SUPABASE_URL or not settings.SUPABASE_PUBLISHABLE_KEY:
        raise HTTPException(
            status_code=503,
            detail="Database access not configured",
        )

    headers = {
        "apikey": settings.SUPABASE_PUBLISHABLE_KEY,
        "Authorization": f"Bearer {user['access_token']}",
    }

    params = {
        "select": "business_id,user_id,role,status",
        "business_id": f"eq.{business_id}",
        "user_id": f"eq.{user['id']}",
        "status": "eq.active",
        "limit": "1",
    }

    try:
        async with httpx.AsyncClient(timeout=10.0) as client:
            response = await client.get(
                f"{settings.SUPABASE_URL}/rest/v1/memberships",
                headers=headers,
                params=params,
            )
    except httpx.RequestError:
        raise HTTPException(
            status_code=503,
            detail="Membership service unavailable",
        )

    if response.status_code == 401:
        raise HTTPException(
            status_code=401,
            detail="Invalid or expired access token",
        )

    if response.status_code != 200:
        raise HTTPException(
            status_code=503,
            detail="Unable to verify business membership",
        )

    try:
        memberships = response.json()
    except ValueError:
        raise HTTPException(
            status_code=503,
            detail="Invalid membership service response",
        )

    if not isinstance(memberships, list):
        raise HTTPException(
            status_code=503,
            detail="Invalid membership service response",
        )

    if not memberships:
        raise HTTPException(
            status_code=403,
            detail="You do not have access to this business",
        )

    membership = memberships[0]

    if (
        not isinstance(membership, dict)
        or membership.get("user_id") != user["id"]
        or membership.get("business_id") != str(business_id)
        or membership.get("status") != "active"
        or membership.get("role") not in {"owner", "admin", "staff"}
    ):
        raise HTTPException(
            status_code=503,
            detail="Invalid membership data",
        )

    return membership

def require_role(minimum_role: str):
    role_ranks = {
        "staff": 1,
        "admin": 2,
        "owner": 3,
    }

    if minimum_role not in role_ranks:
        raise ValueError(f"Invalid minimum role: {minimum_role}")

    async def role_checker(
        membership: dict = Depends(get_current_membership),
    ):
        user_role = membership.get("role")

        if role_ranks.get(user_role, 0) < role_ranks[minimum_role]:
            raise HTTPException(
                status_code=403,
                detail="Insufficient business permissions",
            )

        return membership

    return role_checker
