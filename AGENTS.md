# Chip Tycoon Simulator — Правила репозитория для AI-агентов

Монорепозиторий мобильной игры **Chip Tycoon Simulator (Silicon & Server Tycoon)**:
* `GDD/` — каноническая документация геймдизайна, серверной архитектуры и поэтапного плана разработки.
* `client/` — клиент на **Godot 4.x (GDScript)**, портрет `1080×2400`, рендерер `Forward Mobile`.
* `server-side/` — авторитарный модульный монолит на **Python 3.12 + FastAPI + Pydantic v2 + SQLAlchemy 2.0 + PostgreSQL 16 + Redis 7**.

## Ключевые архитектурные инварианты
1. **UI-First + Dual-Mode Gateway:** Клиентский UI (`client/src/ui/`) никогда не мутирует балансы и состояние в `GameState` напрямую — все операции проходят через `BackendGateway` (`LocalMockGateway` на этапах прототипирования → `HttpApiGateway` для FastAPI) с идентичными JSON-контрактами (`ApiEnvelope` ↔ `app/schemas/common.py`).
2. **Семантическое версионирование (SemVer 2.0.0):** Номер версии `MAJOR.MINOR.PATCH` синхронизируется одновременно в `client/project.godot`, `server-side/pyproject.toml`, `server-side/app/core/config.py` и `CHANGELOG.md`.
3. **Эффективность решений (Solution Efficiency):** Останавливайся на первом достаточном уровне: `YAGNI → переиспользование утилит проекта (UiPalette, ThemeApplier, NumberFormatter, FontRegistry, ApiEnvelope) → стандартные средства Godot 4 / Python stdlib → уже установленные зависимости → минимум нового кода`. Никогда не пропускай валидацию, античит (`server_utc`, `request_id`), обработку ошибок и защиту от банкротства.

## Подключенные скиллы проекта (`.agents/skills/`)
* `changelog` — ведение `CHANGELOG.md` и синхронизация релизных версий SemVer.
* `conventional-commits` — формат коммитов со скоупами подсистем игры.
* `docs-decisions` — синхронизация решений в `GDD/` и контрактов `BackendGateway` ↔ FastAPI.
* `db-migrations` — жизненный цикл моделей SQLAlchemy 2.0, миграций Alembic, `JSONB` и ключей Redis.
* `client-perf-audit` — аудит FPS (60/30 FPS), `_draw()`, шейдеров и сетевого Gzip-бюджета.
* `server-ops` — read-first диагностика Docker-стека (`api`, `postgres`, `redis`, `nginx`).
* `net-security-ops` — защита периметра (DDoS-Guard / `real_ip`), Rate Limiting, идемпотентность `request_id` и античит.
* `thermo-nuclear-review` — глубокий аудит диффа на баги, уязвимости античита и рассинхрон контрактов.
* `thermo-nuclear-code-quality-review` — жёсткое ревью архитектуры, типизации и чистоты кода («код-дзюдо»).
* `thermos` — параллельный запуск обоих thermo-аудитов через субагентов Antigravity.
