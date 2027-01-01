# Реестр Пользовательских Историй (User Stories) — Chip Tycoon Simulator

В данном реестре ведутся все пользовательские истории (**User Stories / US**), детализирующие шаги из [docs/ROADMAP.md](../ROADMAP.md). Каждая задача отслеживается с журналом статуса разработки (`Status Log`) и проверкой реального подключения в рантайме.

### Срез статусов эпиков (аудит кода 2027-01-01, `v0.1.0`)

| Эпик | Фаза ROADMAP | Статус | Вердикт аудита |
|---|---|---|---|
| [Epic 0](epic-0/epic-0-foundation-shell-api.md) | Фаза 0 | ✅ Completed | `AppShell`, `TopHud`, 6 вкладок `BottomNavBar`, `UiPalette`, `NumberFormatter`, `LocalMockGateway`, FastAPI `/health` + `/api/v1/ping` и smoke-тест подключены |
| [Epic 1](epic-1/epic-1-ui-kit-and-modals.md) | Фаза 1 | ✅ Completed | UI-Kit (7 виджетов), `ProfileModal`, `LeaderboardsModal` (4 рейтинга), `SettingsModal`, `ShopQuestsModal`, `UpdateModal` + `UpdateService` (самообновление APK с GitHub) и схемы FastAPI `profile.py` подключены |
| [Epic 2](epic-2/epic-2-six-game-screens.md) | Фаза 2 | ✅ Completed | Полная интерактивная UI-вёрстка всех 6 экранов (`ЦОД`, `Чипы`, `Лаба`, `Рынок`, `PvP`, `Кланы`) + полный пакет Pydantic-схем и 6 роутеров FastAPI + `stage2_smoke_test.tscn` подключены |
| [Epic 3](epic-3/epic-3-core-math-and-simulation.md) | Фаза 3 | ✅ Completed | `ChipCalculator` + `ThermalSolver` (100% паритет с `chip_validator.py`), `MarketCurve` 24ч, `DatacenterCalculator` (боттлнек CPU, системный троттлинг, защита от банкротства), `AfkIncomeModal` (`×2`) и `LabProgressionCalc` подключены |
| [Epic 4](epic-4/epic-4-pvp-clans-and-monetization.md) | Фаза 4 | ✅ Completed | `PvpCalculator` + `pvp_simulator.py` (3 вектора, эксплойты, ELO), `ClanCalculator` (пул Кланового ЦОД, доли дохода $\le 100\%$, анти-абьюз Топ-3), `RewardedAdsService` (все 5 точек GDD), визуализация скинов и задания подключены |
| [Epic 5](epic-5/epic-5-authoritative-backend.md) | Фаза 5 | ✅ Completed | PostgreSQL 16 (`JSONB`, `FOR UPDATE`), Alembic, Redis (`idem:*`, `pvp:battle:*` TTL 15м, `lb:*` `ZSET`), все 8 серверных сервисов и боевой `HttpApiGateway` + `stage5_smoke_test.tscn` подключены |
| [Epic 6](epic-6/epic-6-balance-polish-release.md) | Фаза 6 | ✅ Completed | `ProgressionBalanceCalc` + `progression_balance.py` (`14NM→2NM`, `7×7`, ROI), GPU-шейдер `thermal_vision.gdshader`, синтезатор `SynthSoundBank`, `MobileSdkBridge` (Ads, Billing `verify-iap`, Push), шрифты SIL OFL 1.1, [PERF_AUDIT.md](../PERF_AUDIT.md), пресеты `.apk`/`.aab`/`.ipa` и `stage6_smoke_test.tscn` подключены |

---

## 📄 Шаблоны (Templates)

- **[TEMPLATE-EPIC.md](TEMPLATE-EPIC.md)** — шаблон описания эпика.
- **[TEMPLATE.md](TEMPLATE.md)** — шаблон отдельной задачи (User Story) с ТЗ для AI-агента и журналом прогресса.

---

## ⚙️ Правила обновления статусов (для AI-агентов и разработчиков)

1. **Старт задачи:** При взятии задачи в работу переведи статус в `🏗️ In Progress` в файле `us-X0Y-*.md`, файле эпика `epic-X-*.md` и таблице трассируемости ниже.
2. **Ход разработки:** Записывай в таблицу **Status Log** ключевые шаги, команды запуска (`godot --headless`, `pytest`, `docker compose`) и результаты проверки.
3. **Завершение задачи:** Перевод в `✅ Completed` разрешён **только** при выполнении всех пунктов DoD, соблюдении лимита `≤ 400` строк на файл и прохождении **Runtime Wire-Up Gate**.
4. **Синхронизация с ROADMAP:** При смене статуса задачи обновляй чекбоксы `[x]` в [docs/ROADMAP.md](../ROADMAP.md).
5. **🚫 Runtime Wire-Up Gate (строго):**  
   **Запрещено** закрывать US / Epic / чекбокс `ROADMAP` только потому, что файл/класс/схема/тест созданы на диске.  
   Код обязан **вызываться из реального пути приложения** (UI-кнопка/экран ↔ `BackendGateway` ↔ `GameState` / роутер FastAPI) и давать **наблюдаемый эффект**, а в `Status Log` должно быть записано, как именно проверен вызов. Канон: [AGENTS.md](../../AGENTS.md) и [`.agents/rules/story-completion.md`](../../.agents/rules/story-completion.md).

---

## 🗺️ Матрица трассируемости (`ROADMAP ↔ User Stories`)

| Шаг ROADMAP | Описание шага | Код US | Эпик | Статус | Карточка задачи |
|---|---|---|---|---|---|
| **Шаг 0.1** | Godot 4.8 `1080×2400`, `UiPalette`, `HighTechTheme`, `NumberFormatter` | **US-001** | [Epic 0](epic-0/epic-0-foundation-shell-api.md) | ✅ | [us-001-theme-and-formatter.md](epic-0/us-001-theme-and-formatter.md) |
| **Шаг 0.2** | `AppShell`, `TopHud`, 6 вкладок `BottomNavBar` (`VectorIcon`), `ModalLayer` | **US-002** | [Epic 0](epic-0/epic-0-foundation-shell-api.md) | ✅ | [us-002-app-shell-navigation.md](epic-0/us-002-app-shell-navigation.md) |
| **Шаг 0.3** | Autoload-ядро и `BackendGateway` (`LocalMockGateway` + `request_id`) | **US-003** | [Epic 0](epic-0/epic-0-foundation-shell-api.md) | ✅ | [us-003-dual-mode-gateway.md](epic-0/us-003-dual-mode-gateway.md) |
| **Шаг 0.4** | Серверный каркас FastAPI (`GZip`, `/health`, `common.py`, Docker Compose) | **US-004** | [Epic 0](epic-0/epic-0-foundation-shell-api.md) | ✅ | [us-004-fastapi-docker-skeleton.md](epic-0/us-004-fastapi-docker-skeleton.md) |
| **Шаг 1.1** | UI-Kit компонентов (`TechPanel`, `UpgradeCard`, `SegmentedTabs`, `TechSlider`) | **US-101** | [Epic 1](epic-1/epic-1-ui-kit-and-modals.md) | ✅ | [us-101-ui-kit-components.md](epic-1/us-101-ui-kit-components.md) |
| **Шаг 1.2** | Модальные окна Профиля (8 статов) и Таблиц лидеров (4 рейтинга) | **US-102** | [Epic 1](epic-1/epic-1-ui-kit-and-modals.md) | ✅ | [us-102-profile-and-leaderboards.md](epic-1/us-102-profile-and-leaderboards.md) |
| **Шаг 1.3** | Модальные окна Настроек, Магазина/Заданий и схемы `schemas/profile.py` | **US-103** | [Epic 1](epic-1/epic-1-ui-kit-and-modals.md) | ✅ | [us-103-settings-shop-and-dto.md](epic-1/us-103-settings-shop-and-dto.md) |
| **Шаг 1.4** | CI-сборка APK в GitHub Releases и внутриигровое обновление `user://updates/` | **US-104** | [Epic 1](epic-1/epic-1-ui-kit-and-modals.md) | ✅ | [us-104-github-apk-self-updater.md](epic-1/us-104-github-apk-self-updater.md) |
| **Шаг 2.1** | Полный UI экрана Дата-центра / ЦОД (мнемосхема стоек, PSU, кулеры, баланс) | **US-201** | [Epic 2](epic-2/epic-2-six-game-screens.md) | ✅ | [us-201-datacenter-screen.md](epic-2/us-201-datacenter-screen.md) |
| **Шаг 2.2** | Полный UI Конструктора чипов (`CPU/GPU/TPU`, сетка, режим «Тепловизор») | **US-202** | [Epic 2](epic-2/epic-2-six-game-screens.md) | ✅ | [us-202-chip-designer-screen.md](epic-2/us-202-chip-designer-screen.md) |
| **Шаг 2.3** | Полный UI экранов Лаборатории (слоты таймеров) и Рынка (тренд + кривая 24ч) | **US-203** | [Epic 2](epic-2/epic-2-six-game-screens.md) | ✅ | [us-203-laboratory-and-market-screens.md](epic-2/us-203-laboratory-and-market-screens.md) |
| **Шаг 2.4** | Полный UI экранов PvP-взломов, Кланов и все схемы `app/schemas/*.py` | **US-204** | [Epic 2](epic-2/epic-2-six-game-screens.md) | ✅ | [us-204-pvp-clans-and-api-schemas.md](epic-2/us-204-pvp-clans-and-api-schemas.md) |
| **Шаг 3.1** | `ChipCalculator` + `ThermalSolver` + серверный паритет `chip_validator.py` | **US-301** | [Epic 3](epic-3/epic-3-core-math-and-simulation.md) | ✅ | [us-301-chip-and-thermal-math-parity.md](epic-3/us-301-chip-and-thermal-math-parity.md) |
| **Шаг 3.2** | Экономика Рынка и 24-часовая кривая устаревания чипов | **US-302** | [Epic 3](epic-3/epic-3-core-math-and-simulation.md) | ✅ | [us-302-market-curve-and-lifecycle.md](epic-3/us-302-market-curve-and-lifecycle.md) |
| **Шаг 3.3** | Симуляция ЦОД (боттлнек CPU, системный троттлинг, свет, банкротство, AFK) | **US-303** | [Epic 3](epic-3/epic-3-core-math-and-simulation.md) | ✅ | [us-303-datacenter-simulation-and-afk.md](epic-3/us-303-datacenter-simulation-and-afk.md) |
| **Шаг 3.4** | Прогрессия Лаборатории, разблокировки и бесконечные исследования по UTC | **US-304** | [Epic 3](epic-3/epic-3-core-math-and-simulation.md) | ✅ | [us-304-laboratory-progression-tree.md](epic-3/us-304-laboratory-progression-tree.md) |
| **Шаг 4.1** | Тактические PvP-взломы (3 боевых вектора, эксплойты, ELO) | **US-401** | [Epic 4](epic-4/epic-4-pvp-clans-and-monetization.md) | ✅ | [us-401-tactical-pvp-hacking.md](epic-4/us-401-tactical-pvp-hacking.md) |
| **Шаг 4.2** | Кланы до 20 чел., пул чипов Кланового ЦОД, доли дохода и анти-абьюз Топ-3 | **US-402** | [Epic 4](epic-4/epic-4-pvp-clans-and-monetization.md) | ✅ | [us-402-clans-and-weekly-wars.md](epic-4/us-402-clans-and-weekly-wars.md) |
| **Шаг 4.3** | Косметические скины, задания и интеграция 5 точек Rewarded Ads | **US-403** | [Epic 4](epic-4/epic-4-pvp-clans-and-monetization.md) | ✅ | [us-403-monetization-skins-and-rewarded-ads.md](epic-4/us-403-monetization-skins-and-rewarded-ads.md) |
| **Шаг 5.1** | Модели SQLAlchemy 2.0 (`JSONB`), миграции Alembic и неймспейсы Redis | **US-501** | [Epic 5](epic-5/epic-5-authoritative-backend.md) | ✅ | [us-501-postgres-alembic-and-redis.md](epic-5/us-501-postgres-alembic-and-redis.md) |
| **Шаг 5.2** | Auth (Guest/Google/Apple JWT), идемпотентность `request_id` и `FOR UPDATE` | **US-502** | [Epic 5](epic-5/epic-5-authoritative-backend.md) | ✅ | [us-502-auth-jwt-idempotency-and-ratelimit.md](epic-5/us-502-auth-jwt-idempotency-and-ratelimit.md) |
| **Шаг 5.3** | Реализация всех 8 серверных сервисов из `technical GDD.md` | **US-503** | [Epic 5](epic-5/epic-5-authoritative-backend.md) | ✅ | [us-503-eight-authoritative-services.md](epic-5/us-503-eight-authoritative-services.md) |
| **Шаг 5.4** | Перевод клиента на боевой `HttpApiGateway` с ретраями и индикацией сети | **US-504** | [Epic 5](epic-5/epic-5-authoritative-backend.md) | ✅ | [us-504-client-http-api-gateway.md](epic-5/us-504-client-http-api-gateway.md) |
| **Шаг 6.1** | Математическая балансировка `CPU → GPU → TPU` и полировка шейдеров/звука | **US-601** | [Epic 6](epic-6/epic-6-balance-polish-release.md) | ✅ | [us-601-progression-balance-and-polish.md](epic-6/us-601-progression-balance-and-polish.md) |
| **Шаг 6.2** | Мобильные SDK, OFL-шрифты, аудит FPS/трафика и релиз `v1.0.0` (`.aab`/`.ipa`) | **US-602** | [Epic 6](epic-6/epic-6-balance-polish-release.md) | ✅ | [us-602-mobile-sdks-perf-audit-and-release-packaging.md](epic-6/us-602-mobile-sdks-perf-audit-and-release-packaging.md) |
