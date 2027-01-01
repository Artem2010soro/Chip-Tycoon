# US-502: Ядро безопасности, JWT-авторизация, идемпотентность `request_id` и Rate Limiting

> **Эпик:** [Epic 5](epic-5-authoritative-backend.md) | **Модули:** `server-side/app/core/`, `server-side/app/api/v1/endpoints/auth.py` | **Статус:** ✅ Completed

---

## 👤 Пользовательская История (User Story)

- **Как** Мобильный игрок в условиях нестабильной сотовой сети,
- **Я хочу** безопасно входить по гостевому токену устройства с возможностью привязки Google Play Games / Apple Game Center (JWT), а при повторной отправке запроса после обрыва связи не терять валюту дважды,
- **Чтобы** мой аккаунт был защищён от дюпов, спама скриптами и потери прогресса.

---

## 📋 ТЗ для AI-агента (Task Spec)

- **Целевые модули:** `server-side/app/core/`, `server-side/app/schemas/profile.py`, `server-side/app/api/v1/endpoints/auth.py`
- **Файлы для создания / изменения (`≤ 400` строк каждый):**
  - `server-side/app/core/security.py` [NEW] — выпуск и проверка подписанных JWT (`HS256`), извлечение реального IP за доверенными прокси (`X-Forwarded-For` / `X-Real-IP`), FastAPI dependency `get_current_player_id`.
  - `server-side/app/core/idempotency.py` [MODIFY] — сервис дедупликации мутирующих запросов по `idem:{player_id}:{request_id}` (TTL 24ч) в Redis.
  - `server-side/app/core/rate_limit.py` [NEW] — скользящее окно Rate Limiting для чувствительных операций (PvP матчмейкинг/взломы, создание кланов, авторизация).
  - `server-side/app/api/v1/endpoints/auth.py` [MODIFY] — боевые эндпоинты `/api/v1/auth/guest` и `/api/v1/auth/bind-platform` (привязка Google Play Games / Apple Game Center).
- **Команды проверки:**
  - `server-side/.venv/Scripts/python.exe -m pytest server-side/tests/test_stage5_backend.py -v`

---

## 🔄 Журнал статуса и прогресса (Status Log)

| Дата | Автор / Агент | Статус | Заметки и проверка wire-up |
|---|---|---|---|
| 2027-01-01 | AI Agent | 🏗️ In Progress | Старт реализации JWT-авторизации, привязки Google/Apple, Redis-идемпотентности `request_id` и Rate Limiter |
| 2027-01-01 | AI Agent | ✅ Completed | Подтверждено тестами `test_jwt_guest_auth_platform_bind_and_tamper_rejection`, `test_gzip_bootstrap_and_request_id_idempotency_deduplication`, `test_rate_limiter_protects_clan_creation_endpoint` и живым E2E `stage5_smoke_test.tscn` |

---

## ✅ Критерии Приёмки (Acceptance Criteria / DoD)

- [x] Реализованы `/api/v1/auth/guest` и `/api/v1/auth/bind-platform` с подписанными JWT-токенами (`Authorization: Bearer`).
- [x] Повторный мутирующий запрос с тем же `request_id` возвращает сохранённый ответ из `idem:{player_id}:{request_id}` без повторного списания валют.
- [x] Все изменения балансов выполняются атомарно под блокировкой игрока/клана (`SELECT ... FOR UPDATE` / row-lock) с проверкой `balance >= 0`.
- [x] Rate Limiter защищает PvP и клановые эндпоинты с учётом `real_ip`, возвращая `HTTP_429` (`retryable: true`) в стандартном конверте `ApiResponse`.
