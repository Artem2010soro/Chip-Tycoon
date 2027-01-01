# Changelog

Все значимые изменения проекта **Chip Tycoon Simulator** документируются в этом файле.
Формат основан на [Keep a Changelog](https://keepachangelog.com/ru/1.1.0/), проект строго придерживается [Semantic Versioning 2.0.0](https://semver.org/lang/ru/).

## [Unreleased]

## [0.1.0-dev.5] - 2027-01-01

### Этап 3 — Core-механики, инженерная математика и серверный паритет (`Epic 3`)
- **Feat:** Реализована инженерная математика Конструктора чипов `ChipCalculator` + `ThermalSolver` (`US-301`: бонусы соседства `Core ↔ Cache L1/L2`, краевой бонус `+30%` и внутренний штраф `-15%` контроллера памяти, штраф изоляции `-35%` и отсутствия шины данных `-12%`, рассеивание тепла пустыми ячейками и теплоотводами, 2D тепловая карта `°C` и пропорциональный локальный троттлинг при превышении TDP корпуса) и её 100% зеркало на сервере `server-side/app/services/chip_validator.py` с parity-тестами `test_chip_parity.py`.
- **Feat:** Реализована экономика Рынка `MarketCurve` (`US-302`: 14-дневная автоматическая ротация глобального тренда, пиковая доходность `100%` в первые 24 часа и экспоненциальная кривая устаревания до базовых `30%`).
- **Feat:** Реализована симуляция Дата-центра `DatacenterCalculator` и модальное окно `AfkIncomeModal` (`US-303`: боттлнек `CPU → GPU/TPU`, системный троттлинг по лимитам PSU и охлаждения, тарификация электроэнергии, автоматическая защита от банкротства без ухода баланса в минус и отчёт оффлайн-прибыли с кнопкой удвоения `×2 за рекламу`).
- **Feat:** Реализовано дерево прогрессии Лаборатории `LabProgressionCalc` (`US-304`: блокировка и открытие `TPU`, расширение сетки до `6×6`, открытие торговых слотов Рынка и лимитов ЦОД, а также формула масштабирования стоимости и времени бесконечных процентных технологий).
- **Build/CI:** Добавлен сквозной тест `stage3_smoke_test.tscn` и подключён в `.github/workflows/build-release.yml`.

## [0.1.0-dev.4] - 2027-01-01

### Этап 2 — Графический интерфейс всех 6 игровых разделов и полный контракт API (`Epic 2`)
- **UI/UX:** Свёрстан стартовый экран **Дата-центра / ЦОД** (`US-201`: телеметрия валового дохода/оплаты света/чистой прибыли, 3-колоночная мнемосхема `DatacenterMnemonicView` с синергией CPU, HBM, сеткой подстанций PSU `2×4`, 4 вертикальными стойками с импульсами шин данных, медным теплообменником и 8 вращающимися кулерами, панель `DatacenterAllocationCard` `Фарм $ / Firewall / Атака = 100%` с таймером КД и вкладки апгрейдов/монтажа чипов).
- **UI/UX:** Свёрстан экран **Конструктора чипов** (`US-202`: выбор архитектуры `CPU / GPU / TPU`, масштабируемая подложка `ChipGridCanvas` `4×4..6×6` без фонового `_process()`, подсветка линий бонусов соседства, режим **«Схема ↔ Тепловизор»**, калькулятор `ChipPreviewCalc`, палитра модулей и кнопки «Выпустить на Рынок» / «Собрать для ЦОД»).
- **UI/UX:** Свёрстаны экраны **Лаборатории** и **Рынка** (`US-203`: 4 категории Лаборатории, карточки `LabSlotCard` с UTC прогресс-барами, ускорением за 💎/рекламу и открытием нового слота; баннер 2-недельного глобального тренда Рынка и торговые слоты `MarketSlotCard` с векторным мини-графиком 24-часовой кривой устаревания).
- **UI/UX:** Свёрстаны экраны **PvP-взломов** и **Кланов** (`US-204`: 3 боевых вектора, выбор расходника-эксплойта, визуализация пробоя Firewall `PvpBattleBanner`, реролл целей и журнал защит; переключение состояний «Без клана» `ClanNoClanView` и «В клане» с Клановым ЦОД, составом до 20 чел. и долями дохода `%`, Клановой войной и сундуками Топ-3 с анти-абьюз защитой).
- **API:** Добавлен полный набор серверных Pydantic v2 схем `server-side/app/schemas/{chip,datacenter,laboratory,market,pvp,clan}.py`, стабы роутеров `server-side/app/api/v1/endpoints/{chips,datacenter,laboratory,market,pvp,clans}.py`, тест контрактов `test_stage2_contracts.py` и синхронные обработчики в `BackendGateway` / `LocalMockGateway` (`MockStage2Seed`, `LocalMockStage2Ops`, `LocalMockMetaOps`).
- **Build/CI:** Добавлен сквозной headless тест `stage2_smoke_test.tscn` и подключён в `.github/workflows/build-release.yml`.
- **Docs:** Добавлены спецификация [docs/ui/screens-layout.md](docs/ui/screens-layout.md) и карточки `US-201`–`US-204` (`✅ Completed`).
- **Chore:** Закреплено постоянное правило `.agents/rules/github-actions-apk-release.md` (и инвариант №14 в `AGENTS.md`) об обязательной сборке проекта в GitHub Actions и автоматической загрузке готового `.apk` и `update-manifest.json` в GitHub Releases.

## [0.1.0-dev.3] - 2026-12-30

### Автосборка APK в GitHub Actions и внутриигровое самообновление с GitHub (`US-104`)
- **Feat:** Реализована внутриигровая система обновления с GitHub Releases (`UpdateService`, `UpdateCacheStore`, `GithubReleaseParser`, `SemVer`, `AndroidApkInstaller`): проверка каналов `dev` / `stable` через CDN-манифест `update-manifest.json` с фолбэком на GitHub Releases API, потоковая загрузка нового `.apk` в системную директорию игры `user://updates/` с проверкой размера и `SHA-256`, запуск системного установщика Android через встроенный `androidx.core.content.FileProvider` (`filesRoot`) и автоматическое удаление установочного `.apk` после установки, отмены или очистки.
- **UI/UX:** Добавлены сервисное модальное окно `UpdateModal` (`modal_id = "update"` — переключатель канала `DEV` / `STABLE`, сравнение текущей и доступной версии, прогресс-бар скачивания в МБ, кнопка установки / выдачи разрешения `REQUEST_INSTALL_PACKAGES` и очистки кэша), кнопка перехода к обновлению в `SettingsModal` и автоматический бейдж `⬆ vX.Y.Z` в `TopHud`.
- **Build/CI:** Расширен пайплайн `.github/workflows/build-release.yml` — установка Android SDK 36 и кэшируемого ключа подписи APK (для совместимости обновлений поверх установленной игры), прогон всех 3 headless smoke-тестов (`stage0_smoke_test`, `stage1_smoke_test`, `stage1_updater_smoke_test`), сборка `ChipTycoon-v*.apk`, генерация `update-manifest.json` (`SHA-256`) и автоматическая выгрузка артефактов в версионный GitHub Release и указатели каналов `channel-dev` / `channel-stable`.

## [0.1.0-dev.2] - 2026-12-30

### Этап 1 — UI-Kit, сервисные модальные окна, инженерная документация и Android-экспорт
- **Feat:** Реализована библиотека переиспользуемых компонентов UI-Kit Этапа 1 (`TechPanel`, `StatMiniCard`, `UpgradeCard`, `SegmentedTabs`, `TechSlider`, `TechToggle`, `ModalFrame`) и расширен набор векторных иконок `VectorIcon`.
- **UI/UX:** Свёрстаны и подключены в `ModalLayer` сервисные модальные окна **Профиля** (смена никнейма, 8 карточек статистики, позиции в мире), **Таблиц лидеров** (4 глобальных рейтинга с закреплённой строкой игрока), **Настроек** (звук, вибрация, эко-режим 30 FPS, уведомления, бонус сообщества `+10 💎`, копирование `ID ИГРОКА`) и **Магазина и Заданий** (валюта, бусты, скины чипов/стоек, ежедневные задания).
- **API:** Расширен `BackendGateway` / `LocalMockGateway`, добавлены серверные Pydantic v2 схемы `server-side/app/schemas/profile.py` и стабы роутеров `/api/v1/auth/guest`, `/api/v1/profile`, `/api/v1/leaderboards/{board_type}`, а также сквозной тест `stage1_smoke_test.tscn`.
- **Build/CI:** Добавлены пресет экспорта Android APK (`client/export_presets.cfg`) под `arm64-v8a` / `armeabi-v7a` и workflow `.github/workflows/build-release.yml` для автоматического прогона smoke-тестов, сборки `.apk` и публикации GitHub Release.
- **Docs:** Адаптирована инженерная система документации проекта (`README.md`, `CONTRIBUTING.md`, `AGENTS.md`, `docs/CONTEXT.md`, `docs/STACK.md`, `docs/CODE_STYLE.md`, `docs/ROADMAP.md`, `docs/TOOLING.md`, `docs/SKILLS.md`, `docs/CI_RELEASE.md`, реестр `docs/adr/`, UI-спецификации `docs/ui/`, реестр эпиков и задач `docs/stories/` и правила `.agents/rules/`).

## [0.1.0-dev.1] - 2026-12-30

### Этап 0 — Каркас проекта, дизайн-система и базовые контракты API
- **Feat:** Инициализирован клиентский проект Godot 4.8 (`client/`) под мобильную портретную ориентацию `1080×2400` с поддержкой Safe Area и режима экономии заряда (30 FPS).
- **UI/UX:** Создана хай-тек дизайн-система (`UiPalette`, `HighTechTheme.tres`, `ThemeApplier`, `FontRegistry` с моноширинными шрифтами `TechMono`, `NumberFormatter`).
- **UI/UX:** Собрана оболочка `AppShell` (`TopHud`, `BottomNavBar` на 6 вкладок с процедурными векторными иконками `VectorIcon` и точками уведомлений, `ModalLayer` и каркасы всех 6 игровых экранов без перезагрузки сцен).
- **API:** Реализован клиент-серверный слой `BackendGateway` (`ApiEnvelope` с UUID v4 `request_id`, `LocalMockGateway` с идемпотентностью и локальным сохранением, каркас `HttpApiGateway`).
- **API:** Создан серверный каркас `server-side/` на Python 3.12 + FastAPI (`GZipMiddleware`, `/health`, `/api/v1/ping`, Pydantic v2 схемы `common.py` с `server_utc`, `Dockerfile` и `docker-compose.yml` для `api`, `postgres`, `redis`).
- **Chore:** Переключен удаленный репозиторий `origin` на `https://github.com/Artem2010soro/Chip-Tycoon.git`, добавлены `AGENTS.md` и проектный набор AI-скиллов в `.agents/skills/`.
