# US-501: Схема PostgreSQL 16 (`JSONB`), миграции Alembic и адаптеры Redis 7

> **Эпик:** [Epic 5](epic-5-authoritative-backend.md) | **Модули:** `server-side/app/db/`, `server-side/alembic/` | **Статус:** ✅ Completed

---

## 👤 Пользовательская История (User Story)

- **Как** Авторитарный сервер игры,
- **Я хочу** хранить профили, кошельки валют, `JSONB`-чертежи чипов, состояние ЦОД, таймеры Лаборатории, Рынок, Кланы и транзакции в PostgreSQL 16 (через SQLAlchemy 2.0 `asyncpg` и Alembic), а кэш идемпотентности, активные PvP-бои (TTL 15 мин), корзины матчмейкинга и 4 мировых лидерборда — в Redis 7 (`Sorted Sets`),
- **Чтобы** обеспечить долговременную сохранность прогресса игроков, защиту от гонок (`SELECT ... FOR UPDATE`) и мгновенную отдачу рейтингов без нагрузки на БД.

---

## 📋 ТЗ для AI-агента (Task Spec)

- **Целевые модули:** `server-side/app/db/`, `server-side/alembic/`
- **Файлы для создания / изменения (`≤ 400` строк каждый):**
  - `server-side/app/db/base.py` [NEW] — `DeclarativeBase` + обязательный импорт всех ORM-моделей для автогенерации Alembic.
  - `server-side/app/db/session.py` [NEW] — асинхронный движок `create_async_engine`, фабрика `AsyncSession` и dependency `get_db_session`.
  - `server-side/app/db/models/player.py` [NEW] — таблицы `players`, `player_wallets` (`CHECK >= 0`, `FOR UPDATE`), `economy_transactions`.
  - `server-side/app/db/models/hardware.py` [NEW] — таблицы `chip_blueprints` (`JSONB` + типизированные агрегаты), `player_world_states` (`JSONB` срезы ЦОД, Лабы, Рынка, Магазина, PvP).
  - `server-side/app/db/models/clan.py` [NEW] — таблицы `clans`, `clan_members`, `clan_weekly_rewards` (анти-абьюз сундуков Топ-3).
  - `server-side/app/db/repositories.py` [NEW] — абстракция `StateRepository` (`PostgresStateRepository` с `SELECT ... FOR UPDATE` + `InMemoryStateRepository` с row-locks для тестового контура без внешних демонов).
  - `server-side/app/db/redis_client.py` [NEW] — асинхронный адаптер `RedisGateway` (`idem:{player_id}:{request_id}` TTL 24ч, `pvp:battle:{battle_id}` TTL 15м, `pvp:bucket:{tier}`, `lb:*` `Sorted Sets` + in-memory совместимый адаптер для `APP_ENV=test`).
  - `server-side/alembic.ini`, `server-side/alembic/env.py`, `server-side/alembic/versions/0001_initial_authoritative_schema.py` [NEW] — конфигурация и начальная миграция PostgreSQL 16.
- **Команды проверки:**
  - `server-side/.venv/Scripts/python.exe -m pytest server-side/tests/test_stage5_backend.py -v`

---

## 🔄 Журнал статуса и прогресса (Status Log)

| Дата | Автор / Агент | Статус | Заметки и проверка wire-up |
|---|---|---|---|
| 2027-01-01 | AI Agent | 🏗️ In Progress | Старт проектирования схемы PostgreSQL 16 (`JSONB`, `TIMESTAMP WITH TIME ZONE`), миграции Alembic и неймспейсов Redis 7 |
| 2027-01-01 | AI Agent | ✅ Completed | Проверена компиляция DDL PostgreSQL (`alembic upgrade head --sql`), подключение `RuntimeContainer` к `lifespan` FastAPI и тесты `pytest server-side/tests/test_stage5_backend.py` (`16/16 PASSED`) |

---

## ✅ Критерии Приёмки (Acceptance Criteria / DoD)

- [x] Все ORM-модели SQLAlchemy 2.0 зарегистрированы в `app/db/base.py`, файлы **≤ 400 строк**.
- [x] Настроены `alembic.ini`, `alembic/env.py` и начальная миграция `0001_initial_authoritative_schema.py` (`upgrade()` / `downgrade()`, `CHECK`-ограничения валют `>= 0`, `GIN`-индекс `JSONB`).
- [x] Адаптер Redis изолирует пространства ключей `idem:*`, `pvp:battle:*` (TTL 900с), `pvp:bucket:*` и 4 `Sorted Sets` `lb:*`.
- [x] Репозиторий и Redis подключены к реальному жизненному циклу FastAPI (`lifespan`) и вызываются всеми роутерами `/api/v1/*`.
