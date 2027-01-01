from typing import Literal

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    app_name: str = "Chip Tycoon Simulator API"
    app_version: str = "0.1.0-dev.7"
    app_env: str = "development"
    api_v1_prefix: str = "/api/v1"
    gzip_minimum_size: int = 512
    idempotency_ttl_seconds: int = 86400
    pvp_battle_ttl_seconds: int = 900

    jwt_secret_key: str = "chip-tycoon-dev-hmac-secret-change-in-prod-32b"
    jwt_algorithm: str = "HS256"
    jwt_expire_seconds: int = 30 * 86400
    s2s_ad_webhook_secret: str = "chip-tycoon-dev-s2s-ad-secret"
    trusted_proxy_ips: str = "127.0.0.1,::1"

    storage_backend: Literal["postgres", "memory"] = "postgres"
    database_url: str = "postgresql+asyncpg://chiptycoon:chiptycoon_dev@localhost:5432/chiptycoon"
    redis_url: str = "redis://localhost:6379/0"

    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        extra="ignore",
    )


settings = Settings()
