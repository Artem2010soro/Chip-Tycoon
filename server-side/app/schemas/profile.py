from typing import Literal

from pydantic import BaseModel, ConfigDict, Field

from app.schemas.common import BaseActionRequest, CurrencyBalances

LeaderboardType = Literal["best_chip", "dc_power", "hack_rating", "clan_power"]


class PlayerStatsDTO(BaseModel):
    """Восемь ключевых показателей карточки Профиля игрока."""

    best_chip_score: float = Field(..., ge=0.0)
    datacenter_power: float = Field(..., ge=0.0)
    total_money_earned: float = Field(..., ge=0.0)
    chips_released: int = Field(..., ge=0)
    max_tech_node: str = Field(..., examples=["7NM", "3NM"])
    playtime_seconds: int = Field(..., ge=0)
    researches_completed: int = Field(..., ge=0)
    started_at_label: str = Field(..., examples=["дек. 2026"])


class WorldRanksDTO(BaseModel):
    """Сводка позиций игрока в мировых рейтингах."""

    hack_rank: int = Field(..., ge=1)
    hack_top_pct: int = Field(..., ge=1, le=100)
    best_chip_rank: int = Field(..., ge=1)
    best_chip_top_pct: int = Field(..., ge=1, le=100)
    dc_power_rank: int = Field(default=10000, ge=1)
    dc_power_top_pct: int = Field(default=10, ge=1, le=100)
    clan_rank: int = Field(default=100, ge=1)
    clan_top_pct: int = Field(default=5, ge=1, le=100)


class PlayerProfileDTO(BaseModel):
    """Публичные и сервисные данные профиля игрока (синхронизировано с LocalMockGateway)."""

    player_id: str
    nickname: str = Field(..., min_length=3, max_length=16)
    free_rename_available: bool = True
    rename_cost_crystals: int = Field(default=50, ge=0)
    country_code: str = Field(default="RU", min_length=2, max_length=2)
    country_name: str = "РОССИЯ"
    clan_tag: str = ""
    clan_name: str = ""
    tech_node_label: str = "7NM"
    chip_slot_summary: str = "ЧИП 1 ИЗ 2"
    datacenter_power: float = Field(default=0.0, ge=0.0)
    best_chip_score: float = Field(default=0.0, ge=0.0)
    hack_rating: int = Field(default=1000, ge=0)
    created_at_label: str = "дек. 2026 г."
    stats: PlayerStatsDTO
    world_ranks: WorldRanksDTO


class ClientSettingsDTO(BaseModel):
    """Пользовательские настройки клиента и уведомлений."""

    music_volume: int = Field(default=30, ge=0, le=100)
    sfx_volume: int = Field(default=30, ge=0, le=100)
    haptics_enabled: bool = True
    battery_saver: bool = False
    notifications_enabled: bool = True
    notify_daily: bool = True
    notify_timers: bool = True
    notify_clan: bool = True
    language: str = "RU"
    cloud_linked: bool = False
    community_reward_claimed: bool = False
    update_channel: str = "dev"


class GuestAuthRequest(BaseActionRequest):
    """Запрос создания или входа по гостевому токену устройства."""

    device_fingerprint: str = Field(..., min_length=8, max_length=128)
    platform: Literal["android", "ios", "desktop"] = "android"
    locale: str = Field(default="RU", max_length=8)


class GuestAuthResponse(BaseModel):
    """Ответ авторизации гостевой сессии с начальным срезом профиля."""

    access_token: str
    token_type: Literal["bearer"] = "bearer"
    is_new_account: bool
    profile: PlayerProfileDTO
    currencies: CurrencyBalances
    settings: ClientSettingsDTO


class ProfileOverviewResponse(BaseModel):
    """Ответ чтения актуального профиля, балансов и настроек."""

    profile: PlayerProfileDTO
    currencies: CurrencyBalances
    settings: ClientSettingsDTO


class BindPlatformPayload(BaseModel):
    """Параметры привязки Google Play Games или Apple Game Center к текущему аккаунту."""

    model_config = ConfigDict(extra="forbid")

    provider: Literal["google", "apple"]
    platform_token: str = Field(..., min_length=6, max_length=512)


class BindPlatformRequest(BaseActionRequest):
    """Идемпотентный запрос привязки платформенного аккаунта."""

    payload: BindPlatformPayload


class BindPlatformResponse(BaseModel):
    """Подтверждение привязки облачного профиля и обновлённый JWT."""

    access_token: str
    provider: Literal["google", "apple"]
    cloud_linked: bool = True
    profile: PlayerProfileDTO
    settings: ClientSettingsDTO


class UpdateSettingsPatch(BaseModel):
    """Частичное обновление настроек игрока."""

    model_config = ConfigDict(extra="forbid")

    music_volume: int | None = Field(default=None, ge=0, le=100)
    sfx_volume: int | None = Field(default=None, ge=0, le=100)
    haptics_enabled: bool | None = None
    battery_saver: bool | None = None
    notifications_enabled: bool | None = None
    notify_daily: bool | None = None
    notify_timers: bool | None = None
    notify_clan: bool | None = None
    language: str | None = Field(default=None, max_length=8)
    cloud_linked: bool | None = None
    update_channel: str | None = Field(default=None, max_length=16)


class UpdateSettingsRequest(BaseActionRequest):
    """Идемпотентный запрос сохранения настроек."""

    payload: UpdateSettingsPatch


class RenamePlayerPayload(BaseModel):
    """Параметры смены имени профиля."""

    model_config = ConfigDict(extra="forbid")

    new_nickname: str = Field(..., min_length=3, max_length=16)


class RenamePlayerRequest(BaseActionRequest):
    """Идемпотентный запрос смены никнейма (1-й раз бесплатно, далее за Кристаллы)."""

    payload: RenamePlayerPayload


class RenamePlayerResponse(BaseModel):
    """Результат смены никнейма с обновлённым балансом кристаллов."""

    profile: PlayerProfileDTO
    currencies: CurrencyBalances


class LeaderboardEntryDTO(BaseModel):
    """Строка глобальной таблицы лидеров (из Redis Sorted Sets на Этапе 5)."""

    rank: int = Field(..., ge=1)
    display_name: str
    clan_tag: str = ""
    score: float = Field(..., ge=0.0)
    is_player: bool = False


class LeaderboardResponseDTO(BaseModel):
    """Ответ одного из 4 глобальных рейтингов с закреплённой позицией игрока."""

    board_type: LeaderboardType
    title: str
    is_integer_score: bool = False
    entries: list[LeaderboardEntryDTO]
    player_entry: LeaderboardEntryDTO
    shop: dict[str, object] | None = None
