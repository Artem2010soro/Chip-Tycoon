# US-001: Портретная конфигурация Godot 4.8, дизайн-система и NumberFormatter

> **Эпик:** [Epic 0](epic-0-foundation-shell-api.md) | **Модули:** `client/project.godot`, `client/src/theme/` | **Статус:** ✅ Completed

---

## 👤 Пользовательская История

- **Как** Игрок на смартфоне,
- **Я хочу** видеть контрастный тёмный хай-тек интерфейс с непрыгающими моноширинными цифрами валют, мощностей, частот и температур,
- **Чтобы** мгновенно считывать телеметрию чипов и дата-центра на портретном экране.

---

## 📋 Реализованные файлы (`≤ 400` строк)

- `client/project.godot` (`1080×2400`, `Forward Mobile`, `canvas_items` + `expand`, окно `450×1000` на ПК)
- `client/src/theme/ui_palette.gd` (`UiPalette`, 75 строк — избегает коллизии со встроенным `ColorPalette` Godot 4.4+)
- `client/src/theme/font_registry.gd` (`FontRegistry`, прямая загрузка `TechMono-Regular.ttf` / `TechMono-Bold.ttf`)
- `client/src/theme/ThemeApplier.gd` и `client/src/theme/HighTechTheme.tres`
- `client/src/theme/NumberFormatter.gd` (101 строка: `$9.66B`, `4.7 kW`, `3.07 GHz`, `9.58K`, `77°C`, `21м 42с`)

---

## 🔄 Журнал статуса (Status Log)

| Дата | Агент | Статус | Заметки и проверка wire-up |
|---|---|---|---|
| 2026-12-30 | AI Agent | ✅ Completed | Проверено запуском `stage0_smoke_test.tscn` и `app_shell.tscn` через `godot` MCP (0 ошибок, 0 предупреждений) |

## ✅ Критерии Приёмки (DoD)

- [x] `HighTechTheme.tres` и `FontRegistry` применяются глобально при старте клиента.
- [x] `NumberFormatter` вызывается из `TopHud`, `ScreenScaffold`, `ModalLayer` и проходит все эталонные проверки smoke-теста.
