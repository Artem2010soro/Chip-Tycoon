---
trigger: glob
globs: "**/*.gd, **/*.py"
description: "Стандарты кода GDScript 2.0 и Python 3.12: жёсткий лимит <= 400 строк, типизация, границы UI <-> BackendGateway."
---

# Стандарты кода GDScript & Python (`docs/CODE_STYLE.md`)

1. **Жёсткий лимит размера файла (`≤ 400` строк):**
   - Каждый `.gd` и `.py` файл обязан быть **не длиннее 400 строк** (включая комментарии и тесты).
   - При приближении к лимиту немедленно разделяй экран/сервис на сфокусированные компоненты (`client/src/ui/components/`, `domain/calculators/`, `app/services/`). Не создавай безликие `utils.gd` / `helpers.py`.
2. **Чистые архитектурные границы:**
   - В `client/src/ui/` запрещено мутировать `GameState` напрямую — все изменения идут через `BackendGateway` и сигналы `EventBus`.
   - Доменные калькуляторы (`client/src/domain/calculators/`) не зависят от `Control`-нод, а их формулы чипов синхронны с `server-side/app/services/chip_validator.py`.
3. **Канонические утилиты и строгая типизация:**
   - В GDScript: явные типы параметров и возвратов, `:=`, `Array[T]`, `0` предупреждений компилятора; используй `UiPalette`, `ThemeApplier`, `FontRegistry`, `NumberFormatter`, `ApiEnvelope`.
   - В Python 3.12: полные type hints (`X | None`), Pydantic v2 (`ConfigDict(extra="forbid")` на входных запросах), конверт `ApiResponse[T]`, блокировка `SELECT ... FOR UPDATE` при изменении балансов.
