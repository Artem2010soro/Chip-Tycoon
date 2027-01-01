# US-403: Все 5 точек Rewarded Ads (мок-провайдер), визуальное применение косметических скинов и задания

> **Эпик:** [Epic 4](epic-4-pvp-clans-and-monetization.md) | **Модули:** `client/src/autoload/rewarded_ads_service.gd`, `client/src/ui/screens/datacenter/`, `client/src/ui/screens/chip_designer/` | **Статус:** ✅ Completed

---

## 👤 Пользовательская История

- **Как** Игрок,
- **Я хочу** использовать все 5 ненавязчивых точек рекламы за вознаграждение из GDD (`×2 AFK-доход`, буст `×2 профит`, `-15 мин` таймера Лаборатории, бесплатный реролл целей PvP и периодический спонтанный бонус на экране ЦОД), видеть реальное визуальное изменение корпуса чипа в Конструкторе и стоек в ЦОД от выбранных косметических скинов и выполнять ежедневные задания от всех активностей,
- **Чтобы** монетизационные и косметические механики работали целостно во всех экранах игры.

---

## 📋 ТЗ для AI-агента

- **Файлы (`≤ 400` строк каждый):**
  - `client/src/autoload/rewarded_ads_service.gd` (`57` строк) [NEW]
  - `client/src/ui/screens/datacenter/datacenter_screen.gd` (`224` строки) + `datacenter_mnemonic_view.gd` (`278` строк) [MODIFY]
  - `client/src/ui/screens/chip_designer/chip_grid_canvas.gd` (`211` строк) [MODIFY]
  - `client/src/ui/modals/{afk_income_modal,shop_quests_modal}.gd` и `ui/screens/{laboratory,pvp}/` [MODIFY]

---

## 🔄 Журнал статуса (Status Log)

| Дата | Агент | Статус | Заметки и проверка wire-up |
|---|---|---|---|
| 2027-01-01 | AI Agent | 🏗️ In Progress | Старт реализации `RewardedAdsService` (5 точек GDD), спонтанного бонуса ЦОД и визуализации скинов |
| 2027-01-01 | AI Agent | ✅ Completed | Проверены в `stage4_smoke_test.tscn` все 5 точек `RewardedAdsService.Placement` (`ads_watched_session == 5`), перезарядка спонтанного маячка ЦОД, экипировка и отрисовка скинов `skin_chip_obsidian` и `skin_rack_cryo` и получение наград дейликов `q_watch_ads` / `q_pvp_hacks`. |

## ✅ Критерии Приёмки (DoD)

- [x] Все 5 точек Rewarded Ads из GDD §9.2 подключены через единый провайдер `RewardedAdsService` + `BackendGateway`.
- [x] Экипировка косметических скинов чипов и стоек реально меняет отрисовку корпуса в `ChipGridCanvas` и стоек в `DatacenterMnemonicView`.
- [x] Ежедневные задания автоматически засчитывают прогресс от выпуска чипов, взломов PvP, просмотра рекламы и таблиц лидеров.
