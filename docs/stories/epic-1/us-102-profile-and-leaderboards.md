# US-102: Модальные окна Профиля и Таблиц лидеров

> **Эпик:** [Epic 1](epic-1-ui-kit-and-modals.md) | **Модули:** `client/src/ui/modals/`, `client/src/ui/shell/modal_layer.gd` | **Статус:** ✅ Completed

---

## 👤 Пользовательская История

- **Как** Игрок,
- **Я хочу** открыть из верхнего HUD карточку своего Профиля с 8 метриками прогресса, позицией в мире и перейти в глобальные Таблицы лидеров по 4 номинациям,
- **Чтобы** отслеживать свои рекорды чипов, мощности ЦОД, взломов и силы клана.

---

## 📋 Реализованные файлы (`≤ 400` строк каждый)

- `client/src/ui/modals/profile_modal.gd` (271 строка — карточка игрока, смена имени 1-я бесплатно / далее `50 💎`, сетка `4×2` из 8 `StatMiniCard`, мировые ранги и кнопки перехода в Настройки ⚙️, Кланы и Рейтинги 🌐)
- `client/src/ui/modals/leaderboards_modal.gd` (142 строки — `SegmentedTabs` по 4 рейтингам `best_chip`, `dc_power`, `hack_rating`, `clan_power` и закреплённый футер позиции игрока)
- `client/src/ui/shell/modal_layer.gd` (маршрутизация всех 4 модалок с возвратом `return_to: "profile"`)

---

## 🔄 Журнал статуса (Status Log)

| Дата | Агент | Статус | Заметки и проверка wire-up |
|---|---|---|---|
| 2026-12-30 | AI Agent | 📝 Planned | Подготовлено ТЗ для старта Этапа 1 |
| 2026-12-30 | AI Agent | 🏗️ In Progress | Вёрстка `ProfileModal` и `LeaderboardsModal` |
| 2026-12-30 | AI Agent | ✅ Completed | Проверено в `stage1_smoke_test.tscn`: бесплатная 1-я смена ника, платная 2-я за `50 💎`, загрузка всех 4 таблиц лидеров и зачёт дейлика `q_check_leaderboards` |

## ✅ Критерии Приёмки (DoD)

- [x] Клик по аватару в `TopHud` открывает `ProfileModal`, клик по «Рейтинги» переключает на `LeaderboardsModal` с возвратом обратно по `✕`.
- [x] Все операции идут через `GameState` → `BackendGateway` (`LocalMockGateway`).
