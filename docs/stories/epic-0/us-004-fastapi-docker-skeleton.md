# US-004: Серверный каркас FastAPI, Pydantic common.py и Docker Compose

> **Эпик:** [Epic 0](epic-0-foundation-shell-api.md) | **Модули:** `server-side/` | **Статус:** ✅ Completed

---

## 👤 Пользовательская История

- **Как** Разработчик бэкенда,
- **Я хочу** иметь контейнеризированный скелет FastAPI с PostgreSQL 16, Redis 7, Gzip-сжатием и базовыми Pydantic-схемами `ApiResponse` / `BaseActionRequest`,
- **Чтобы** с первого дня фиксировать единый JSON-контракт с клиентом Godot.

---

## 📋 Реализованные файлы (`≤ 400` строк)

- `server-side/pyproject.toml`, `Dockerfile`, `docker-compose.yml` (`api`, `postgres:16-alpine`, `redis:7-alpine`), `.env.example`
- `server-side/app/core/config.py`, `time_utils.py` (`utc_now_ts()`), `idempotency.py` (`idem:{player_id}:{request_id}`)
- `server-side/app/schemas/common.py` (93 строки: `BaseActionRequest`, `ApiErrorDetail`, `CurrencyBalances`, `CurrencyDelta`, `ApiResponse[T]`, `HealthStatus`)
- `server-side/app/main.py` (`GZipMiddleware`, `/health`, обработчик `HTTPException` в конверте `ApiResponse`) и `app/api/v1/endpoints/system.py` (`/api/v1/ping`)

---

## 🔄 Журнал статуса (Status Log)

| Дата | Агент | Статус | Заметки и проверка wire-up |
|---|---|---|---|
| 2026-12-30 | AI Agent | ✅ Completed | Контракт `ApiResponse` синхронизирован 1-в-1 с клиентским `ApiEnvelope`; роутер `/api/v1/ping` подключён в `app/main.py` |

## ✅ Критерии Приёмки (DoD)

- [x] `GZipMiddleware` и маршруты `/health`, `/api/v1/ping` подключены в `create_app()`.
- [x] Схемы `common.py` используют `extra="forbid"` на входных запросах и возвращают `server_utc`.
