---
trigger: always_on
description: "Защита утверждённого технологического стека Chip Tycoon Simulator (Godot 4.8 + FastAPI + PostgreSQL 16 + Redis 7)."
---

# Stack Lock (Chip Tycoon Simulator)

Используй только утверждённый стек из `docs/STACK.md`:
- **Клиент:** Godot `4.8` (`Forward Mobile`, портрет `1080×2400`), строго типизированный `GDScript 2.0`, процедурный векторный UI (`StyleBoxFlat`, `_draw()`, `UiPalette`, `FontRegistry`).
- **Сервер:** Python `3.12+`, `FastAPI`, `Pydantic v2`, `SQLAlchemy 2.0` (`asyncpg`), `Alembic`, `PostgreSQL 16` (`JSONB`), `Redis 7` (`Sorted Sets`, TTL-ключи), Docker Compose.
- **Сеть:** Stateless HTTPS REST/JSON + Gzip, идемпотентность по `request_id` (UUID v4), расчёт таймеров и AFK строго по `server_utc`.

Не предлагай и не добавляй без прямого запроса пользователя:
- C# / GDExtension в клиентский проект;
- WebSockets вместо REST + Gzip для базовой экономики;
- SQLite / TypeORM / сторонние ORM вместо SQLAlchemy 2.0 + PostgreSQL;
- имя класса `ColorPalette` в GDScript (конфликт со встроенным классом Godot 4.4+ — всегда используй `UiPalette`).
