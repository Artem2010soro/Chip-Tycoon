from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    app_name: str = "Chip Tycoon Simulator API"
    app_version: str = "0.1.0-dev.1"
    app_env: str = "development"
    api_v1_prefix: str = "/api/v1"
    gzip_minimum_size: int = 512
    idempotency_ttl_seconds: int = 86400

    database_url: str = "postgresql+asyncpg://chiptycoon:chiptycoon_dev@localhost:5432/chiptycoon"
    redis_url: str = "redis://localhost:6379/0"

    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        extra="ignore",
    )


settings = Settings()
