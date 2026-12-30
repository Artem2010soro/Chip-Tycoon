# US-101: Библиотека переиспользуемых виджетов UI-Kit

> **Эпик:** [Epic 1](epic-1-ui-kit-and-modals.md) | **Модули:** `client/src/ui/components/` | **Статус:** ✅ Completed

---

## 👤 Пользовательская История

- **Как** Разработчик UI,
- **Я хочу** иметь готовые стилизованные компоненты карточек статов, карточек апгрейдов, сегментированных вкладок, слайдеров, тумблеров и модальной рамки,
- **Чтобы** собирать модальные окна и все 6 экранов без копипасты `StyleBoxFlat` и укладываться в лимит `≤ 400` строк на экран.

---

## 📋 Реализованные файлы (`≤ 400` строк каждый)

- `client/src/ui/components/vector_icon.gd` (203 строки — добавлены иконки модальных окон: `SETTINGS_GEAR`, `CLOSE_X`, `EDIT_PEN`, `TROPHY`, `GLOBE`, `COPY`, `MUSIC`, `SFX`, `VIBRATION`, `BATTERY`, `BELL`, `SHIELD`, `MAIL`, `CHAT`)
- `client/src/ui/components/tech_panel.gd` (`TechPanel` с 4 уровнями поверхностей и опциональной шапкой)
- `client/src/ui/components/stat_mini_card.gd` (`StatMiniCard` для метрик Профиля и ЦОД)
- `client/src/ui/components/upgrade_card.gd` (`UpgradeCard`: `AVAILABLE`, `UNAFFORDABLE`, `EQUIP_READY`, `MAXED`)
- `client/src/ui/components/segmented_tabs.gd` (`SegmentedTabs` с неоновым активным пиллом и точками уведомлений)
- `client/src/ui/components/tech_slider.gd` (`TechSlider` с кастомным `_draw()` треком без холостого `_process()`)
- `client/src/ui/components/tech_toggle.gd` (`TechToggle` с `Tween` капсулой без холостого `_process()`)
- `client/src/ui/components/modal_frame.gd` (`ModalFrame` со скроллом, доп. кнопкой шапки и закреплённым футером)

---

## 🔄 Журнал статуса (Status Log)

| Дата | Агент | Статус | Заметки и проверка wire-up |
|---|---|---|---|
| 2026-12-30 | AI Agent | 📝 Planned | Подготовлено ТЗ для старта Этапа 1 |
| 2026-12-30 | AI Agent | 🏗️ In Progress | Начата реализация виджетов UI-Kit |
| 2026-12-30 | AI Agent | ✅ Completed | Все виджеты подключены в `ProfileModal`, `LeaderboardsModal`, `SettingsModal`, `ShopQuestsModal` и проверены в `stage1_smoke_test.tscn` (0 ошибок, 0 предупреждений) |

## ✅ Критерии Приёмки (DoD)

- [x] Все компоненты созданы (`≤ 203` строк каждый) и активно используются в модальных окнах `US-102`/`US-103`.
- [x] Ноль ошибок и предупреждений в Godot 4.8.
