# US-301: Инженерная математика чипов (`ChipCalculator` + `ThermalSolver`) и серверный паритет `chip_validator.py`

> **Эпик:** [Epic 3](epic-3-core-math-and-simulation.md) | **Модули:** `client/src/domain/calculators/`, `server-side/app/services/chip_validator.py` | **Статус:** ✅ Completed

---

## 👤 Пользовательская История

- **Как** Архитектор процессоров и Авторитарный сервер,
- **Я хочу**, чтобы расчёт характеристик кристалла (`CPU / GPU / TPU`), матрица бонусов соседства, штрафы изолированных ядер без шины данных, диффузия тепла по сетке и формула локального троттлинга при превышении TDP считались по единой детерминированной математике на клиенте (GDScript) и сервере (Python),
- **Чтобы** песочница Конструктора работала мгновенно оффлайн, а серверный `Chip Validator` пересчитывал чертёж с точным 100% математическим паритетом без доверия к цифрам клиента.

---

## 📋 ТЗ для AI-агента

- **Файлы (`≤ 400` строк каждый):**
  - `client/src/domain/calculators/chip_calculator.gd` (`179` строк) [NEW]
  - `client/src/domain/calculators/thermal_solver.gd` (`86` строк) [NEW]
  - `client/src/domain/calculators/chip_preview_calc.gd` (`11` строк) [MODIFY]
  - `server-side/app/services/chip_validator.py` (`243` строки) [NEW]
  - `server-side/app/api/v1/endpoints/chips.py` (`93` строки) [MODIFY]
  - `server-side/tests/test_chip_parity.py` + `client/src/tests/stage3_smoke_test.gd` [NEW]

---

## 🔄 Журнал статуса (Status Log)

| Дата | Агент | Статус | Заметки и проверка wire-up |
|---|---|---|---|
| 2027-01-01 | AI Agent | 🏗️ In Progress | Старт реализации `ChipCalculator`, `ThermalSolver` и зеркального `chip_validator.py` |
| 2027-01-01 | AI Agent | ✅ Completed | Проверен 100% паритет на 4 эталонных чертежах (`cpu_balanced`, `gpu_throttled`, `tpu_lab_boosted`, `isolated_no_bus`): `python -m unittest discover -s server-side/tests -p "test_chip_parity.py"` (`5/5 OK`) и `stage3_smoke_test.tscn` (`STAGE3_SMOKE_TEST_PASSED`, `0` ошибок). |

## ✅ Критерии Приёмки (DoD)

- [x] Все файлы `≤ 400` строк; реализованы бонусы соседства `Core ↔ L1/L2`, краевой бонус `Memory Controller`, штраф изоляции без `Bus` и расчёт модификаторов Лаборатории.
- [x] `ThermalSolver` считает поклеточную генерацию/рассеивание тепла и пропорциональный локальный троттлинг при `heat > tdp_limit`.
- [x] Parity-тест подтверждает идентичность результатов GDScript ↔ Python на наборе эталонных чертежей.
