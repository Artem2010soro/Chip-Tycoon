"""Модели игрока, кошелька валют (с защитой FOR UPDATE и CHECK >= 0) и журнала транзакций."""

from __future__ import annotations

from datetime import datetime
from typing import Any
from uuid import UUID, uuid4

from sqlalchemy import Boolean, CheckConstraint, DateTime, Float, ForeignKey, Index, Integer, String
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.dialects.postgresql import UUID as PG_UUID
from sqlalchemy.orm import Mapped, mapped_column

from app.core.time_utils import utc_now_dt
from app.db.base_class import Base


class PlayerAccount(Base):
    """Учётная запись игрока (гостевой fingerprint + опциональная привязка Google Play / Apple)."""

    __tablename__ = "players"

    player_id: Mapped[str] = mapped_column(String(64), primary_key=True)
    device_fingerprint: Mapped[str] = mapped_column(String(128), unique=True, index=True, nullable=False)
    google_sub: Mapped[str | None] = mapped_column(String(128), unique=True, nullable=True)
    apple_sub: Mapped[str | None] = mapped_column(String(128), unique=True, nullable=True)

    nickname: Mapped[str] = mapped_column(String(16), nullable=False, default="Asortini")
    free_rename_available: Mapped[bool] = mapped_column(Boolean, nullable=False, default=True)
    country_code: Mapped[str] = mapped_column(String(2), nullable=False, default="RU")
    country_name: Mapped[str] = mapped_column(String(32), nullable=False, default="РОССИЯ")
    clan_id: Mapped[str | None] = mapped_column(String(64), index=True, nullable=True)
    clan_tag: Mapped[str] = mapped_column(String(8), nullable=False, default="")
    clan_name: Mapped[str] = mapped_column(String(32), nullable=False, default="")
    tech_node_label: Mapped[str] = mapped_column(String(16), nullable=False, default="7NM")

    datacenter_power: Mapped[float] = mapped_column(Float, nullable=False, default=14200.0)
    best_chip_score: Mapped[float] = mapped_column(Float, nullable=False, default=9580.0)
    hack_rating: Mapped[int] = mapped_column(Integer, index=True, nullable=False, default=1484)

    stats_json: Mapped[dict[str, Any]] = mapped_column(JSONB, nullable=False, default=dict)
    settings_json: Mapped[dict[str, Any]] = mapped_column(JSONB, nullable=False, default=dict)

    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utc_now_dt)
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        default=utc_now_dt,
        onupdate=utc_now_dt,
    )


class PlayerWallet(Base):
    """Атомарный кошелёк игрока (блокируется через SELECT ... FOR UPDATE, баланс строго >= 0)."""

    __tablename__ = "player_wallets"
    __table_args__ = (
        CheckConstraint(
            "money >= 0 AND crystals >= 0 AND tech_points >= 0",
            name="ck_player_wallets_non_negative",
        ),
    )

    player_id: Mapped[str] = mapped_column(
        String(64),
        ForeignKey("players.player_id", ondelete="CASCADE"),
        primary_key=True,
    )
    money: Mapped[float] = mapped_column(Float, nullable=False, default=9660000000.0)
    crystals: Mapped[int] = mapped_column(Integer, nullable=False, default=251)
    tech_points: Mapped[int] = mapped_column(Integer, nullable=False, default=35)
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        default=utc_now_dt,
        onupdate=utc_now_dt,
    )


class EconomyTransaction(Base):
    """Аудит-журнал валютных операций и платежей для антифрода."""

    __tablename__ = "economy_transactions"
    __table_args__ = (
        Index("ix_economy_tx_player_created", "player_id", "created_at"),
    )

    tx_id: Mapped[UUID] = mapped_column(PG_UUID(as_uuid=True), primary_key=True, default=uuid4)
    player_id: Mapped[str] = mapped_column(String(64), index=True, nullable=False)
    request_id: Mapped[UUID] = mapped_column(PG_UUID(as_uuid=True), index=True, nullable=False)
    action_kind: Mapped[str] = mapped_column(String(48), nullable=False)
    money_delta: Mapped[float] = mapped_column(Float, nullable=False, default=0.0)
    crystals_delta: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    tech_points_delta: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    meta_json: Mapped[dict[str, Any]] = mapped_column(JSONB, nullable=False, default=dict)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utc_now_dt)
