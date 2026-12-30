# Changelog

Все значимые изменения проекта **Chip Tycoon Simulator** документируются в этом файле.
Формат основан на [Keep a Changelog](https://keepachangelog.com/ru/1.1.0/), проект строго придерживается [Semantic Versioning 2.0.0](https://semver.org/lang/ru/).

## [Unreleased]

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
