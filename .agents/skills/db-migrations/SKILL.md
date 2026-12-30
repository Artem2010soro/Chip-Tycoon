---
name: db-migrations
description: >-
  Manage PostgreSQL schema changes, SQLAlchemy 2.0 async models, Alembic
  migrations, JSONB chip blueprints, and Redis key conventions in server-side/.
  Use when adding or modifying database tables, generating or running Alembic
  migrations, fixing UndefinedColumnError, or designing row-locked transactions.
---

# Миграции БД и схема данных (SQLAlchemy 2.0 + Alembic + PostgreSQL + Redis)

Серверная часть игры (`server-side/`) использует **PostgreSQL 16 (`asyncpg` + SQLAlchemy 2.0)** для постоянного хранения и **Redis 7** для кэша, сессий и лидербордов.

## 1. Жизненный цикл миграций SQLAlchemy + Alembic
Новые файлы моделей в `server-side/app/db/models/` **не попадают** в автогенерацию Alembic сами по себе, пока они не импортированы в общий реестр `Base.metadata`.

При любом изменении схемы БД:
1. Создай или обнови SQLAlchemy 2.0 модель (`Mapped[...]`, `mapped_column(...)`) в `server-side/app/db/models/`.
2. **Обязательно импортируй модель в `server-side/app/db/base.py`** (который подключен в `alembic/env.py` к `target_metadata`). Без этого `alembic revision --autogenerate` создаст пустую миграцию!
3. Сгенерируй миграцию из каталога `server-side/`:
   * `alembic revision --autogenerate -m "<краткое_описание>"`
4. Проверь сгенерированный файл `upgrade()` и `downgrade()` глазами: автогенерация не всегда видит переименования колонок, `CHECK`-ограничения и функциональные `GIN`-индексы для `JSONB`.
5. Примени миграцию до запуска кода, читающего новые колонки (`alembic upgrade head`), чтобы исключить `UndefinedColumnError` в рантайме.

## 2. Правила PostgreSQL DDL и транзакций для игры
* **Античит и защита балансов от дюпа:** Все операции списания/начисления валют (`money`, `crystals`, `tech_points`) и изменения состава/долей клана проектируй под атомарные транзакции с блокировкой строки профиля или клана (`SELECT ... FOR UPDATE`).
* **Хранение чертежей чипов (`JSONB`):** Полную сетку модулей храни в `JSONB` с валидацией версии схемы чертежа (`schema_version`), а ключевые агрегаты для выборок и лидербордов (`chip_type`, `effective_power`, `wattage`, `tdp_throttle_pct`, `signature_hash`) выноси в отдельные типизированные индексируемые колонки.
* **Безопасный DDL без простоя:**
  * Добавление колонки в живую таблицу — `NULL` или с быстрым серверным `DEFAULT` (PostgreSQL 11+ применяет константный `DEFAULT` метаданными без перезаписи таблицы).
  * Тяжелые индексы на больших таблицах транзакций/логов создавай с `postgresql_concurrently=True` внутри `op.get_context().autocommit_block()`.
* **Временные метки:** Все колонки времени (`start_time`, `end_time`, `last_claim_time`, `created_at`) храни строго как `TIMESTAMP WITH TIME ZONE` (`DateTime(timezone=True)`) в **UTC**.

## 3. Конвенции ключей Redis
Не смешивай пространства ключей в Redis; всегда задавай явный `TTL` временным ключам:
* `idem:{player_id}:{request_id}` — кэш идемпотентных ответов API (TTL 24 ч).
* `pvp:battle:{battle_id}` — активная сессия взлома ЦОД (TTL 15 минут согласно `technical GDD.md`).
* `pvp:bucket:{rating_tier}` — корзины подбора целей PvP.
* `lb:best_chip`, `lb:dc_power`, `lb:hack_rating`, `lb:clan_power` — 4 глобальных рейтинга на базе Redis `Sorted Sets` (`ZADD` / `ZREVRANK` / `ZREVRANGE`).
