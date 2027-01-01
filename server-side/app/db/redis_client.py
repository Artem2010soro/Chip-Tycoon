"""Асинхронный адаптер Redis 7: идемпотентность idem:*, PvP-бои pvp:battle:* (TTL 15м), корзины и 4 Sorted Sets lb:*."""

from __future__ import annotations

import json
import time
from typing import Any
from uuid import UUID

from redis.asyncio import Redis

from app.core.config import settings
from app.core.idempotency import build_idempotency_key

LEADERBOARD_KEYS: dict[str, str] = {
    "best_chip": "lb:best_chip",
    "dc_power": "lb:dc_power",
    "hack_rating": "lb:hack_rating",
    "clan_power": "lb:clan_power",
}


class InMemoryRedisFallback:
    """In-memory реализация команд Redis (TTL + Sorted Sets + Hashes) для изолированного тестового контура."""

    def __init__(self) -> None:
        self._kv: dict[str, tuple[str, float | None]] = {}
        self._zsets: dict[str, dict[str, float]] = {}
        self._hashes: dict[str, dict[str, str]] = {}

    def _purge_if_expired(self, key: str) -> None:
        entry = self._kv.get(key)
        if entry is not None and entry[1] is not None and time.monotonic() >= entry[1]:
            del self._kv[key]

    async def get(self, key: str) -> str | None:
        self._purge_if_expired(key)
        entry = self._kv.get(key)
        return entry[0] if entry is not None else None

    async def set(self, key: str, value: str, ex: int | None = None) -> bool:
        exp = (time.monotonic() + float(ex)) if ex is not None else None
        self._kv[key] = (value, exp)
        return True

    async def delete(self, *keys: str) -> int:
        removed = 0
        for k in keys:
            if k in self._kv:
                del self._kv[k]
                removed += 1
        return removed

    async def ttl(self, key: str) -> int:
        self._purge_if_expired(key)
        entry = self._kv.get(key)
        if entry is None:
            return -2
        if entry[1] is None:
            return -1
        return max(1, int(entry[1] - time.monotonic()))

    async def incr_with_ttl(self, key: str, ttl_sec: int) -> int:
        self._purge_if_expired(key)
        entry = self._kv.get(key)
        if entry is None:
            self._kv[key] = ("1", time.monotonic() + float(ttl_sec))
            return 1
        new_val = int(entry[0]) + 1
        self._kv[key] = (str(new_val), entry[1])
        return new_val

    async def zadd(self, key: str, mapping: dict[str, float]) -> int:
        zset = self._zsets.setdefault(key, {})
        added = 0
        for member, score in mapping.items():
            if member not in zset:
                added += 1
            zset[member] = float(score)
        return added

    async def zrevrange(self, key: str, start: int, end: int) -> list[tuple[str, float]]:
        zset = self._zsets.get(key, {})
        ordered = sorted(zset.items(), key=lambda pair: (-pair[1], pair[0]))
        stop = None if end < 0 else end + 1
        return ordered[start:stop]

    async def zrevrank(self, key: str, member: str) -> int | None:
        zset = self._zsets.get(key, {})
        if member not in zset:
            return None
        ordered = sorted(zset.items(), key=lambda pair: (-pair[1], pair[0]))
        for idx, (m_id, _) in enumerate(ordered):
            if m_id == member:
                return idx
        return None

    async def zscore(self, key: str, member: str) -> float | None:
        return self._zsets.get(key, {}).get(member)

    async def zcard(self, key: str) -> int:
        return len(self._zsets.get(key, {}))

    async def hset(self, key: str, field: str, value: str) -> None:
        self._hashes.setdefault(key, {})[field] = value

    async def hget(self, key: str, field: str) -> str | None:
        return self._hashes.get(key, {}).get(field)


class RedisGateway:
    """Единый фасад работы с неймспейсами Redis 7 (idem:*, pvp:battle:*, pvp:bucket:*, lb:*)."""

    def __init__(self, use_memory: bool = False) -> None:
        self._use_memory = use_memory
        self._redis: Redis | None = None if use_memory else Redis.from_url(settings.redis_url, decode_responses=True)
        self._mem = InMemoryRedisFallback()

    async def close(self) -> None:
        if self._redis is not None:
            await self._redis.aclose()

    async def get_idempotent_response(self, player_id: str, request_id: UUID) -> dict[str, Any] | None:
        key = build_idempotency_key(player_id, request_id)
        raw = await (self._mem.get(key) if self._use_memory or self._redis is None else self._redis.get(key))
        return json.loads(raw) if raw else None

    async def set_idempotent_response(
        self,
        player_id: str,
        request_id: UUID,
        envelope: dict[str, Any],
        ttl_sec: int | None = None,
    ) -> None:
        key = build_idempotency_key(player_id, request_id)
        ttl = ttl_sec or settings.idempotency_ttl_seconds
        payload = json.dumps(envelope, ensure_ascii=False)
        if self._use_memory or self._redis is None:
            await self._mem.set(key, payload, ex=ttl)
        else:
            await self._redis.set(key, payload, ex=ttl)

    async def save_pvp_battle(self, battle_id: str, player_id: str, session_data: dict[str, Any]) -> None:
        """Сохраняет активную сессию взлома в pvp:battle:{battle_id} с TTL 15 минут (technical GDD 3.5)."""
        ttl = settings.pvp_battle_ttl_seconds
        raw = json.dumps(session_data, ensure_ascii=False)
        b_key = f"pvp:battle:{battle_id}"
        p_key = f"pvp:active:{player_id}"
        if self._use_memory or self._redis is None:
            await self._mem.set(b_key, raw, ex=ttl)
            await self._mem.set(p_key, battle_id, ex=ttl)
        else:
            await self._redis.set(b_key, raw, ex=ttl)
            await self._redis.set(p_key, battle_id, ex=ttl)

    async def get_pvp_battle(self, battle_id: str) -> tuple[dict[str, Any] | None, int]:
        b_key = f"pvp:battle:{battle_id}"
        if self._use_memory or self._redis is None:
            raw = await self._mem.get(b_key)
            ttl = await self._mem.ttl(b_key)
        else:
            raw = await self._redis.get(b_key)
            ttl = await self._redis.ttl(b_key)
        return (json.loads(raw), max(0, ttl)) if raw else (None, 0)

    async def get_active_player_battle_id(self, player_id: str) -> str | None:
        p_key = f"pvp:active:{player_id}"
        return await (self._mem.get(p_key) if self._use_memory or self._redis is None else self._redis.get(p_key))

    async def clear_pvp_battle(self, battle_id: str, player_id: str) -> None:
        b_key = f"pvp:battle:{battle_id}"
        p_key = f"pvp:active:{player_id}"
        if self._use_memory or self._redis is None:
            await self._mem.delete(b_key, p_key)
        else:
            await self._redis.delete(b_key, p_key)

    async def upsert_pvp_bucket(self, rating: int, candidate_id: str, snapshot: dict[str, Any]) -> None:
        tier = max(0, rating // 200)
        b_key = f"pvp:bucket:{tier}"
        raw = json.dumps(snapshot, ensure_ascii=False)
        if self._use_memory or self._redis is None:
            await self._mem.hset(b_key, candidate_id, raw)
        else:
            await self._redis.hset(b_key, candidate_id, raw)

    async def check_rate_limit(self, scope: str, subject: str, limit: int, window_sec: int) -> tuple[bool, int]:
        key = f"rl:{scope}:{subject}"
        if self._use_memory or self._redis is None:
            count = await self._mem.incr_with_ttl(key, window_sec)
        else:
            count = int(await self._redis.incr(key))
            if count == 1:
                await self._redis.expire(key, window_sec)
        return count <= limit, count

    async def update_leaderboard_entry(
        self,
        board_type: str,
        member_id: str,
        score: float,
        display_name: str,
        clan_tag: str = "",
    ) -> None:
        z_key = LEADERBOARD_KEYS[board_type]
        m_key = f"{z_key}:meta"
        meta_raw = json.dumps({"display_name": display_name, "clan_tag": clan_tag}, ensure_ascii=False)
        if self._use_memory or self._redis is None:
            await self._mem.zadd(z_key, {member_id: float(score)})
            await self._mem.hset(m_key, member_id, meta_raw)
        else:
            await self._redis.zadd(z_key, {member_id: float(score)})
            await self._redis.hset(m_key, member_id, meta_raw)

    async def fetch_leaderboard_slice(
        self,
        board_type: str,
        member_id: str,
        top_n: int = 8,
    ) -> tuple[list[tuple[str, float, dict[str, str]]], int, float, int]:
        z_key = LEADERBOARD_KEYS[board_type]
        m_key = f"{z_key}:meta"
        if self._use_memory or self._redis is None:
            top_pairs = await self._mem.zrevrange(z_key, 0, top_n - 1)
            rank_0 = await self._mem.zrevrank(z_key, member_id)
            p_score = await self._mem.zscore(z_key, member_id)
            total = await self._mem.zcard(z_key)
        else:
            raw_pairs = await self._redis.zrevrange(z_key, 0, top_n - 1, withscores=True)
            top_pairs = [(str(m), float(s)) for m, s in raw_pairs]
            rank_0 = await self._redis.zrevrank(z_key, member_id)
            raw_sc = await self._redis.zscore(z_key, member_id)
            p_score = float(raw_sc) if raw_sc is not None else None
            total = int(await self._redis.zcard(z_key))

        enriched: list[tuple[str, float, dict[str, str]]] = []
        for m_id, sc in top_pairs:
            raw_meta = await (self._mem.hget(m_key, m_id) if self._use_memory or self._redis is None else self._redis.hget(m_key, m_id))
            meta = json.loads(raw_meta) if raw_meta else {"display_name": m_id, "clan_tag": ""}
            enriched.append((m_id, sc, meta))

        rank_1 = (rank_0 + 1) if rank_0 is not None else max(1, total + 1)
        return enriched, rank_1, float(p_score or 0.0), max(1, total)
