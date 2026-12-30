# Contributing to Chip Tycoon Simulator

Руководство разработчика и AI-агента по внесению изменений в монорепозиторий **Chip Tycoon Simulator (Silicon & Server Tycoon)**.

Проект строится вокруг трёх инженерных целей: **отзывчивый мобильный UI 60 FPS (30 FPS в эко-режиме)**, **единый контракт Dual-Mode Gateway (`LocalMockGateway` ↔ `HttpApiGateway`)** и **нулевое доверие сервера к клиентским расчётам (Authoritative Lazy Economy & Chip Validator)**.

---

## 🎯 Зафиксированный стек (Stack Lock)

Менять базовые технологии без явного утверждения и записи нового ADR запрещено (см. [docs/STACK.md](docs/STACK.md)):
* **Клиент:** Godot `4.8` (`GDScript 2.0`, рендерер `Forward Mobile`, `1080×2400` Portrait)
* **Сервер:** Python `3.12+`, FastAPI `>= 0.115`, Pydantic `v2.8+`, Uvicorn
* **Хранилища:** PostgreSQL `16` (`SQLAlchemy 2.0` + `asyncpg` + `Alembic`, чертежи чипов в `JSONB`), Redis `7` (`Sorted Sets` рейтингов, идемпотентность `idem:*`, сессии боя `pvp:battle:*`)
* **Протокол:** HTTPS REST/JSON + `GZipMiddleware` (`>= 512` байт), идемпотентность по `request_id` (UUID v4), расчёт таймеров и AFK строго по `server_utc`

---

## 🚀 Рабочий цикл разработки

```powershell
# 1. Проверка клиента (headless import + smoke-тесты)
godot --headless --path client --import
godot --headless --path client res://src/tests/stage0_smoke_test.tscn

# 2. Запуск серверного окружения
cd server-side
docker compose up --build -d

# 3. Запуск серверных тестов (по мере наполнения server-side/tests/)
pytest
```

---

## 📜 Нерушимые правила разработки

1. **Жёсткий лимит размера файлов (`.gd ≤ 400 строк`, `.py ≤ 400 строк`)**:
   * Ни один скрипт GDScript или модуль Python не должен превышать **400 строк** (включая комментарии и встроенные тесты).
   * При приближении к порогу файл немедленно декомпозируется на подкомпоненты (`client/src/ui/components/`, `domain/calculators/`, `app/services/`). Никаких безымянных свалок `utils.gd` или `helpers.py`.

2. **Runtime Wire-Up Gate (Запрет ложного закрытия задач)**:
   * User Story (`docs/stories/`), Эпик или чекбокс в [docs/ROADMAP.md](docs/ROADMAP.md) **запрещено** переводить в `✅ Completed`, если создан только класс/файл/схема/тест «в вакууме» или кнопка-заглушка без реального действия.
   * Задача закрывается только тогда, когда код **вызывается из реального runtime-пути** (UI → `BackendGateway` → обновление `GameState` / ответ FastAPI) и даёт **наблюдаемый эффект**.

3. **Архитектурная граница UI ↔ Gateway**:
   * Скрипты в `client/src/ui/` **никогда** не изменяют балансы денег, кристаллов, таймеры или стойки в `GameState` напрямую. Любая мутация проходит через метод `BackendGateway` с `request_id` и реактивным сигналом `EventBus`.

4. **Дисциплина Mobile Hot-Path и Lazy Server**:
   * На клиенте: не вызывать `queue_redraw()` каждый кадр на статичных `Control`-узлах, не аллоцировать `StyleBoxFlat` / `FontFile` внутри `_process()` / `_draw()`, останавливать фоновые анимации скрытых вкладок `AppShell`.
   * На сервере: никаких фоновых ежесекундных тиков по всем игрокам в БД — пассивный доход вычисляется лениво по формуле `(server_utc - last_claim_utc) * net_rate` в момент обращения или синхронизации.

5. **Покрытие тестами ($\ge 80\%$ для математики и сервисов)**:
   * Чистые калькуляторы (`ChipCalculator`, `ThermalSolver`, `DatacenterCalculator`, `MarketCurve`) и серверные сервисы (`chip_validator.py`, экономика, бой PvP) обязаны покрываться unit- и parity-тестами (идентичность расчёта GDScript ↔ Python).

---

## 🗂️ Зоны ответственности модулей

| Каталог | Ответственность |
|---|---|
| `GDD/` | Канонический геймдизайн, формулы баланса, серверная спецификация и референсы UI. |
| `docs/` | Живой инженерный контекст, `ROADMAP.md`, `STACK.md`, `CODE_STYLE.md`, `adr/`, `ui/`, `stories/`. |
| `client/src/autoload/` | Глобальные синглтоны: `EventBus`, `TimeService`, `AudioHaptics`, `BackendGateway`, `GameState`. |
| `client/src/theme/` | `UiPalette`, `HighTechTheme.tres`, `ThemeApplier`, `FontRegistry`, `NumberFormatter`. |
| `client/src/domain/` | Чистые модели данных и математические калькуляторы без зависимости от `Control`-нод. |
| `client/src/network/` | `ApiEnvelope` (`request_id`), `ApiInterface`, `LocalMockGateway`, `HttpApiGateway`. |
| `client/src/ui/` | `shell/` (`AppShell`), `components/`, `screens/` (6 вкладок), `modals/`. |
| `server-side/app/schemas/` | Pydantic v2 DTO — единый JSON-контракт с клиентом (`extra="forbid"` на запросах). |
| `server-side/app/api/v1/` | REST-роутеры FastAPI по 8 сервисам из `technical GDD.md`. |
| `server-side/app/services/` | Авторитарная бизнес-логика (`chip_validator`, экономика ЦОД, Лаба, PvP, Кланы). |
| `server-side/app/db/` | Модели SQLAlchemy 2.0 (`JSONB`, `SELECT ... FOR UPDATE`), миграции Alembic, адаптеры Redis. |

---

## 📝 Чеклист автодокументации перед сдачей изменений

Каждое изменение кода обязано в том же коммите/изменении:
1. Обновить **[CHANGELOG.md](CHANGELOG.md)** в секции `## [Unreleased]` (или вырезать версию по SemVer 2.0.0 синхронно в 3 манифестах).
2. Обновить статус и `Status Log` активной User Story в `docs/stories/epic-X/us-X0Y-*.md`, файл Эпика и чекбоксы [docs/ROADMAP.md](docs/ROADMAP.md).
3. При изменении API, формул или архитектуры — синхронизировать `GDD/`, `docs/CONTEXT.md`, `docs/ui/` или добавить запись в `docs/adr/`.
4. Пройти smoke-тест Godot (0 ошибок и 0 предупреждений) и проверки Python/FastAPI.
