# US-204: Полный UI экранов PvP-взломов, Кланов и полный пакет Pydantic-схем API

> **Эпик:** [Epic 2](epic-2-six-game-screens.md) | **Модули:** `client/src/ui/screens/pvp/`, `client/src/ui/screens/clans/`, `server-side/app/schemas/`, `server-side/app/api/v1/endpoints/` | **Статус:** ✅ Completed

---

## 👤 Пользовательская История

- **Как** Игрок и Разработчик API,
- **Я хочу** иметь полный тактический интерфейс PvP-взломов (3 боевых параметра, список целей с рероллом, выбор эксплойта, визуализация пробоя Firewall и журнал защит), экран Кланов (режимы «Без клана» и «В клане»: Клановый ЦОД, Состав до 20 чел. с долями `%`, Клановая война и сундуки Топ-3) и полный пакет серверных Pydantic-схем и роутеров в FastAPI `/docs`,
- **Чтобы** все 6 разделов игры и контракты `BackendGateway ↔ FastAPI` были полностью свёрстаны и синхронизированы перед Этапом 3.

---

## 📋 ТЗ для AI-агента

- **Файлы (`≤ 400` строк каждый):**
  - `client/src/ui/screens/pvp/pvp_battle_banner.gd` (`86` строк) [NEW], `pvp_screen.gd` (`259` строк) [MODIFY]
  - `client/src/ui/screens/clans/clan_no_clan_view.gd` (`163` строки) [NEW], `clans_screen.gd` (`261` строка) [MODIFY]
  - `server-side/app/schemas/{chip,datacenter,laboratory,market,pvp,clan}.py` [NEW]
  - `server-side/app/api/v1/endpoints/{chips,datacenter,laboratory,market,pvp,clans}.py` + `router.py` [NEW / MODIFY]

---

## 🔄 Журнал статуса (Status Log)

| Дата | Агент | Статус | Заметки и проверка wire-up |
|---|---|---|---|
| 2027-01-01 | AI Agent | 🏗️ In Progress | Старт реализации экранов PvP, Кланов и полного пакета схем/роутеров FastAPI (`US-204`) |
| 2027-01-01 | AI Agent | ✅ Completed | Проверен runtime wire-up в `stage2_smoke_test.tscn` (`reroll_pvp_targets`, `execute_pvp_hack` с эксплойтом, `mutate_clan` смена доли `%`, выход в `ClanNoClanView` и повторное вступление в клан) + проверка `py_compile` и графа импортов всех 25 модулей `server-side/app/` (`0` ошибок). |

## ✅ Критерии Приёмки (DoD)

- [x] Все `.gd` и `.py` файлы `≤ 400` строк (максимум `359` строк).
- [x] Экраны PvP и Кланов (включая состояния «В клане» и «Без клана») интерактивны через `BackendGateway`.
- [x] Все 6 новых модулей Pydantic-схем и 6 роутеров подключены в `api_v1_router`, добавлен тест контрактов `server-side/tests/test_stage2_contracts.py`.
