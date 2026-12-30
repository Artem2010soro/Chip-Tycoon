# Changelog

Все значимые изменения проекта **Chip Tycoon Simulator** документируются в этом файле.
Формат основан на [Keep a Changelog](https://keepachangelog.com/ru/1.1.0/), проект строго придерживается [Semantic Versioning 2.0.0](https://semver.org/lang/ru/).

## [Unreleased]

## [0.1.0-dev.1] - 2026-12-30

### Этап 0 — Каркас проекта, дизайн-система и базовые контракты API
- **Feat:** Инициализирован клиентский проект Godot 4.8 (`client/`) под мобильную портретную ориентацию `1080×2400` с поддержкой Safe Area и режима экономии заряда (30 FPS).
- **UI/UX:** Создана хай-тек дизайн-система (`UiPalette`, `HighTechTheme.tres`, `ThemeApplier`, `FontRegistry` с моноширинными шрифтами `TechMono`, `NumberFormatter`).
- **UI/UX:** Собрана оболочка `AppShell` (`TopHud`, `BottomNavBar` на 6 вкладок с процедурными векторными иконками `VectorIcon` и точками уведомлений, `ModalLayer` и каркасы всех 6 игровых экранов без перезагрузки сцен).
- **API:** Реализован клиент-серверный слой `BackendGateway` (`ApiEnvelope` с UUID v4 `request_id`, `LocalMockGateway` с идемпотентностью и локальным сохранением, каркас `HttpApiGateway`).
- **API:** Создан серверный каркас `server-side/` на Python 3.12 + FastAPI (`GZipMiddleware`, `/health`, `/api/v1/ping`, Pydantic v2 схемы `common.py` с `server_utc`, `Dockerfile` и `docker-compose.yml` для `api`, `postgres`, `redis`).
- **Chore:** Переключен удаленный репозиторий `origin` на `https://github.com/Artem2010soro/Chip-Tycoon.git`, добавлены `AGENTS.md` и проектный набор AI-скиллов в `.agents/skills/`.
