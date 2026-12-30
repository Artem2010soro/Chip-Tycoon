# Инструменты разработки и проверки (Tooling)

Практический справочник по инструментам, MCP-серверам и командам проверки для монорепозитория **Chip Tycoon Simulator**.

---

## 1. Подключённые правила и MCP-инструменты

### Правила Antigravity
* Глобальное правило версионирования: `~/.gemini/config/rules/semver-versioning.md` (SemVer 2.0.0 для всех проектов).
* Проектный бриф: [AGENTS.md](../AGENTS.md).
* Проектные модульные правила в `.agents/rules/`:
  * `autodocs.md` — обязательное синхронное обновление документации и `CHANGELOG.md`;
  * `story-completion.md` — запрет `✅ Completed` без runtime wire-up;
  * `stack-lock.md` — защита зафиксированного стека Godot 4.8 + FastAPI + PostgreSQL + Redis;
  * `code-standards.md` — лимит `.gd` / `.py` `≤ 400` строк, типизация и границы `UI ↔ BackendGateway`.

### MCP-серверы
* **`godot` MCP** — прямой запуск и отладка проекта Godot 4.8 из агента:
  * `get_godot_version` — проверка установленной версии движка (`4.8.stable`);
  * `update_project_uids` — пересохранение ресурсов и обновление `.uid`;
  * `run_project` (`projectPath`, опционально `scene`) — запуск `AppShell` или smoke-теста в debug-режиме;
  * `get_debug_output` — чтение stdout и массива ошибок/предупреждений компилятора GDScript;
  * `stop_project` — корректная остановка тестового окна.

---

## 2. Основные команды локальной проверки

### Клиент (`client/` — Godot 4.8)
```powershell
# Первичный headless-импорт (создаёт .godot/global_script_class_cache.cfg на чистом клоне)
godot --headless --path client --import

# Автоматический прогон smoke-теста (возвращает exit code 0 при STAGE0_SMOKE_TEST_PASSED)
godot --headless --path client res://src/tests/stage0_smoke_test.tscn

# Интерактивный запуск портретного окна (450x1000 на ПК -> логические 1080x2400)
godot --path client
```

### Сервер (`server-side/` — FastAPI + Docker Compose)
```powershell
cd server-side

# Поднять все сервисы (api:8000, postgres:5432, redis:6379)
docker compose up --build -d

# Посмотреть статус healthcheck и логи
docker compose ps
docker compose logs --tail=50 api

# Локальная установка для запуска pytest вне Docker (Python 3.12+)
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -e ".[dev]"
pytest
```

---

## 3. Быстрый контроль лимита размера файлов (`≤ 400` строк)

Перед закрытием задачи убедись, что ни один скрипт не превысил порог в 400 строк:
```powershell
Get-ChildItem -Path client/src, server-side/app -Recurse -Include *.gd, *.py |
  ForEach-Object {
    [pscustomobject]@{
      File  = $_.FullName.Substring((Get-Location).Path.Length + 1)
      Lines = (Get-Content $_.FullName).Count
    }
  } | Where-Object { $_.Lines -gt 350 } | Sort-Object Lines -Descending
```
Если файл поднимается выше `350–400` строк — сначала декомпозируй его по правилам [docs/CODE_STYLE.md](CODE_STYLE.md).

---

## 4. Ритуал профилирования производительности

Не оптимизируй «вслепую»:
1. **Клиент:** проверяй время кадра (`Frame Time ms`), число вызовов `_draw()` и отсутствие фонового `_process()` на скрытых вкладках `AppShell`, а также работу ограничителя `Engine.max_fps = 30` при включении `battery_saver` (скилл `client-perf-audit`).
2. **Сервер:** проверяй размер JSON-ответов до и после `GZipMiddleware`, индексы PostgreSQL через `EXPLAIN (ANALYZE, BUFFERS)` и наличие `TTL` у временных ключей Redis (`idem:*`, `pvp:battle:*`).
