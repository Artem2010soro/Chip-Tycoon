"""PostgreSQL 16 репозиторий на SQLAlchemy 2.0 (asyncpg) со строгой блокировкой SELECT ... FOR UPDATE."""

from __future__ import annotations

import copy
from collections.abc import AsyncIterator
from contextlib import asynccontextmanager
from datetime import datetime, timezone
from typing import Any
from uuid import UUID

from fastapi import HTTPException
from sqlalchemy import select

from app.core.time_utils import utc_now_dt, utc_now_ts
from app.db.models.clan import ClanWeeklyStatus
from app.db.models.hardware import ChipBlueprintRecord, PlayerWorldState
from app.db.models.player import EconomyTransaction, PlayerAccount, PlayerWallet
from app.db.repositories import derive_player_id, validate_non_negative_currencies
from app.db.session import get_session_factory
from app.services.seed_factory import build_initial_player_state


class PostgresStateRepository:
    """Атомарное хранение профиля, кошелька и JSONB-мира игрока в PostgreSQL 16 с SELECT ... FOR UPDATE."""

    async def get_or_create_guest(self, device_fingerprint: str, locale: str) -> tuple[dict[str, Any], bool]:
        factory = get_session_factory()
        async with factory() as session:
            async with session.begin():
                stmt = select(PlayerAccount).where(PlayerAccount.device_fingerprint == device_fingerprint).with_for_update()
                acc = (await session.execute(stmt)).scalar_one_or_none()
                if acc is not None:
                    wallet = (
                        await session.execute(
                            select(PlayerWallet).where(PlayerWallet.player_id == acc.player_id).with_for_update()
                        )
                    ).scalar_one()
                    world = (
                        await session.execute(
                            select(PlayerWorldState).where(PlayerWorldState.player_id == acc.player_id).with_for_update()
                        )
                    ).scalar_one()
                    weekly = (
                        await session.execute(
                            select(ClanWeeklyStatus).where(ClanWeeklyStatus.player_id == acc.player_id).with_for_update()
                        )
                    ).scalar_one_or_none()
                    return _assemble_state_dict(acc, wallet, world, weekly), False

                pid = derive_player_id(device_fingerprint)
                now_utc = utc_now_ts()
                seed = build_initial_player_state(pid, "Asortini", locale, now_utc)
                _insert_seed_models(session, pid, device_fingerprint, seed)
                return copy.deepcopy(seed), True

    async def bind_platform(self, player_id: str, provider: str, subject_id: str) -> dict[str, Any]:
        factory = get_session_factory()
        col = PlayerAccount.google_sub if provider == "google" else PlayerAccount.apple_sub
        async with factory() as session:
            async with session.begin():
                conflict = (await session.execute(select(PlayerAccount).where(col == subject_id))).scalar_one_or_none()
                if conflict is not None and conflict.player_id != player_id:
                    raise HTTPException(status_code=409, detail="PLATFORM_ALREADY_BOUND: Аккаунт уже привязан.")
                acc = (
                    await session.execute(
                        select(PlayerAccount).where(PlayerAccount.player_id == player_id).with_for_update()
                    )
                ).scalar_one()
                if provider == "google":
                    acc.google_sub = subject_id
                else:
                    acc.apple_sub = subject_id
                settings_copy = dict(acc.settings_json or {})
                settings_copy["cloud_linked"] = True
                acc.settings_json = settings_copy

        async with self.lock_player_state(player_id) as state:
            return copy.deepcopy(state)

    @asynccontextmanager
    async def lock_player_state(self, player_id: str) -> AsyncIterator[dict[str, Any]]:
        """Открывает транзакцию PostgreSQL с SELECT ... FOR UPDATE на профиле, кошельке и мире игрока."""
        factory = get_session_factory()
        async with factory() as session:
            async with session.begin():
                acc = (
                    await session.execute(
                        select(PlayerAccount).where(PlayerAccount.player_id == player_id).with_for_update()
                    )
                ).scalar_one_or_none()
                if acc is None:
                    seed = build_initial_player_state(player_id, "Asortini", "RU", utc_now_ts())
                    _insert_seed_models(session, player_id, f"fp_{player_id}", seed)
                    await session.flush()
                    acc = (
                        await session.execute(
                            select(PlayerAccount).where(PlayerAccount.player_id == player_id).with_for_update()
                        )
                    ).scalar_one()

                wallet = (
                    await session.execute(
                        select(PlayerWallet).where(PlayerWallet.player_id == player_id).with_for_update()
                    )
                ).scalar_one()
                world = (
                    await session.execute(
                        select(PlayerWorldState).where(PlayerWorldState.player_id == player_id).with_for_update()
                    )
                ).scalar_one()
                weekly = (
                    await session.execute(
                        select(ClanWeeklyStatus).where(ClanWeeklyStatus.player_id == player_id).with_for_update()
                    )
                ).scalar_one_or_none()

                working = _assemble_state_dict(acc, wallet, world, weekly)
                working["_new_chips"] = []
                working["_tx_logs"] = []

                yield working

                validate_non_negative_currencies(working["currencies"])
                _apply_state_to_models(session, acc, wallet, world, weekly, working)

    async def list_all_player_ids(self) -> list[str]:
        factory = get_session_factory()
        async with factory() as session:
            rows = (await session.execute(select(PlayerAccount.player_id))).scalars().all()
            return list(rows)


def _insert_seed_models(session: Any, player_id: str, fingerprint: str, seed: dict[str, Any]) -> None:
    prof = seed["profile"]
    cur = seed["currencies"]
    clan = seed["clan"]
    acc = PlayerAccount(
        player_id=player_id,
        device_fingerprint=fingerprint,
        nickname=prof["nickname"],
        free_rename_available=bool(prof["free_rename_available"]),
        country_code=prof["country_code"],
        country_name=prof["country_name"],
        clan_id=clan.get("clan_id") or None,
        clan_tag=prof["clan_tag"],
        clan_name=prof["clan_name"],
        tech_node_label=prof["tech_node_label"],
        datacenter_power=float(prof["datacenter_power"]),
        best_chip_score=float(prof["best_chip_score"]),
        hack_rating=int(prof["hack_rating"]),
        stats_json={"stats": prof["stats"], "world_ranks": prof["world_ranks"]},
        settings_json=seed["settings"],
    )
    wallet = PlayerWallet(
        player_id=player_id,
        money=float(cur["money"]),
        crystals=int(cur["crystals"]),
        tech_points=int(cur["tech_points"]),
    )
    world = PlayerWorldState(
        player_id=player_id,
        economy_json=seed["economy"],
        datacenter_json=seed["datacenter"],
        chip_designer_json=seed["chip_designer"],
        chip_inventory_json=seed["chip_inventory"],
        laboratory_json=seed["laboratory"],
        market_json=seed["market"],
        pvp_json=seed["pvp"],
        shop_json=seed["shop"],
        pending_afk_json=seed["pending_afk_report"],
        notifications_json=seed["notifications"],
        last_claim_time=utc_now_dt(),
    )
    weekly = ClanWeeklyStatus(
        player_id=player_id,
        war_week_bucket=utc_now_ts() // (7 * 86400),
        personal_weekly_pts=int(clan.get("personal_weekly_pts", 0)),
        qualified_chest_despite_kick=bool(clan.get("qualified_chest_despite_kick", False)),
        qualified_war_rank=int(clan.get("qualified_war_rank", 3)),
        chest_claimed_this_week=bool(clan.get("anti_abuse_chest_locked_this_week", False)),
    )
    session.add_all([acc, wallet, world, weekly])


def _assemble_state_dict(
    acc: PlayerAccount,
    wallet: PlayerWallet,
    world: PlayerWorldState,
    weekly: ClanWeeklyStatus | None,
) -> dict[str, Any]:
    meta_stats = acc.stats_json or {}
    clan_data = dict((world.pvp_json or {}).get("_clan_snapshot") or {})
    if not clan_data:
        clan_data = build_initial_player_state(acc.player_id, acc.nickname, "RU", utc_now_ts())["clan"]
    if weekly is not None:
        clan_data["personal_weekly_pts"] = weekly.personal_weekly_pts
        clan_data["qualified_chest_despite_kick"] = weekly.qualified_chest_despite_kick
        clan_data["qualified_war_rank"] = weekly.qualified_war_rank
        clan_data["anti_abuse_chest_locked_this_week"] = weekly.chest_claimed_this_week

    pvp_clean = {k: v for k, v in (world.pvp_json or {}).items() if k != "_clan_snapshot"}
    return copy.deepcopy({
        "profile": {
            "player_id": acc.player_id,
            "nickname": acc.nickname,
            "free_rename_available": acc.free_rename_available,
            "rename_cost_crystals": 50,
            "country_code": acc.country_code,
            "country_name": acc.country_name,
            "clan_tag": acc.clan_tag,
            "clan_name": acc.clan_name,
            "tech_node_label": acc.tech_node_label,
            "chip_slot_summary": "ЧИП 3 ИЗ 4",
            "datacenter_power": acc.datacenter_power,
            "best_chip_score": acc.best_chip_score,
            "hack_rating": acc.hack_rating,
            "created_at_label": "янв. 2027 г.",
            "stats": meta_stats.get("stats", {}),
            "world_ranks": meta_stats.get("world_ranks", {}),
        },
        "currencies": {"money": wallet.money, "crystals": wallet.crystals, "tech_points": wallet.tech_points},
        "economy": world.economy_json,
        "settings": acc.settings_json,
        "shop": world.shop_json,
        "datacenter": world.datacenter_json,
        "chip_designer": world.chip_designer_json,
        "chip_inventory": world.chip_inventory_json,
        "laboratory": world.laboratory_json,
        "market": world.market_json,
        "pvp": pvp_clean,
        "clan": clan_data,
        "pending_afk_report": world.pending_afk_json,
        "notifications": world.notifications_json,
    })


def _apply_state_to_models(
    session: Any,
    acc: PlayerAccount,
    wallet: PlayerWallet,
    world: PlayerWorldState,
    weekly: ClanWeeklyStatus | None,
    working: dict[str, Any],
) -> None:
    prof = working["profile"]
    cur = working["currencies"]
    clan = working["clan"]

    acc.nickname = str(prof["nickname"])
    acc.free_rename_available = bool(prof["free_rename_available"])
    acc.clan_id = str(clan.get("clan_id", "")) or None
    acc.clan_tag = str(prof.get("clan_tag", ""))
    acc.clan_name = str(prof.get("clan_name", ""))
    acc.tech_node_label = str(prof.get("tech_node_label", "7NM"))
    acc.datacenter_power = float(prof.get("datacenter_power", 0.0))
    acc.best_chip_score = float(prof.get("best_chip_score", 0.0))
    acc.hack_rating = int(prof.get("hack_rating", 1000))
    acc.stats_json = {"stats": prof.get("stats", {}), "world_ranks": prof.get("world_ranks", {})}
    acc.settings_json = working["settings"]

    wallet.money = float(cur["money"])
    wallet.crystals = int(cur["crystals"])
    wallet.tech_points = int(cur["tech_points"])

    pvp_with_clan = dict(working["pvp"])
    pvp_with_clan["_clan_snapshot"] = clan

    world.economy_json = working["economy"]
    world.datacenter_json = working["datacenter"]
    world.chip_designer_json = working["chip_designer"]
    world.chip_inventory_json = working["chip_inventory"]
    world.laboratory_json = working["laboratory"]
    world.market_json = working["market"]
    world.pvp_json = pvp_with_clan
    world.shop_json = working["shop"]
    world.pending_afk_json = working["pending_afk_report"]
    world.notifications_json = working["notifications"]
    last_ts = int(working["economy"].get("last_claim_utc", utc_now_ts()))
    world.last_claim_time = datetime.fromtimestamp(last_ts, tz=timezone.utc)

    if weekly is not None:
        weekly.personal_weekly_pts = int(clan.get("personal_weekly_pts", 0))
        weekly.qualified_chest_despite_kick = bool(clan.get("qualified_chest_despite_kick", False))
        weekly.qualified_war_rank = int(clan.get("qualified_war_rank", 4))
        weekly.chest_claimed_this_week = bool(clan.get("anti_abuse_chest_locked_this_week", False))

    for c_rec in working.pop("_new_chips", []):
        session.add(
            ChipBlueprintRecord(
                chip_id=c_rec["chip_id"],
                player_id=acc.player_id,
                schema_version=1,
                chip_type=c_rec["chip_class"],
                model_name=c_rec["model_name"],
                tech_node=c_rec["tech_node"],
                grid_size=int(c_rec["grid_size"]),
                effective_power=float(c_rec["compute_score"]),
                memory_bw_gbps=float(c_rec["memory_bw_gbps"]),
                wattage=float(c_rec["power_watts"]),
                heat_output_watts=float(c_rec["heat_output_watts"]),
                tdp_limit_watts=float(c_rec["tdp_limit_watts"]),
                tdp_throttle_pct=float(c_rec["local_throttling_pct"]),
                signature_hash=c_rec["signature"],
                location=c_rec.get("location", "inventory"),
                blueprint_json=c_rec.get("blueprint_json", {}),
            )
        )

    for tx in working.pop("_tx_logs", []):
        session.add(
            EconomyTransaction(
                player_id=acc.player_id,
                request_id=UUID(str(tx["request_id"])),
                action_kind=str(tx["action_kind"]),
                money_delta=float(tx.get("money_delta", 0.0)),
                crystals_delta=int(tx.get("crystals_delta", 0)),
                tech_points_delta=int(tx.get("tech_points_delta", 0)),
                meta_json=tx.get("meta", {}),
            )
        )
