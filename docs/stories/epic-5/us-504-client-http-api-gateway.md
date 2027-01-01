# US-504: Интеграция боевого `HttpApiGateway` на клиенте с ретраями и индикацией сети

> **Эпик:** [Epic 5](epic-5-authoritative-backend.md) | **Модули:** `client/src/network/`, `client/src/autoload/`, `client/src/ui/` | **Статус:** ✅ Completed

---

## 👤 Пользовательская История (User Story)

- **Как** Игрок на смартфоне,
- **Я хочу**, чтобы клиент синхронизировался с авторитарным сервером по HTTPS/HTTP REST + Gzip с автоматическим повтором запросов (сохраняя `request_id`), показывал статус сети и позволял проектировать чипы на сетке Конструктора 100% оффлайн без сетевых задержек,
- **Чтобы** игра оставалась мгновенно отзывчивой (`60 FPS`) даже при нестабильном мобильном интернете.

---

## 📋 ТЗ для AI-агента (Task Spec)

- **Целевые модули:** `client/src/network/`, `client/src/autoload/`, `client/src/ui/shell/`, `client/src/ui/modals/`
- **Файлы для создания / изменения (`≤ 400` строк каждый):**
  - `client/src/network/http_json_client.gd` [NEW] — низкоуровневый HTTP/1.1 + Gzip транспорт на `HTTPClient` с декомпрессией Gzip, таймаутами и экспоненциальными ретраями с сохранением `X-Request-ID` / `request_id`.
  - `client/src/network/http_api_gateway.gd` [MODIFY] — полная боевая реализация всех методов `ApiInterface` поверх `HttpJsonClient` (автоматический гостевой вход `/auth/guest`, хранение `access_token` и `device_fingerprint` в `user://`, восстановление `battle_id`).
  - `client/src/autoload/backend_gateway.gd` + `client/src/autoload/event_bus.gd` + `client/src/autoload/game_state.gd` [MODIFY] — переключение режимов `LOCAL_MOCK ↔ HTTP_FASTAPI`, фоновый неблокирующий `Thread`-синк пассивного дохода в онлайн-режиме и сигнал `network_status_changed`.
  - `client/src/ui/shell/top_hud.gd` + `client/src/ui/modals/settings_modal.gd` [MODIFY] — компактный индикатор статуса сети (`ONLINE / RETRY / MOCK`) и переключение облачного сервера / привязки аккаунта в Настройках.
  - `client/src/tests/stage5_smoke_test.gd` + `stage5_smoke_test.tscn` [NEW] — живой end-to-end smoke-тест Godot 4.8 (`HttpApiGateway` ↔ реальный процесс FastAPI/Uvicorn: JWT auth, Gzip, идемпотентный ретрай `request_id`, выпуск чипа, Лаба, ЦОД, PvP `battle_id`, Кланы, Лидерборды).
- **Команды проверки:**
  - Headless E2E: запуск `uvicorn` + `Godot_v4.8-stable_win64.exe --headless --path client res://src/tests/stage5_smoke_test.tscn`

---

## 🔄 Журнал статуса и прогресса (Status Log)

| Дата | Автор / Агент | Статус | Заметки и проверка wire-up |
|---|---|---|---|
| 2027-01-01 | AI Agent | 🏗️ In Progress | Старт реализации `HttpJsonClient`, `HttpApiGateway`, индикатора статуса сети в `TopHud`/`SettingsModal` и E2E smoke-теста |
| 2027-01-01 | AI Agent | ✅ Completed | Пройден живой E2E тест `stage5_smoke_test.tscn` (`Godot 4.8 --headless` ↔ `uvicorn app.main:app`: Gzip, JWT, `0` запросов при редактировании сетки чипа, авто-ретрай при потере пакета с тем же `request_id`, восстановление PvP `battle_id`, `ExitCode=0`, `0` ошибок/предупреждений) + подключен в `.github/workflows/build-release.yml` |

---

## ✅ Критерии Приёмки (Acceptance Criteria / DoD)

- [x] `HttpApiGateway` реализует все 23 метода `ApiInterface` с `Accept-Encoding: gzip`, JWT `Authorization: Bearer` и авто-ретраями без смены `request_id`.
- [x] Конструктор чипов (`ChipDesignerScreen` / `ChipGridCanvas`) работает на локальной песочнице с `0` сетевых запросов до нажатия «Выпустить на Рынок» / «Собрать для ЦОД».
- [x] В `TopHud` и `SettingsModal` отображается актуальный сетевой режим/статус (`MOCK` / `ONLINE` / `RETRY` / `OFFLINE`), поддерживается переключение режима шлюза.
- [x] Живой E2E `stage5_smoke_test.tscn` проходит против запущенного FastAPI сервера с `ExitCode=0`, `0` ошибок и `0` предупреждений Godot, и подключен в `.github/workflows/build-release.yml`.
