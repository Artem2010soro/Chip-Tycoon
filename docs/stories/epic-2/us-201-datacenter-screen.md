# US-201: Полный интерактивный UI экрана Дата-центра / ЦОД

> **Эпик:** [Epic 2](epic-2-six-game-screens.md) | **Модули:** `client/src/ui/screens/datacenter/`, `client/src/network/` | **Статус:** ✅ Completed

---

## 👤 Пользовательская История

- **Как** Инженер ЦОД,
- **Я хочу** видеть на стартовом экране живую мнемосхему серверного зала (телеметрию дохода и счетов за свет, синергию CPU и PSU, вертикальные стойки с импульсами шин данных, медный радиатор с вращающимися кулерами, панель распределения мощностей с КД и карточки апгрейдов),
- **Чтобы** управлять стойками, питанием, охлаждением, монтажом чипов и балансом `Фарм / Firewall / Атака` в едином хай-тек интерфейсе.

---

## 📋 ТЗ для AI-агента

- **Файлы (`≤ 400` строк каждый):**
  - `client/src/ui/screens/datacenter/datacenter_mnemonic_view.gd` (`270` строк) [NEW]
  - `client/src/ui/screens/datacenter/datacenter_allocation_card.gd` (`139` строк) [NEW]
  - `client/src/ui/screens/datacenter/datacenter_screen.gd` (`199` строк) [MODIFY]

---

## 🔄 Журнал статуса (Status Log)

| Дата | Агент | Статус | Заметки и проверка wire-up |
|---|---|---|---|
| 2027-01-01 | AI Agent | 🏗️ In Progress | Старт вёрстки и подключения экрана ЦОД (`US-201`) |
| 2027-01-01 | AI Agent | ✅ Completed | Проверен runtime wire-up в `stage2_smoke_test.tscn` (`AppShell` → `DatacenterScreen` → `GameState.upgrade_dc_infra`, `mount_dc_chip`, `update_dc_allocation` с проверкой КД): `STAGE2_SMOKE_TEST_PASSED`, `ExitCode=0`, `0` ошибок и `0` предупреждений в Godot 4.8. |

## ✅ Критерии Приёмки (DoD)

- [x] Все файлы `≤ 400` строк; анимация шин и кулеров работает только при видимом экране ЦОД и снижает частоту перерисовки в режиме 30 FPS (`battery_saver`).
- [x] Покупка апгрейдов стоек/PSU/охлаждения, монтаж чипов и смена пропорций `Фарм/Firewall/Атака` идут через `BackendGateway`.
- [x] Проверено в `stage2_smoke_test.tscn` с `0` ошибок и `0` предупреждений.
