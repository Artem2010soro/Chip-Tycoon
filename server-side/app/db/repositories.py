"""Контракт репозитория игрового состояния и транзакционная in-memory реализация с row-level блокировками."""

from __future__ import annotations

import asyncio
import copy
import hashlib
from collections import defaultdict
from collections.abc import AsyncIterator
from contextlib import asynccontextmanager
from typing import Any, Protocol

from fastapi import HTTPException

from app.core.time_utils import utc_now_ts
from app.services.seed_factory import build_initial_player_state


def derive_player_id(device_fingerprint: str) -> str:
    """Генерирует стабильный публичный ID игрока из fingerprint устройства."""
    digest = hashlib.sha256(device_fingerprint.encode("utf-8")).hexdigest()[:24]
    return f"plr_{digest}"


def validate_non_negative_currencies(currencies: dict[str, Any]) -> None:
    """Защита от ухода балансов в минус (аналог CHECK-ограничения PostgreSQL)."""
    if float(currencies.get("money", 0.0)) < -0.001:
        raise HTTPException(status_code=400, detail="INSUFFICIENT_FUNDS: Недостаточно денег.")
    if int(currencies.get("crystals", 0)) < 0:
        raise HTTPException(status_code=400, detail="INSUFFICIENT_CRYSTALS: Недостаточно кристаллов.")
    if int(currencies.get("tech_points", 0)) < 0:
        raise HTTPException(status_code=400, detail="INSUFFICIENT_TECH_POINTS: Недостаточно очков технологий.")
    currencies["money"] = max(0.0, float(currencies.get("money", 0.0)))


class StateRepository(Protocol):
    """Абстракция транзакционного хранилища состояния игрока (PostgreSQL FOR UPDATE / InMemory Lock)."""

    async def get_or_create_guest(self, device_fingerprint: str, locale: str) -> tuple[dict[str, Any], bool]: ...

    async def bind_platform(self, player_id: str, provider: str, subject_id: str) -> dict[str, Any]: ...

    @asynccontextmanager
    async def lock_player_state(self, player_id: str) -> AsyncIterator[dict[str, Any]]: ...

    async def list_all_player_ids(self) -> list[str]: ...


class InMemoryStateRepository:
    """Транзакционный репозиторий с asyncio-блокировками строк (используется при STORAGE_BACKEND=memory)."""

    def __init__(self) -> None:
        self._states: dict[str, dict[str, Any]] = {}
        self._fingerprints: dict[str, str] = {}
        self._platform_links: dict[tuple[str, str], str] = {}
        self._locks: dict[str, asyncio.Lock] = defaultdict(asyncio.Lock)
        self.chip_records: list[dict[str, Any]] = []
        self.tx_records: list[dict[str, Any]] = []

    async def get_or_create_guest(self, device_fingerprint: str, locale: str) -> tuple[dict[str, Any], bool]:
        existing_id = self._fingerprints.get(device_fingerprint)
        if existing_id and existing_id in self._states:
            return copy.deepcopy(self._states[existing_id]), False

        pid = derive_player_id(device_fingerprint)
        async with self._locks[pid]:
            if pid in self._states:
                self._fingerprints[device_fingerprint] = pid
                return copy.deepcopy(self._states[pid]), False
            now_utc = utc_now_ts()
            fresh = build_initial_player_state(pid, "Asortini", locale, now_utc)
            self._states[pid] = fresh
            self._fingerprints[device_fingerprint] = pid
            return copy.deepcopy(fresh), True

    async def bind_platform(self, player_id: str, provider: str, subject_id: str) -> dict[str, Any]:
        key = (provider, subject_id)
        bound_owner = self._platform_links.get(key)
        if bound_owner is not None and bound_owner != player_id:
            raise HTTPException(status_code=409, detail="PLATFORM_ALREADY_BOUND: Аккаунт уже привязан к другому профилю.")

        async with self.lock_player_state(player_id) as state:
            self._platform_links[key] = player_id
            state["settings"]["cloud_linked"] = True
            return copy.deepcopy(state)

    @asynccontextmanager
    async def lock_player_state(self, player_id: str) -> AsyncIterator[dict[str, Any]]:
        async with self._locks[player_id]:
            if player_id not in self._states:
                self._states[player_id] = build_initial_player_state(player_id, "Asortini", "RU", utc_now_ts())
            working = copy.deepcopy(self._states[player_id])
            working["_new_chips"] = []
            working["_tx_logs"] = []
            yield working
            validate_non_negative_currencies(working["currencies"])
            new_chips: list[dict[str, Any]] = working.pop("_new_chips", [])
            tx_logs: list[dict[str, Any]] = working.pop("_tx_logs", [])
            self._states[player_id] = working
            self.chip_records.extend(new_chips)
            self.tx_records.extend(tx_logs)

    async def list_all_player_ids(self) -> list[str]:
        return list(self._states.keys())
