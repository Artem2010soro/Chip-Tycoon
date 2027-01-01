# US-202: Полный интерактивный UI экрана Конструктора чипов

> **Эпик:** [Epic 2](epic-2-six-game-screens.md) | **Модули:** `client/src/ui/screens/chip_designer/`, `client/src/domain/calculators/` | **Статус:** ✅ Completed

---

## 👤 Пользовательская История

- **Как** Архитектор микропроцессоров,
- **Я хочу** выбирать класс кристалла (`CPU` / `GPU` / `TPU`), задавать имя модели, расставлять модули на масштабируемой сетке подложки (`4×4`–`6×6`), видеть связи бонусов соседства, переключать режим «Схема ↔ Тепловизор» и выпускать чип на Рынок или в ЦОД,
- **Чтобы** проектировать процессоры в локальной 60 FPS песочнице и отправлять готовые модели в экономику игры.

---

## 📋 ТЗ для AI-агента

- **Файлы (`≤ 400` строк каждый):**
  - `client/src/domain/calculators/chip_preview_calc.gd` (`134` строки) [NEW]
  - `client/src/ui/screens/chip_designer/chip_grid_canvas.gd` (`203` строки) [NEW]
  - `client/src/ui/screens/chip_designer/chip_designer_screen.gd` (`291` строка) [MODIFY]

---

## 🔄 Журнал статуса (Status Log)

| Дата | Агент | Статус | Заметки и проверка wire-up |
|---|---|---|---|
| 2027-01-01 | AI Agent | 🏗️ In Progress | Старт реализации экрана Конструктора чипов (`US-202`) |
| 2027-01-01 | AI Agent | ✅ Completed | Проверен runtime wire-up в `stage2_smoke_test.tscn` (`ChipDesignerScreen` → `ChipPreviewCalc` → `GameState.fabricate_chip("SMOKE-G9", "datacenter")` с последующим выводом чипа в слот Рынка): `STAGE2_SMOKE_TEST_PASSED`, `0` ошибок и `0` предупреждений. |

## ✅ Критерии Приёмки (DoD)

- [x] Все файлы `≤ 400` строк; перерисовка `ChipGridCanvas` вызывается только при изменении сетки/режима (`0` фонового `_process()`).
- [x] Выпуск чипа на Рынок и сборка чипа для склада ЦОД работают через `BackendGateway`.
- [x] Проверено в `stage2_smoke_test.tscn` с `0` ошибок и `0` предупреждений.
