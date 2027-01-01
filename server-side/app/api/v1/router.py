"""Главный агрегатор всех REST-роутеров /api/v1 (все 8 модулей из technical GDD)."""

from fastapi import APIRouter

from app.api.v1.endpoints import (
    auth,
    chips,
    clans,
    datacenter,
    economy,
    laboratory,
    leaderboards,
    market,
    monetization,
    profile,
    pvp,
    system,
)

api_v1_router = APIRouter()
api_v1_router.include_router(system.router)
api_v1_router.include_router(auth.router)
api_v1_router.include_router(economy.router)
api_v1_router.include_router(profile.router)
api_v1_router.include_router(leaderboards.router)
api_v1_router.include_router(chips.router)
api_v1_router.include_router(datacenter.router)
api_v1_router.include_router(laboratory.router)
api_v1_router.include_router(market.router)
api_v1_router.include_router(pvp.router)
api_v1_router.include_router(clans.router)
api_v1_router.include_router(monetization.router)
