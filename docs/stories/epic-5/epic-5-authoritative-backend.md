# Epic 5: Авторитарный сервер (server-side) и сетевая синхронизация

> **Фаза:** Фаза 5 | **Приоритет:** P1 | **Статус:** 📝 Planned

Связанный раздел ROADMAP: [Фаза 5 в docs/ROADMAP.md](../../ROADMAP.md#фаза-5-epic-5-авторитарный-сервер-server-side-и-сетевая-синхронизация)

## 🎯 Цель Эпика
Реализовать полный авторитарный бэкенд в `server-side/` (PostgreSQL 16 + SQLAlchemy 2.0 + Alembic + Redis 7) со всеми 8 сервисами из `GDD/technical GDD.md`, защитой балансов `SELECT ... FOR UPDATE`, дедупликацией `request_id` и переключить клиент с `LocalMockGateway` на `HttpApiGateway` без потери офлайн-отзывчивости Конструктора чипов.

## 📋 План задач (создаются по `TEMPLATE.md` при старте эпика)
- **US-501:** Схема PostgreSQL (`JSONB` чертежи чипов), миграции Alembic и адаптеры Redis.
- **US-502:** Гостевая/платформенная JWT-авторизация, middleware идемпотентности `request_id`, Rate Limiting и транзакции `FOR UPDATE`.
- **US-503:** Все 8 бизнес-сервисов (`Chip Validator`, `Lab`, `Lazy Idle Economy`, `PvP battle_id TTL 15m`, `Clan & Weekly War Worker`, `Leaderboards ZSET`, `Monetization S2S`).
- **US-504:** Интеграция `HttpApiGateway` на клиенте с авто-повтором запросов и индикацией сети.
