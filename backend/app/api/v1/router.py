from fastapi import APIRouter

from app.api.v1.endpoints import (
    auth,
    businesses,
    business_settings,
    customers,
    health,
    products,
)

api_router = APIRouter()

api_router.include_router(health.router)
api_router.include_router(auth.router)
api_router.include_router(businesses.router)
api_router.include_router(business_settings.router)
api_router.include_router(customers.router)
api_router.include_router(products.router)