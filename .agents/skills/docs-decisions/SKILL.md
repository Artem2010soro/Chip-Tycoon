---
name: docs-decisions
description: >-
  Record game design decisions, mathematical formulas, architecture updates, and
  client-server API contract changes in GDD/ in the same change as code. Use
  when changing game mechanics, updating API schemas, making architectural
  decisions, or completing development stages.
---

# Документирование архитектурных и геймдизайн-решений

В проекте **Chip Tycoon Simulator** вся проектная документация сосредоточена в папке `GDD/`. Не создавай второй параллельный каталог `docs/` в корне репозитория, если пользователь явно не попросил об этом.

## Куда вносить изменения
Обновляй профильный документ **в том же изменении**, что и код:
1. `GDD/Chip Tycoon Simulator.md` — правила геймплея, формулы бонусов соседства, тепловыделения/троттлинга, боттлнеков CPU→GPU/TPU, рыночного устаревания (24ч), баланса PvP, кланов и экономики.
2. `GDD/technical GDD.md` — серверная архитектура модульного монолита, правила античита, структура таблиц PostgreSQL (JSONB), ключей Redis (`Sorted Sets`, `battle_id`, `idem:*`) и сетевой протокол.
3. `GDD/development_plan.md` — дизайн-система (`UiPalette`, навигация), структура модулей `client/` и `server-side/`, статус и состав этапов разработки.

## Синхронизация контракта Клиент ↔ Сервер (Dual-Mode Gateway)
При любом изменении формата запросов, ответов или игровых моделей обязательно синхронизируй **три точки**:
1. Pydantic-схемы FastAPI в `server-side/app/schemas/*.py` (автодокументация OpenAPI `/docs`).
2. Клиентский контракт и DTO в `client/src/network/api_interface.gd` и `client/src/network/dto/`.
3. Оффлайн-реализацию `client/src/network/local_mock_gateway.gd` (она обязана возвращать точно такую же JSON-структуру, как и реальный сервер FastAPI).
