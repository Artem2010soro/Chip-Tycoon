"""Единый реестр Base.metadata со всеми импортированными моделями для Alembic (скилл db-migrations)."""

from app.db.base_class import Base
from app.db.models.clan import ClanMemberRecord, ClanRecord, ClanWeeklyStatus
from app.db.models.hardware import ChipBlueprintRecord, PlayerWorldState
from app.db.models.player import EconomyTransaction, PlayerAccount, PlayerWallet

__all__ = [
    "Base",
    "ChipBlueprintRecord",
    "ClanMemberRecord",
    "ClanRecord",
    "ClanWeeklyStatus",
    "EconomyTransaction",
    "PlayerAccount",
    "PlayerWallet",
    "PlayerWorldState",
]
