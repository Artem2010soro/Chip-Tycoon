# Epic 3: Реализация Core-механик и игровой математики

> **Фаза:** Фаза 3 | **Приоритет:** P1 | **Статус:** ✅ Completed

Связанный раздел ROADMAP: [Фаза 3 в docs/ROADMAP.md](../../ROADMAP.md#фаза-3-epic-3-реализация-core-механик-и-игровой-математики)

---

## 🎯 Цель Эпика
Оживить экономический и инженерный цикл игры: расчёт соседства модулей, энергопотребления, тепловой карты и локального троттлинга чипа (с 100% паритетом между GDScript и Python `chip_validator.py`), 24-часовую кривую Рынка, симуляцию ЦОД с боттлнеком CPU, системным троттлингом, оплатой света, защитой от банкротства, AFK-доходом и прогрессией Лаборатории.

---

## 📋 Список Задач (User Stories)

| Код | Название задачи | Целевые модули | Статус | Файл задачи |
|---|---|---|---|---|
| **US-301** | `ChipCalculator` + `ThermalSolver` + паритет `chip_validator.py` | `client/src/domain/calculators/`, `server-side/app/services/` | ✅ Completed | [us-301-chip-and-thermal-math-parity.md](us-301-chip-and-thermal-math-parity.md) |
| **US-302** | Экономика Рынка и 24-часовая кривая устаревания (`MarketCurve`) | `client/src/domain/calculators/market_curve.gd`, `ui/screens/market/` | ✅ Completed | [us-302-market-curve-and-lifecycle.md](us-302-market-curve-and-lifecycle.md) |
| **US-303** | Симуляция ЦОД, боттлнеки, защита от банкротства и `AfkIncomeModal` | `client/src/domain/calculators/datacenter_calculator.gd`, `ui/modals/` | ✅ Completed | [us-303-datacenter-simulation-and-afk.md](us-303-datacenter-simulation-and-afk.md) |
| **US-304** | Дерево прогрессии Лаборатории и масштабирование бесконечных технологий | `client/src/domain/calculators/lab_progression_calc.gd`, `network/` | ✅ Completed | [us-304-laboratory-progression-tree.md](us-304-laboratory-progression-tree.md) |

---

## 🔍 Аудит кода (2027-01-01)

| Компонент | Факт проверки (Runtime Wire-Up & Parity) |
|---|---|
| `ChipCalculator` + `ThermalSolver` ↔ `chip_validator.py` | 100% совпадение чисел на 4 эталонных чертежах (`test_chip_parity.py` 5/5 OK + `stage3_smoke_test.tscn`) |
| `MarketCurve` (`US-302`) | Пик `100%` в `0..24ч`, экспоненциальный спад к базе `30%`, бонус 14-дневного тренда и живая отрисовка в `MarketSlotCard` |
| `DatacenterCalculator` + `AfkIncomeModal` (`US-303`) | Боттлнек `CPU → GPU/TPU`, системный троттлинг PSU/охлаждения, защита от банкротства и окно оффлайн-прибыли с `×2 за рекламу` |
| `LabProgressionCalc` (`US-304`) | Блокировка/открытие `TPU`, сеток `6×6`, слотов Рынка и лимитов ЦОД + рост цены/длительности бесконечных технологий |
| Лимит строк и чистота | Все файлы `≤ 400` строк (максимум `385` строк); все 5 headless smoke-тестов Godot 4.8 проходят с `ExitCode=0`, `0` ошибок |

---

## ✅ Критерии Готовности Эпика (Definition of Done)

- [x] `US-301` – `US-304` закрыты с runtime wire-up во всех экранах и `AfkIncomeModal`.
- [x] Parity-тесты подтверждают идентичность формул GDScript ↔ Python.
- [x] Все `.gd` и `.py` файлы `≤ 400` строк.
- [x] Все 5 smoke-тестов подключены в `.github/workflows/build-release.yml` и проходят с `0` ошибок.
