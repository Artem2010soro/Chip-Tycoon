# Epic 5: Авторитарный сервер (server-side) и сетевая синхронизация

> **Фаза:** Фаза 5 | **Приоритет:** P1 | **Статус:** ✅ Completed

Связанный раздел ROADMAP: [Фаза 5 в docs/ROADMAP.md](../../ROADMAP.md#фаза-5-epic-5-авторитарный-сервер-server-side-и-сетевая-синхронизация)

## 🎯 Цель Эпика
Реализовать полный авторитарный бэкенд в `server-side/` (PostgreSQL 16 + SQLAlchemy 2.0 + Alembic + Redis 7) со всеми 8 сервисами из `GDD/technical GDD.md`, защитой балансов `SELECT ... FOR UPDATE`, дедупликацией `request_id` и переключить клиент с `LocalMockGateway` на `HttpApiGateway` без потери офлайн-отзывчивости Конструктора чипов.

## 📋 Карточки задач Эпика
- ✅ **[US-501: Схема PostgreSQL 16 (`JSONB`), миграции Alembic и адаптеры Redis 7](us-501-postgres-alembic-and-redis.md)**
- ✅ **[US-502: Ядро безопасности, JWT-авторизация, идемпотентность `request_id` и Rate Limiting](us-502-auth-jwt-idempotency-and-ratelimit.md)**
- ✅ **[US-503: Реализация всех 8 авторитарных сервисов из `technical GDD.md`](us-503-eight-authoritative-services.md)**
- ✅ **[US-504: Интеграция боевого `HttpApiGateway` на клиенте с ретраями и индикацией сети](us-504-client-http-api-gateway.md)**
