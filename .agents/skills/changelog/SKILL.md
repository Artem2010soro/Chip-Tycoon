---
name: changelog
description: >-
  Maintain CHANGELOG.md in Keep a Changelog + SemVer 2.0.0 format in the same
  change as code, and synchronize release versions across Godot client and
  FastAPI server manifests. Use when adding changelog entries, finishing a
  development stage, cutting a release, or drafting store patch notes.
---

# Changelog & Release Versioning (Chip Tycoon Simulator)

Обновляй корневой `CHANGELOG.md` в том же изменении, что и код клиента (`client/`), сервера (`server-side/`), Docker-инфраструктуры или баланса. Не создавай дублирующих файлов истории изменений в подпапках.

## 1. Правила ведения `CHANGELOG.md`
1. Формат: [Keep a Changelog](https://keepachangelog.com/ru/1.1.0/) + **SemVer 2.0.0** (`https://semver.org/lang/ru/`).
2. Все текущие незарелиженные изменения записывай в секцию `## [Unreleased]`.
3. При выпуске этапа или релиза переноси пункты из `## [Unreleased]` в `## [X.Y.Z] - YYYY-MM-DD`.
4. В начале каждого пункта указывай категорию:
   * `Feat` — новые игровые механики, экраны, модули чипов, эндпоинты API;
   * `Fix` — исправления багов, рассинхронов, утечек или ошибок верстки;
   * `UI/UX` — визуальные улучшения `HighTechTheme`, анимации шин/кулеров, отзывчивость тача и Safe Area;
   * `Balance` — правки формул TDP, троттлинга, бонусов соседства, цен Лаборатории и кривой Рынка;
   * `API` / `DB` — изменения Pydantic-схем, контрактов `BackendGateway`, миграций SQLAlchemy/Alembic и ключей Redis;
   * `Perf` — оптимизация FPS (60/30 FPS), `_draw()`, шейдеров и размера Gzip-ответов;
   * `Build/CI`, `Refactor`, `Docs`, `Chore`.
5. Пиши емко (1–2 предложения): что изменилось и какой эффект для игрока, баланса или архитектуры.

## 2. Синхронизация версии при релизе (`X.Y.Z`)
При вырезке новой версии по SemVer 2.0.0 обязательно обнови номер версии во всех трех манифестах проекта одновременно:
1. `client/project.godot` → `config/version="X.Y.Z"`
2. `server-side/pyproject.toml` → `version = "X.Y.Z"` *(примечание: для предрелизов SemVer вида `0.1.0-dev.1` / `0.1.0-rc.1` в `pyproject.toml` используй эквивалентную форму PEP 440 `0.1.0.dev1` / `0.1.0rc1`, чтобы `setuptools` не падал с `InvalidVersion` при сборке Docker)*
3. `server-side/app/core/config.py` → `app_version: str = "X.Y.Z"`
4. `client/export_presets.cfg` → `version/name="X.Y.Z"` (при этом сборка готового `.apk` и выгрузка `ChipTycoon-vX.Y.Z.apk` + `update-manifest.json` в **GitHub Releases** выполняются автоматически через `.github/workflows/build-release.yml`).

На стадии начальной разработки (`0.y.z`, этапы `development_plan.md`):
* Завершение крупного этапа разработки или изменение контракта API → `0.Y.0` (сброс `PATCH` в `0`).
* Обратно совместимые багфиксы, верстка и балансные хотфиксы → `0.y.Z`.
* Выход стабильного продакшен-релиза с зафиксированным API v1 → `1.0.0`.

## 3. Публичные патчноуты (Google Play / App Store)
* Технический `CHANGELOG.md` всегда остается источником правды — не превращай его в маркетинговый текст.
* Если пользователь просит подготовить описание обновления для сторов, выжимай из секции `[X.Y.Z]` только видимые игроку изменения (`Feat`, `UI/UX`, `Balance`, заметные `Fix`, `Perf`) на языке релиза (1–3 коротких пункта), пропуская внутренний `Refactor`, `DB` и `Build/CI`.
