# Epic 2: Графический интерфейс всех 6 игровых разделов (UI-прототипы)

> **Фаза:** Фаза 2 | **Приоритет:** P1 | **Статус:** ✅ Completed

Связанный раздел ROADMAP: [Фаза 2 в docs/ROADMAP.md](../../ROADMAP.md#фаза-2-epic-2-графический-интерфейс-всех-6-игровых-разделов-ui-прототипы)

---

## 🎯 Цель Эпика
Заменить каркасные сцены Этапа 0 на полностью свёрстанные интерактивные экраны всех 6 разделов (**ЦОД**, **Конструктор чипов**, **Лаборатория**, **Рынок**, **PvP-взломы**, **Кланы**) с анимациями шин данных и кулеров на мок-данных, а также описать полный набор Pydantic-схем API в `server-side/app/schemas/` и стабов роутеров в `/docs`.

---

## 📋 Список Задач (User Stories)

| Код | Название задачи | Целевые модули | Статус | Файл задачи |
|---|---|---|---|---|
| **US-201** | Полный интерактивный UI экрана Дата-центра / ЦОД | `client/src/ui/screens/datacenter/` | ✅ Completed | [us-201-datacenter-screen.md](us-201-datacenter-screen.md) |
| **US-202** | Полный интерактивный UI экрана Конструктора чипов | `client/src/ui/screens/chip_designer/`, `domain/calculators/` | ✅ Completed | [us-202-chip-designer-screen.md](us-202-chip-designer-screen.md) |
| **US-203** | Полный интерактивный UI экранов Лаборатории и Рынка | `client/src/ui/screens/laboratory/`, `ui/screens/market/` | ✅ Completed | [us-203-laboratory-and-market-screens.md](us-203-laboratory-and-market-screens.md) |
| **US-204** | Полный UI экранов PvP, Кланов и схемы `app/schemas/*.py` | `client/src/ui/screens/{pvp,clans}/`, `server-side/app/` | ✅ Completed | [us-204-pvp-clans-and-api-schemas.md](us-204-pvp-clans-and-api-schemas.md) |

---

## 🔍 Аудит кода (2027-01-01)

| Компонент | Факт проверки (Runtime Wire-Up) |
|---|---|
| `DatacenterScreen` (`US-201`) | Телеметрия дохода/света, 3-колоночная мнемосхема `DatacenterMnemonicView` (импульсы шин, 8 вращающихся кулеров, PSU 2×4), `DatacenterAllocationCard` с КД и вкладки апгрейдов/монтажа через `BackendGateway` |
| `ChipDesignerScreen` (`US-202`) | Вкладки `CPU/GPU/TPU`, масштабируемая подложка `ChipGridCanvas` (`4×4..6×6`, `0` фонового `_process()`), линии бонусов соседства, режим «Тепловизор», палитра модулей и выпуск на Рынок / в ЦОД |
| `LaboratoryScreen` & `MarketScreen` (`US-203`) | 4 категории Лабы, `LabSlotCard` с UTC прогресс-баром, скипом за 💎/рекламу и открытием слота; баннер 14-дневного тренда Рынка и `MarketSlotCard` с векторным графиком 24ч устаревания |
| `PvpScreen` & `ClansScreen` (`US-204`) | 3 вектора боя, расходники-эксплойты, `PvpBattleBanner`, реролл целей и журнал защит; режимы «Без клана» (`ClanNoClanView`) и «В клане» (Клановый ЦОД, Состав 20 чел. и доли `%`, Война и сундуки Топ-3) |
| Серверные контракты `server-side/app/` | Схемы `chip.py`, `datacenter.py`, `laboratory.py`, `market.py`, `pvp.py`, `clan.py` и 6 роутеров зарегистрированы в `api/v1/router.py` (`AST & py_compile ExitCode=0`) |
| Лимит размера и тесты | Все файлы `≤ 400` строк (максимум `359` строк); все 4 headless smoke-теста (`stage0`, `stage1`, `stage1_updater`, `stage2`) проходят с `ExitCode=0`, `0` ошибок и `0` предупреждений |

---

## ✅ Критерии Готовности Эпика (Definition of Done)

- [x] `US-201` – `US-204` закрыты с реальным интерактивным переключением всех 6 экранов и мутациями через `BackendGateway`.
- [x] Фоновые анимации (`DatacenterMnemonicView`, `LaboratoryScreen`) работают только при `is_visible_in_tree()` и соблюдают бюджет 30 FPS Battery Saver.
- [x] Каждый `.gd` и `.py` файл соблюдает лимит `≤ 400` строк.
- [x] Все 4 smoke-теста Godot 4.8 проходят без ошибок и предупреждений и подключены в `.github/workflows/build-release.yml`.
