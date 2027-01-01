"""Модели JSONB-чертежей чипов и агрегированного состояния игрового мира игрока."""

from __future__ import annotations

from datetime import datetime
from typing import Any

from sqlalchemy import DateTime, Float, ForeignKey, Index, Integer, String
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import Mapped, mapped_column

from app.core.time_utils import utc_now_dt
from app.db.base_class import Base


class ChipBlueprintRecord(Base):
    """Валидированный сервером чип: сетка модулей в JSONB + индексируемые колонки для выборок."""

    __tablename__ = "chip_blueprints"
    __table_args__ = (
        Index("ix_chip_blueprints_player_loc", "player_id", "location"),
        Index("ix_chip_blueprints_json_gin", "blueprint_json", postgresql_using="gin"),
    )

    chip_id: Mapped[str] = mapped_column(String(64), primary_key=True)
    player_id: Mapped[str] = mapped_column(
        String(64),
        ForeignKey("players.player_id", ondelete="CASCADE"),
        index=True,
        nullable=False,
    )
    schema_version: Mapped[int] = mapped_column(Integer, nullable=False, default=1)
    chip_type: Mapped[str] = mapped_column(String(8), index=True, nullable=False)
    model_name: Mapped[str] = mapped_column(String(32), nullable=False)
    tech_node: Mapped[str] = mapped_column(String(16), nullable=False, default="7NM")
    grid_size: Mapped[int] = mapped_column(Integer, nullable=False, default=4)

    effective_power: Mapped[float] = mapped_column(Float, index=True, nullable=False)
    memory_bw_gbps: Mapped[float] = mapped_column(Float, nullable=False, default=0.0)
    wattage: Mapped[float] = mapped_column(Float, nullable=False)
    heat_output_watts: Mapped[float] = mapped_column(Float, nullable=False, default=0.0)
    tdp_limit_watts: Mapped[float] = mapped_column(Float, nullable=False, default=95.0)
    tdp_throttle_pct: Mapped[float] = mapped_column(Float, nullable=False, default=0.0)
    signature_hash: Mapped[str] = mapped_column(String(64), nullable=False)
    location: Mapped[str] = mapped_column(String(16), nullable=False, default="inventory")

    blueprint_json: Mapped[dict[str, Any]] = mapped_column(JSONB, nullable=False, default=dict)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utc_now_dt)


class PlayerWorldState(Base):
    """Долгосрочные срезы ЦОД, Лаборатории (UTC-таймеры), Рынка, PvP и Магазина игрока в PostgreSQL."""

    __tablename__ = "player_world_states"

    player_id: Mapped[str] = mapped_column(
        String(64),
        ForeignKey("players.player_id", ondelete="CASCADE"),
        primary_key=True,
    )
    economy_json: Mapped[dict[str, Any]] = mapped_column(JSONB, nullable=False, default=dict)
    datacenter_json: Mapped[dict[str, Any]] = mapped_column(JSONB, nullable=False, default=dict)
    chip_designer_json: Mapped[dict[str, Any]] = mapped_column(JSONB, nullable=False, default=dict)
    chip_inventory_json: Mapped[list[dict[str, Any]]] = mapped_column(JSONB, nullable=False, default=list)
    laboratory_json: Mapped[dict[str, Any]] = mapped_column(JSONB, nullable=False, default=dict)
    market_json: Mapped[dict[str, Any]] = mapped_column(JSONB, nullable=False, default=dict)
    pvp_json: Mapped[dict[str, Any]] = mapped_column(JSONB, nullable=False, default=dict)
    shop_json: Mapped[dict[str, Any]] = mapped_column(JSONB, nullable=False, default=dict)
    pending_afk_json: Mapped[dict[str, Any]] = mapped_column(JSONB, nullable=False, default=dict)
    notifications_json: Mapped[dict[str, Any]] = mapped_column(JSONB, nullable=False, default=dict)

    last_claim_time: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utc_now_dt)
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        default=utc_now_dt,
        onupdate=utc_now_dt,
    )
