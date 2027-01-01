"""Жизненный цикл серверных адаптеров хранения (PostgreSQL / Memory + Redis 7)."""

from __future__ import annotations

from dataclasses import dataclass

from fastapi import Request

from app.core.config import settings
from app.db.postgres_repository import PostgresStateRepository
from app.db.redis_client import RedisGateway
from app.db.repositories import InMemoryStateRepository, StateRepository
from app.db.session import dispose_engine
from app.services.seed_factory import LEADERBOARD_SEEDS


@dataclass
class RuntimeContainer:
    """Контейнер активного репозитория состояния и шлюза Redis."""

    repo: StateRepository
    redis: RedisGateway


async def seed_global_leaderboards(redis: RedisGateway) -> None:
    """Заполняет начальные корзины Redis Sorted Sets (lb:*) эталонными рекордами мира."""
    for board_type, rows in LEADERBOARD_SEEDS.items():
        for idx, (display_name, clan_tag, score) in enumerate(rows):
            member_id = f"seed_{board_type}_{idx}"
            await redis.update_leaderboard_entry(
                board_type=board_type,
                member_id=member_id,
                score=score,
                display_name=display_name,
                clan_tag=clan_tag,
            )


async def build_runtime_container() -> RuntimeContainer:
    """Инициализирует адаптеры БД и Redis согласно конфигурации окружения."""
    use_mem = settings.storage_backend == "memory" or settings.app_env == "test"
    repo: StateRepository = InMemoryStateRepository() if use_mem else PostgresStateRepository()
    redis = RedisGateway(use_memory=use_mem)
    try:
        await seed_global_leaderboards(redis)
    except Exception:
        # При локальном запуске без поднятого демона Redis переключаемся на in-memory fallback
        redis = RedisGateway(use_memory=True)
        await seed_global_leaderboards(redis)
    return RuntimeContainer(repo=repo, redis=redis)


async def shutdown_runtime_container(container: RuntimeContainer | None) -> None:
    if container is not None:
        await container.redis.close()
    await dispose_engine()


def _ensure_sync_fallback(request: Request) -> RuntimeContainer:
    container: RuntimeContainer | None = getattr(request.app.state, "runtime", None)
    if container is None:
        container = RuntimeContainer(
            repo=InMemoryStateRepository(),
            redis=RedisGateway(use_memory=True),
        )
        request.app.state.runtime = container
    return container


async def get_repo(request: Request) -> StateRepository:
    container = _ensure_sync_fallback(request)
    return container.repo


async def get_redis(request: Request) -> RedisGateway:
    container = _ensure_sync_fallback(request)
    if not getattr(request.app.state, "leaderboards_seeded", False):
        await seed_global_leaderboards(container.redis)
        request.app.state.leaderboards_seeded = True
    return container.redis
