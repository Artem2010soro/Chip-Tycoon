---
name: docs-decisions
description: >-
  Record game design decisions in GDD/, engineering architecture/ADRs/UI specs
  and User Story statuses in docs/, and synchronize BackendGateway <-> FastAPI
  contracts in the same change as code. Use when changing game mechanics,
  updating API schemas, making architectural decisions, or completing tasks.
---

# Документирование геймдизайн- и инженерных решений

В проекте **Chip Tycoon Simulator** документация разделена на два чётких контура, которые обновляются **в том же изменении**, что и код:

## 1. Геймдизайн и серверная спецификация (`GDD/`)
* `GDD/Chip Tycoon Simulator.md` — правила геймплея, формулы бонусов соседства, тепловыделения/троттлинга, боттлнеков `CPU → GPU/TPU`, кривой Рынка (24ч), баланса PvP, кланов и экономики.
* `GDD/technical GDD.md` — спецификация 8 серверных модулей, античита, таблиц PostgreSQL (`JSONB`) и ключей Redis.

## 2. Живая инженерная документация, ADR и задачи (`docs/`)
* `docs/CONTEXT.md` и `docs/STACK.md` — актуальный срез состояния проекта (`wired` vs `planned`) и утверждённый стек.
* `docs/adr/000X-*.md` + `docs/adr/README.md` — запись новых ключевых архитектурных решений (ADR) с отклонёнными альтернативами.
* `docs/ui/*.md` — геометрия экранов и компонентов в логической сетке `1080×2400` и токены `UiPalette`.
* `docs/ROADMAP.md` и `docs/stories/` — чекбоксы прогресса и карточки User Stories (`Status Log` + строгий **Runtime Wire-Up Gate** перед `✅ Completed`).

## 3. Тройная синхронизация контракта Клиент ↔ Сервер (Dual-Mode Gateway)
При любом изменении формата запросов, ответов или DTO обязательно синхронизируй:
1. Pydantic-схемы FastAPI в `server-side/app/schemas/*.py` (автодокументация `/docs`).
2. Клиентский контракт и конверт в `client/src/network/api_interface.gd` и `client/src/network/dto/`.
3. Оффлайн-реализацию `client/src/network/local_mock_gateway.gd` (обязана возвращать идентичную JSON-структуру).
