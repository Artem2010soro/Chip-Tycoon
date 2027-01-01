# AGENTS.md — Chip Tycoon Simulator

Обязательный операционный бриф для AI-агентов. Полный контекст проекта: **[docs/CONTEXT.md](docs/CONTEXT.md)**.

## Что мы делаем (одной фразой)

Разрабатываем **Chip Tycoon Simulator (Silicon & Server Tycoon)** — мобильный 2D хай-тек симулятор проектирования чипов (`CPU / GPU / TPU`) и управления дата-центром на **Godot 4.8 (GDScript)** с авторитарным сервером на **Python 3.12 + FastAPI + PostgreSQL 16 + Redis 7**, где UI строится по стратегии **UI-First + Dual-Mode Gateway**, а экономика и валидация чипов защищены от читов нулевым доверием к клиенту.

## Текущая фаза и версия

* **Версия:** `0.1.0` (ветка `dev`, репо: https://github.com/Artem2010soro/Chip-Tycoon.git).
* **Прогресс эпиков:** **Epic 0 ✅ Completed · Epic 1 ✅ Completed · Epic 2 ✅ Completed · Epic 3 ✅ Completed · Epic 4 ✅ Completed · Epic 5 ✅ Completed · Epic 6 ✅ Completed** (аудит 2027-01-01, все 6 этапов `development_plan.md` завершены и покрыты тестами).
* Не закрывать User Stories по факту создания файла без **runtime wire-up**. Стек не менять без явного запроса.

## Стек (Lock)

* **Клиент:** Godot **4.8** (`GDScript 2.0`, `Forward Mobile`, портрет `1080×2400`, Safe Area, процедурный векторный UI `_draw()` + `StyleBoxFlat`).
* **Сервер:** Python **3.12+** · FastAPI **0.115+** · Pydantic **v2.8+** · SQLAlchemy **2.0 (`asyncpg`)** · Alembic **1.13+** · PostgreSQL **16** (`JSONB`) · Redis **7** (`Sorted Sets`, TTL-сессии) · Docker Compose.

Детали и отклонённые альтернативы: [docs/STACK.md](docs/STACK.md).

## Нерушимые правила (14 инвариантов)

1. **UI-First + Dual-Mode Gateway:** Клиентский UI (`client/src/ui/`) **никогда** не мутирует балансы, таймеры и состояние в `GameState` напрямую — все операции идут через `BackendGateway` (`LocalMockGateway` → `HttpApiGateway`) с идентичным JSON-конвертом (`ApiEnvelope` ↔ `app/schemas/common.py`).
2. **Жёсткий лимит размера файлов (`≤ 400 строк`):** Каждый `.gd` и `.py` файл обязан быть **не длиннее 400 строк** (см. [docs/CODE_STYLE.md](docs/CODE_STYLE.md)). При риске превышения — немедленная декомпозиция на компоненты/модули до наращивания логики.
3. **Запрет закрывать задачи «по наличию файла» (Runtime Wire-Up Gate):**
   * Нельзя ставить `✅ Completed` в `docs/stories/`, эпиках и [docs/ROADMAP.md](docs/ROADMAP.md), если написан только класс, схема, таблица, unit-тест без вызовов из геймплея или UI-заглушка без реального эффекта.
   * Закрывать можно только после проверки реального пути вызова (UI ↔ `BackendGateway` ↔ `GameState` / FastAPI роутер) и записи способа проверки в `Status Log` стори (`.agents/rules/story-completion.md`).
4. **Нулевое доверие к клиенту (Anti-Cheat):** Сервер никогда не принимает от клиента готовые цифры мощности чипа, TDP, дохода или времени — только структуру сетки чипа и ID действий (`Chip Validator` пересчитывает всё на сервере строго по `server_utc`).
5. **Идемпотентность и атомарность:** Все мутирующие запросы несут `request_id` (UUID v4), а изменения балансов и долей клана в БД выполняются в транзакции с `SELECT ... FOR UPDATE` и защитой от банкротства (баланс `≥ 0`).
6. **Бюджет Mobile FPS и Lazy Server:** На клиенте `60 FPS` (`30 FPS` в Battery Saver), никаких лишних `queue_redraw()` в `_process()` на статичных панелях; на сервере никаких ежесекундных тиков по БД — только ленивый расчёт `(server_utc - last_claim_utc) * net_rate`.
7. **Семантическое версионирование (SemVer 2.0.0):** Номер версии синхронизируется одновременно в `client/project.godot`, `server-side/app/core/config.py`, `server-side/pyproject.toml` (с PEP 440 маппингом предрелизов `0.1.0.dev1`) и `CHANGELOG.md`.
8. **Обязательная автодокументация:** Любое изменение кода, UI, API, схем БД или баланса в том же изменении обновляет `CHANGELOG.md`, карточки `docs/stories/`, `docs/ROADMAP.md`, `GDD/` / `docs/` и doc-комментарии (`##` в GDScript, docstrings в Python).
9. **Обязательные тесты и паритет ($\ge 80\%$):** Калькуляторы `client/src/domain/calculators/` и сервисы `server-side/app/services/` покрываются тестами (включая parity-тесты идентичности формул GDScript ↔ Python), а клиент проверяется smoke-сценой в Godot без ошибок и предупреждений.
10. **Канонические утилиты дизайна (Solution Efficiency):** `YAGNI → переиспользование UiPalette, ThemeApplier, NumberFormatter, FontRegistry, VectorIcon, ApiEnvelope → стандартные средства Godot 4 / Python stdlib → установленные пакеты → минимум кода`. Не использовать имя `ColorPalette` (конфликт со встроенным классом Godot 4.4+).
11. **Не коммитить и не пушить** в Git без явной команды пользователя.
12. **Не менять стек и языки** (например, не тащить C#, TypeScript-бэкенд, WebSockets вместо REST+Gzip, SQLite вместо PostgreSQL) без прямого запроса пользователя.
13. **Гигиена секретов:** Никогда не печатать пароли, ключи API и содержимое `.env` / `export_credentials.cfg` в чат или логи.
14. **Сборка в GitHub Actions и релиз APK:** При выпуске версий и релизов сборка проекта обязательно выполняется в **GitHub Actions** (`.github/workflows/build-release.yml` с прогоном всех headless smoke-тестов), а готовый подписанный `.apk` и `update-manifest.json` автоматически загружаются в **GitHub Releases** (+ указатель `channel-dev` / `channel-stable` для внутриигрового `UpdateService`); бинарные `.apk` никогда не коммитятся в Git (`.agents/rules/github-actions-apk-release.md`).

## Куда класть работу

| Задача | Куда |
|---|---|
| Цвета, стили `StyleBoxFlat`, шрифты, формат единиц | `client/src/theme/` (`UiPalette`, `ThemeApplier`, `FontRegistry`, `NumberFormatter`) |
| Переиспользуемый UI-виджет | `client/src/ui/components/` |
| Экран одной из 6 вкладок / модальное окно | `client/src/ui/screens/<tab>/` или `client/src/ui/modals/` |
| Чистая формула чипа / тепла / ЦОД / рынка | `client/src/domain/calculators/` + зеркало в `server-side/app/services/` |
| Контракт запроса/ответа API и мок-данные | `server-side/app/schemas/` + `client/src/network/` (`ApiInterface`, `LocalMockGateway`, `HttpApiGateway`) |
| REST-эндпоинт FastAPI | `server-side/app/api/v1/endpoints/` + регистрация в `router.py` |
| Таблица PostgreSQL / миграция / ключ Redis | `server-side/app/db/` (с регистрацией в `base.py` по скиллу `db-migrations`) |
| Геймдизайн-формула vs инженерное решение / задача | `GDD/` (геймдизайн) · `docs/adr/` (ADR) · `docs/stories/` (User Story) |

## Подключенные правила и скиллы (`.agents/`)

* **Правила (`.agents/rules/`):** `autodocs.md`, `story-completion.md`, `stack-lock.md`, `code-standards.md`, `github-actions-apk-release.md` (+ глобальное `semver-versioning.md`).
* **Скиллы (`.agents/skills/`):** `changelog`, `conventional-commits`, `docs-decisions`, `db-migrations`, `client-perf-audit`, `server-ops`, `net-security-ops`, `thermo-nuclear-review`, `thermo-nuclear-code-quality-review`, `thermos`. Подробности автоподхвата: [docs/SKILLS.md](docs/SKILLS.md).

## Карта документации

| Файл | Содержание |
|---|---|
| [docs/CONTEXT.md](docs/CONTEXT.md) | **Полный контекст** продукта, архитектуры, текущего среза и глоссарий |
| [docs/ROADMAP.md](docs/ROADMAP.md) | **Глобальный инженерный роадмап** (Фазы / Эпики 0–6 с чекбоксами) |
| [docs/stories/README.md](docs/stories/README.md) | **Реестр User Stories** и матрица трассируемости `ROADMAP ↔ US` |
| [docs/adr/README.md](docs/adr/README.md) | **Реестр ADR** (принятые архитектурные решения `ADR-0001..0006`) |
| [docs/STACK.md](docs/STACK.md) | Зафиксированный стек, версии и отвергнутые альтернативы |
| [docs/CODE_STYLE.md](docs/CODE_STYLE.md) | **Стандарты GDScript & Python (`≤ 400` строк)**, типизация, модульность |
| [docs/ui/README.md](docs/ui/README.md) | **Реестр UI-спецификаций** сетки `1080×2400`, HUD и экранов |
| [docs/TOOLING.md](docs/TOOLING.md) | Инструменты разработки, Godot MCP, Docker, тесты |
| [docs/SKILLS.md](docs/SKILLS.md) | Как работают Rules и Skills без ручных команд |
| [docs/CI_RELEASE.md](docs/CI_RELEASE.md) | Модель релизных каналов (`dev` / `stable`) и пайплайн GitHub Actions |
| [docs/PERF_AUDIT.md](docs/PERF_AUDIT.md) | Отчёт аудита мобильной производительности (`60/30 FPS`, `_draw()`, Gzip) |
| [GDD/Chip Tycoon Simulator.md](GDD/Chip%20Tycoon%20Simulator.md) | Канонический Game Design Document (механики и баланс) |
| [GDD/technical GDD.md](GDD/technical%20GDD.md) | Спецификация серверных модулей, античита и мобильной сети |
