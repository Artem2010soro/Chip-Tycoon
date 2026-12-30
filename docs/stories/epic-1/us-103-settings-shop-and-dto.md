# US-103: Модальные окна Настроек, Магазина и схемы profile.py

> **Эпик:** [Epic 1](epic-1-ui-kit-and-modals.md) | **Модули:** `client/src/ui/modals/`, `client/src/network/`, `server-side/app/` | **Статус:** ✅ Completed

---

## 👤 Пользовательская История

- **Как** Игрок,
- **Я хочу** управлять звуком, вибрацией, экономией заряда 30 FPS, копировать свой `ID ИГРОКА`, а также открывать Магазин кристаллов/скинов и список ежедневных заданий,
- **Чтобы** комфортно настраивать игру под свой смартфон и получать бонусы прогрессии.

---

## 📋 Реализованные файлы (`≤ 400` строк каждый)

- `client/src/ui/modals/settings_modal.gd` (329 строк — `TechSlider` Музыка/Звук, `TechToggle` Вибрация/Экономия заряда `30 FPS`, блок Уведомлений + 3 подкатегории, бонус сообщества `+10 💎`, статус облака, `ID ИГРОКА` + `DisplayServer.clipboard_set`)
- `client/src/ui/modals/shop_quests_modal.gd` (201 строка — вкладки `ВАЛЮТА И БУСТЫ`, `СКИНЫ`, `ЗАДАНИЯ` с индикатором готовых наград)
- `client/src/network/mock_seed_data.gd` (300 строк), `local_mock_gateway.gd` (285 строк), `api_interface.gd`, `http_api_gateway.gd`
- `server-side/app/schemas/profile.py` (161 строка) и стабы роутеров `endpoints/auth.py`, `endpoints/profile.py`, `endpoints/leaderboards.py`, подключённые в `api/v1/router.py`

---

## 🔄 Журнал статуса (Status Log)

| Дата | Агент | Статус | Заметки и проверка wire-up |
|---|---|---|---|
| 2026-12-30 | AI Agent | 📝 Planned | Подготовлено ТЗ для старта Этапа 1 |
| 2026-12-30 | AI Agent | 🏗️ In Progress | Вёрстка Настроек, Магазина/Заданий и создание серверных схем `profile.py` |
| 2026-12-30 | AI Agent | ✅ Completed | Проверено в `stage1_smoke_test.tscn`: сохранение настроек, начисление `+10 💎` за сообщество, покупка/смена скина `skin_chip_obsidian`, клейм дейлика `+💎/+Ⓟ` |

## ✅ Критерии Приёмки (DoD)

- [x] Настройки сохраняются через `BackendGateway.update_settings(...)` и реально переключают `Engine.max_fps` (`30` / `60`).
- [x] Схемы FastAPI в `profile.py` и роутеры `/api/v1/auth/guest`, `/api/v1/profile`, `/api/v1/leaderboards/{board_type}` синхронны с `LocalMockGateway`.
