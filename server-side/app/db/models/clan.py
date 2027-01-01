"""Модели Кланов (до 20 участников), пула чипов Кланового ЦОД и анти-абьюз защиты еженедельных войн."""

from __future__ import annotations

from datetime import datetime
from typing import Any

from sqlalchemy import Boolean, CheckConstraint, DateTime, Float, ForeignKey, Integer, String
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import Mapped, mapped_column

from app.core.time_utils import utc_now_dt
from app.db.base_class import Base


class ClanRecord(Base):
    """Клан, его Клановый ЦОД из лучших чипов участников и очки еженедельной войны."""

    __tablename__ = "clans"

    clan_id: Mapped[str] = mapped_column(String(64), primary_key=True)
    clan_tag: Mapped[str] = mapped_column(String(8), unique=True, index=True, nullable=False)
    clan_name: Mapped[str] = mapped_column(String(32), nullable=False)
    min_chip_score: Mapped[float] = mapped_column(Float, nullable=False, default=0.0)
    open_join: Mapped[bool] = mapped_column(Boolean, nullable=False, default=True)

    clan_dc_power: Mapped[float] = mapped_column(Float, index=True, nullable=False, default=38000.0)
    clan_income_per_min: Mapped[float] = mapped_column(Float, nullable=False, default=58900000.0)
    pool_chips_json: Mapped[list[dict[str, Any]]] = mapped_column(JSONB, nullable=False, default=list)
    war_week_bucket: Mapped[int] = mapped_column(Integer, nullable=False, default=0)

    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utc_now_dt)
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        default=utc_now_dt,
        onupdate=utc_now_dt,
    )


class ClanMemberRecord(Base):
    """Участник клана с ролью (leader/coleader/member) и долей дохода Кланового ЦОД."""

    __tablename__ = "clan_members"
    __table_args__ = (
        CheckConstraint(
            "income_share_pct >= 0 AND income_share_pct <= 100",
            name="ck_clan_members_share_pct",
        ),
    )

    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    clan_id: Mapped[str] = mapped_column(
        String(64),
        ForeignKey("clans.clan_id", ondelete="CASCADE"),
        index=True,
        nullable=False,
    )
    player_id: Mapped[str] = mapped_column(String(64), unique=True, index=True, nullable=False)
    nickname: Mapped[str] = mapped_column(String(16), nullable=False)
    role: Mapped[str] = mapped_column(String(16), nullable=False, default="member")
    best_chip_class: Mapped[str] = mapped_column(String(8), nullable=False, default="CPU")
    best_chip_name: Mapped[str] = mapped_column(String(32), nullable=False, default="ATLAS-C4")
    best_chip_score: Mapped[float] = mapped_column(Float, nullable=False, default=5000.0)
    weekly_contribution: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    income_share_pct: Mapped[int] = mapped_column(Integer, nullable=False, default=5)
    joined_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utc_now_dt)


class ClanWeeklyStatus(Base):
    """Анти-абьюз флаги еженедельной Клановой войны: защита от кика и лимит 1 сундук в неделю."""

    __tablename__ = "clan_weekly_statuses"

    player_id: Mapped[str] = mapped_column(String(64), primary_key=True)
    war_week_bucket: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    personal_weekly_pts: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    qualified_chest_despite_kick: Mapped[bool] = mapped_column(Boolean, nullable=False, default=False)
    qualified_war_rank: Mapped[int] = mapped_column(Integer, nullable=False, default=4)
    chest_claimed_this_week: Mapped[bool] = mapped_column(Boolean, nullable=False, default=False)
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        nullable=False,
        default=utc_now_dt,
        onupdate=utc_now_dt,
    )
