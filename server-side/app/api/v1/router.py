from fastapi import APIRouter

from app.api.v1.endpoints import auth, leaderboards, profile, system

api_v1_router = APIRouter()
api_v1_router.include_router(system.router)
api_v1_router.include_router(auth.router)
api_v1_router.include_router(profile.router)
api_v1_router.include_router(leaderboards.router)
