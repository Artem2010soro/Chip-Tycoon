# Chip Tycoon Simulator (Silicon & Server Tycoon)

Мобильный 2D-симулятор проектирования микропроцессоров (`CPU → GPU → TPU`) и управления собственным дата-центром (ЦОД) с энергосетью, охлаждением, асинхронными PvP-взломами и клановыми войнами.

Полный контекст для людей и AI-агентов: **[docs/CONTEXT.md](docs/CONTEXT.md)** · бриф агента: **[AGENTS.md](AGENTS.md)** · стандарты кода (**`.gd` / `.py` ≤ 400 строк**): **[docs/CODE_STYLE.md](docs/CODE_STYLE.md)** · геймдизайн: **[GDD/Chip Tycoon Simulator.md](GDD/Chip%20Tycoon%20Simulator.md)**.

## Стек (кратко)

* **Клиент (`client/`):** **Godot 4.8** (`GDScript 2.0`, рендерер `Forward Mobile`, портрет `1080×2400`, процедурная векторная графика `_draw()` + `StyleBoxFlat`).
* **Сервер (`server-side/`):** **Python 3.12+** + **FastAPI** + **Pydantic v2** + **SQLAlchemy 2.0 (`asyncpg`)** + **Alembic** + **PostgreSQL 16** + **Redis 7** (Docker Compose).
* **Протокол:** HTTPS REST/JSON + Gzip, идемпотентность по `request_id` (UUID v4), авторитарное время `server_utc`, архитектура **UI-First + Dual-Mode Gateway** (`LocalMockGateway` ↔ `HttpApiGateway`).

Версии, обоснования и отклонённые альтернативы: [docs/STACK.md](docs/STACK.md).  
Инструменты, скиллы и CI-релизы: [docs/TOOLING.md](docs/TOOLING.md) · [docs/SKILLS.md](docs/SKILLS.md) · [docs/CI_RELEASE.md](docs/CI_RELEASE.md).

## Структура монорепозитория

```text
Chip Tycoon Simulator/
├── GDD/                  # Канонический геймдизайн, технический GDD и UI-референсы
├── docs/                 # Живая инженерная документация: CONTEXT, ROADMAP, ADR, UI-спеки, User Stories
│   ├── adr/              # Architecture Decision Records (ADR-0001 .. ADR-0006)
│   ├── ui/               # Спецификации геометрии экранов 1080x2400 и компонентов
│   └── stories/          # Эпики 0–6 и карточки User Stories с журналом статусов
├── client/               # Мобильный клиент Godot 4.8 (GDScript)
│   ├── assets/           # Моноширинные шрифты TechMono, иконки, шейдеры, аудио
│   └── src/              # autoload, theme, domain, network (Dual-Mode Gateway), ui, tests
├── server-side/          # Авторитарный модульный монолит FastAPI + PostgreSQL + Redis
│   └── app/              # core, schemas (Pydantic v2), api/v1, services, db
└── .agents/              # Правила (.agents/rules/) и доменные скиллы (.agents/skills/)
```

## Быстрый старт

### 1. Клиент (Godot 4.8)
```powershell
# Открыть проект в редакторе Godot 4.8
godot --editor --path client

# Запустить игру (стартовый экран — Дата-центр ЦОД в AppShell)
godot --path client

# Прогнать автоматический headless smoke-тест
godot --headless --path client --import
godot --headless --path client res://src/tests/stage0_smoke_test.tscn
```

### 2. Сервер (Docker Compose / локальный FastAPI)
```powershell
cd server-side

# Запуск всего стека (api + postgres:16 + redis:7)
docker compose up --build -d

# Проверка healthcheck и синхронизации server_utc
Invoke-RestMethod http://127.0.0.1:8000/health
Invoke-RestMethod http://127.0.0.1:8000/api/v1/ping
```
Интерактивная OpenAPI-документация сервера доступна по адресу `http://127.0.0.1:8000/docs`.

## Релизная модель и версионирование

Проект строго следует **[Semantic Versioning 2.0.0](https://semver.org/lang/ru/)**:
* Ветка активной разработки `dev`: предрелизные сборки вида `0.Y.0-dev.N` (текущая: **`0.1.0-dev.1`**).
* Стабильные срезы этапов в `main`: `0.Y.0` → релиз `1.0.0`.
* История изменений ведётся в [CHANGELOG.md](CHANGELOG.md) в том же коммите, что и код.
