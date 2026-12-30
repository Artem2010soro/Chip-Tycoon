# Epic 0: Каркас проекта, дизайн-система и базовые контракты API

> **Фаза:** Фаза 0 | **Приоритет:** P0 | **Статус:** ✅ Completed (`v0.1.0-dev.1`)

Связанный раздел ROADMAP: [Фаза 0 в docs/ROADMAP.md](../../ROADMAP.md#фаза-0-epic-0-каркас-проекта-дизайн-система-и-базовые-контракты-api)

---

## 🎯 Цель Эпика

Развернуть рабочее портретное окружение Godot 4.8 (`1080×2400`) и модульный скелет FastAPI в Docker Compose, внедрить неоновую инженерную тему `HighTechTheme`, форматтер единиц `NumberFormatter`, двухрежимный шлюз `BackendGateway` с идемпотентностью по `request_id` и трёхзонную оболочку навигации `AppShell` на 6 вкладок.

---

## 📋 Список Задач (User Stories)

| Код | Название задачи | Целевые модули | Статус | Файл задачи |
|---|---|---|---|---|
| **US-001** | Портретная конфигурация Godot 4.8, дизайн-система и `NumberFormatter` | `client/project.godot`, `client/src/theme/` | ✅ Completed | [us-001-theme-and-formatter.md](us-001-theme-and-formatter.md) |
| **US-002** | Оболочка `AppShell`: `TopHud`, 6 вкладок `BottomNavBar` и `ModalLayer` | `client/src/ui/shell/`, `ui/components/`, `ui/screens/` | ✅ Completed | [us-002-app-shell-navigation.md](us-002-app-shell-navigation.md) |
| **US-003** | Autoload-сервисы и двухрежимный шлюз `BackendGateway` | `client/src/autoload/`, `client/src/network/` | ✅ Completed | [us-003-dual-mode-gateway.md](us-003-dual-mode-gateway.md) |
| **US-004** | Серверный каркас FastAPI, Pydantic `common.py` и Docker Compose | `server-side/` | ✅ Completed | [us-004-fastapi-docker-skeleton.md](us-004-fastapi-docker-skeleton.md) |

---

## 🔍 Аудит кода (2026-12-30)

| Компонент | Факт проверки (Runtime Wire-Up) |
|---|---|
| Тема и шрифты | `HighTechTheme.tres` подключён в `project.godot`; `FontRegistry.apply_to_project_theme()` вызывается в `BackendGateway._ready()` |
| Форматтер единиц | `NumberFormatter` используется вживую в `TopHud`, `ModalLayer`, `ScreenScaffold` + проверен 8 эталонами в `stage0_smoke_test.gd` |
| Навигация `AppShell` | `app_shell.tscn` — `main_scene`; все 6 экранов инстанцируются и переключаются без перезагрузки, `TopHud` открывает `ModalLayer` |
| `BackendGateway` | `GameState.bootstrap()` и ежесекундный `claim_idle_income()` идут через `LocalMockGateway` с дедупликацией `request_id` и записью `user://local_mock_state_v1.json` |
| FastAPI + Docker | `app/main.py` подключает `GZipMiddleware`, `/health` и `/api/v1/ping` с конвертом `ApiResponse[HealthStatus]` и `server_utc` |
| Размер файлов | Все файлы `≤ 213` строк (при лимите `≤ 400` строк); 0 ошибок и 0 предупреждений в Godot 4.8 |

---

## ✅ Критерии Готовности Эпика (Definition of Done)

- [x] Все задачи `US-001` – `US-004` закрыты с подтверждённым runtime wire-up.
- [x] Smoke-сцена `stage0_smoke_test.tscn` выдаёт `STAGE0_SMOKE_TEST_PASSED`.
- [x] Выпущен предрелизный срез `v0.1.0-dev.1` в ветку `dev`.
