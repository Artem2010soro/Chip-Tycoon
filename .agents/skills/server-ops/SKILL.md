---
name: server-ops
description: >-
  Inspect and troubleshoot the Chip Tycoon Simulator backend stack (Docker
  Compose, FastAPI/Uvicorn, PostgreSQL 16, Redis 7, Nginx reverse proxy). Use
  when debugging container health, 502/timeout errors, PostgreSQL locks or
  connections, Redis TTL keys, or VPS deployment status.
---

# Эксплуатация и диагностика сервера (Docker Compose: FastAPI + PostgreSQL + Redis)

Инфраструктура игры развертывается как модульный монолит в Docker (`server-side/docker-compose.yml`: сервисы `api`, `postgres`, `redis`, а на продакшен-VPS — внешний `nginx`/TLS).

## 1. Правила безопасности при диагностике
* **Read-only по умолчанию:** Начинай любую диагностику только с чтения статусов, логов и метрик. Перезапуск контейнеров, `FLUSHDB` в Redis или DDL-правки на живой базе выполняй только после явного подтверждения пользователя.
* **Гигиена секретов:** Никогда не проси пользователя вставлять пароли БД, приватные SSH-ключи или `JWT_SECRET` в чат и никогда не выводи содержимое `.env` в нецензурированном виде. Скрипты и контейнеры читают `DATABASE_URL` и `REDIS_URL` напрямую из окружения.

## 2. Порядок диагностики
1. **Контейнеры и Healthcheck:**
   * Проверь состояние `docker compose ps` и логи `docker compose logs --tail=100 api postgres redis` в `server-side/`.
   * Пропингуй `/health` и `/api/v1/ping` — убедись, что ответ возвращается в конверте `ApiResponse` (`ok: true`) и поле `server_utc` совпадает с актуальным мировым временем UTC (рассинхрон часов ломает таймеры Лаборатории и AFK-доход!).
2. **PostgreSQL (`chip_tycoon_postgres`):**
   * Проверяй активные подключения и блокировки строк (`pg_stat_activity`, `pg_locks`), особенно ожидания на `SELECT ... FOR UPDATE` при транзакциях валют или кланов.
   * Диагностические SQL-запросы выполняй строго в режиме чтения (`SELECT` / `EXPLAIN`).
3. **Redis (`chip_tycoon_redis`):**
   * Проверяй потребление памяти (`INFO memory`) и наличие `TTL` у ключей идемпотентности (`idem:*`) и активных PvP-боев (`pvp:battle:*`), чтобы кэш не утекал бесконечно.
   * Для проверки рейтингов используй `ZCARD` / `ZREVRANGE ... WITHSCORES` на ключах `lb:*` (никогда не вызывай `KEYS *` на продакшене — используй `SCAN`).
4. **Nginx / Reverse Proxy (на VPS):**
   * Проверяй проброс заголовков `X-Forwarded-For`, `X-Real-IP` и `X-Request-ID`, а также таймауты апстрима Uvicorn при нестабильных мобильных соединениях.
