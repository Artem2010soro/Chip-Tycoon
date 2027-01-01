# Changelog

Все значимые изменения проекта **Chip Tycoon Simulator** документируются в этом файле.
Формат основан на [Keep a Changelog](https://keepachangelog.com/ru/1.1.0/), проект строго придерживается [Semantic Versioning 2.0.0](https://semver.org/lang/ru/).

## [Unreleased]

## [0.1.0] - 2027-01-01

### Этап 6 — Балансировка прогрессии, полировка эффектов, мобильные SDK и подготовка к релизу (`Epic 6`)
- **Balance:** Выверена математическая кривая прогрессии `CPU (14NM/7NM, 4×4) → GPU (7NM/5NM, 5×5..6×6 + боттлнеки) → TPU (3NM/2NM, 7×7 + бесконечные исследования + кланы)` через `ProgressionBalanceCalc` и его 100% серверное зеркало `server-side/app/services/progression_balance.py` (`US-601`: автоматическое продвижение техпроцесса `14NM → 7NM → 5NM → 3NM → 2NM`, снятие лимита сетки до `7×7`, расчёт окупаемости чипа ROI в минутах в Конструкторе и живой советник узких мест на экране ЦОД).
- **UI/UX:** Реализован мобильный GPU-шейдер режима «Тепловизор» `client/assets/shaders/thermal_vision.gdshader` (`0` циклов в `fragment()`, передача температур подложки `4×4..7×7` через билинейную `ImageTexture`) и улучшены неоновые импульсы шин трафика в `DatacenterMnemonicView` с автоматическим упрощением частиц в режиме `30 FPS` Battery Saver (`US-601`).
- **Feat:** Добавлен процедурный PCM-синтезатор звука `SynthSoundBank` в `AudioHaptics` (`US-601`: 4-голосный пул UI SFX `tap`, `upgrade`, `fabricate`, `victory`, `alert` + бесшовный эмбиент-дрон ЦОД с привязкой к слайдерам `music_volume` / `sfx_volume` и мобильной вибрации Haptics).
- **Feat:** Реализован кроссплатформенный мост нативных мобильных SDK `MobileSdkBridge` (`US-602`: адаптер `AdMob` / `AppLovin MAX` для `RewardedAdsService`, покупка пакетов кристаллов `iap_crystals_200` / `iap_crystals_600` через `Google Play Billing` / `StoreKit` со сквозной HMAC-верификацией `/api/v1/monetization/verify-iap` и защитой от повторов, а также планировщик локальных push-уведомлений ОС по UTC-таймерам Лаборатории).
- **Chore:** Временные шрифты заменены на открытые шрифты под лицензией **SIL Open Font License 1.1** (*JetBrains Mono* для `TechMono` и *IBM Plex Sans* для `TechUI` + `client/assets/fonts/OFL.txt`), уменьшив вес шрифтового бандла на `65.1%` (`2.75 МБ → 0.96 МБ`) (`US-602`).
- **Perf:** Выполнен и задокументирован финальный аудит [docs/PERF_AUDIT.md](docs/PERF_AUDIT.md) (`client-perf-audit`): `0` аллокаций `StyleBoxFlat` в `_draw()`, `PROCESS_MODE_DISABLED` для 5 скрытых экранов `AppShell`, оконный пул из 15 строк для Топ-100 в `LeaderboardsModal` и подтверждённое сжатие Gzip `-69.8%` (`6.38 KB` на `bootstrap`) (`US-602`).
- **Build/CI:** В `client/export_presets.cfg` добавлены релизные пресеты `Android AAB` (`.aab`) и `iOS` (`.ipa`) при полном сохранении совместимости самообновления `Android` (`.apk`), а пакеты `test_stage6_progression_and_perf.py` и `stage6_smoke_test.tscn` (offline + live `Uvicorn`) подключены в `.github/workflows/build-release.yml` (`US-602`).

## [0.1.0-dev.7] - 2027-01-01

### Этап 5 — Авторитарный сервер (`server-side`) и сетевая синхронизация (`Epic 5`)
- **DB:** Спроектированы модели SQLAlchemy 2.0 для PostgreSQL 16 (`players`, `player_wallets` с `SELECT ... FOR UPDATE` и `CHECK >= 0`, `economy_transactions`, `chip_blueprints` с `JSONB` и `GIN`-индексом, `player_world_states`, `clans`, `clan_members`, `clan_weekly_statuses`), настроена асинхронная конфигурация Alembic и начальная миграция `0001_initial_schema`, а также асинхронный адаптер `RedisGateway` (`idem:*` TTL 24ч, `pvp:battle:*` TTL 15м, `pvp:bucket:*` и 4 `Sorted Sets` `lb:*`) (`US-501`).
- **API:** Реализовано ядро безопасности: гостевая JWT-авторизация (`HS256`, `/api/v1/auth/guest`), привязка Google Play Games / Apple Game Center (`/api/v1/auth/bind-platform`), дедупликация всех мутирующих запросов по `idem:{player_id}:{request_id}` в Redis и Rate Limiting с определением `real_ip` за доверенными прокси (`US-502`).
- **Feat:** Реализованы и подключены к роутерам `/api/v1/*` все 8 авторитарных сервисов из `technical GDD.md` (`Auth & Profile`, `Chip Validator`, `Laboratory & UTC Research`, `Data Center & Lazy Idle Economy` без фоновых тиков, `PvP Hacking` с восстановлением сессии `battle_id` в течение 15 мин, `Clan & Weekly War Settlement Worker` с анти-абьюзом сундуков Топ-3, `Leaderboard Service` в Redis `ZSET` и `Monetization & S2S/IAP Anti-Fraud`) (`US-503`).
- **Feat:** Реализован боевой клиентский транспорт `HttpJsonClient` + `HttpApiGateway` (`US-504`: `Accept-Encoding: gzip` + декомпрессия Gzip, хранение JWT-сессии, авто-ретраи при потере пакетов без смены `request_id`, неблокирующий фоновый `Thread`-синк дохода в `GameState` при сохранении 100% оффлайн-песочницы Конструктора чипов).
- **UI/UX:** Добавлен живой индикатор сетевого статуса и задержки (`MOCK` / `● <мс>` / `⟳ СЕТЬ` / `✕ ОФФЛАЙН`) в `TopHud` и управление онлайн-синхронизацией / привязкой облачного ID в `SettingsModal`.
- **Build/CI:** Добавлены серверный интеграционный пакет `test_stage5_backend.py` (`16/16` тестов `pytest`) и живой E2E smoke-тест `stage5_smoke_test.tscn` (`Godot 4.8 ↔ FastAPI/Uvicorn`), оба подключены в `.github/workflows/build-release.yml`.

## [0.1.0-dev.6] - 2027-01-01

### Этап 4 — Асинхронный PvP, Кланы, Задания и все 5 точек Rewarded Ads (`Epic 4`)
- **Feat:** Реализован тактический симулятор PvP-взломов `PvpCalculator` и его 100% серверное зеркало `server-side/app/services/pvp_simulator.py` (`US-401`: генерация 4 целей по корзинам ELO и мощности ЦОД, покупка и применение скриптов-эксплойтов `+30% / -15%`, противостояние 3 боевых векторов, пересчёт рейтинга по формуле Арпада Эло `K=32` и анти-грифинг защита ресурсов обороняющегося) с parity-тестами `test_pvp_parity.py`.
- **Feat:** Реализована кооперативная экономика Кланов `ClanCalculator` (`US-402`: автоматическое бесплатное дублирование лучших чипов в пул Кланового ЦОД, монтаж/снятие чипов в клановых стойках со сменой места в еженедельной войне, управление ролями `Глава / Заместитель / Участник`, начисление пассивной доли дохода игроку при $\sum \le 100\%$ и анти-абьюз выдача еженедельных сундуков Топ-3 с защитой от кика и лимитом 1 сундук в неделю).
- **Feat:** Подключён единый мок-провайдер `RewardedAdsService` для всех 5 точек рекламы из GDD (`US-403`: `×2 AFK-доход`, буст `×2 профит`, `-15 мин` таймера Лаборатории, бесплатный реролл целей PvP и периодический спонтанный бонус на экране ЦОД), визуальная отрисовка косметических скинов корпуса чипа (`OBSIDIAN CARBON`) и стоек ЦОД (`CRYO NEON BLADE`) и расширенный пул ежедневных заданий.
- **Build/CI:** Добавлен сквозной тест `stage4_smoke_test.tscn` и подключён в `.github/workflows/build-release.yml`.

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
