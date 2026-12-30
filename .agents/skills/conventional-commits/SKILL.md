---
name: conventional-commits
description: >-
  Format git commit messages using Conventional Commits aligned with SemVer 2.0.0
  and Chip Tycoon Simulator module scopes. Use when creating a git commit,
  drafting a commit message, or reviewing commit history.
---

# Conventional Commits (Chip Tycoon Simulator)

Перед созданием коммита проверь `git log -n 5`, если история уже есть. Формируй сообщения строго по спецификации Conventional Commits 1.0.0 в связке с SemVer 2.0.0.

## Формат
```text
<type>(<scope>): <description>

[optional body]

[optional footer(s)]
```

* Длина заголовка — **не более 100 символов**.
* Повелительное наклонение, строчная первая буква после двоеточия, без точки в конце.
* Язык описания: английский (`feat(datacenter): add systemic power throttling solver`), если пользователь явно не попросил коммит на русском.

## Типы и связь с SemVer 2.0.0
* `feat` — новая функциональность игры или API (соответствует `MINOR` в SemVer).
* `fix` — исправление бага (соответствует `PATCH` в SemVer).
* `perf` — оптимизация FPS, отрисовки `_draw()`, шейдеров или SQL/Redis-запросов (`PATCH`).
* `refactor` — переработка структуры кода без изменения поведения.
* `style` — правки визуальной темы / форматирования кода без изменения логики.
* `test` — smoke-тесты Godot и unit/integration-тесты FastAPI (`pytest`).
* `docs` — обновления `GDD/`, `CHANGELOG.md`, `AGENTS.md`.
* `build` / `ci` / `chore` — зависимости (`pyproject.toml`), экспорт Godot, Docker, инфраструктура.
* `revert` — откат предыдущего коммита.

**Ломающие изменения (Breaking Changes):**
Добавляй `!` после типа/скоупа (`feat(schemas)!: ...`) и футер `BREAKING CHANGE: <описание миграции контракта>` — сигнализирует повышение `MAJOR` (или `MINOR` на стадии `0.y.z`).

## Рекомендуемые скоупы проекта (`<scope>`)
Используй реальные подсистемы монорепозитория, не выдумывай чужие скоупы:
* **Клиент (`client/`):** `client`, `shell`, `theme`, `ui`, `market`, `chip`, `datacenter`, `lab`, `pvp`, `clans`, `modals`, `gateway`
* **Сервер (`server-side/`):** `server`, `schemas`, `validator`, `db`, `redis`, `auth`, `docker`
* **Общее / Документация:** `gdd`, `skills`, `release`
