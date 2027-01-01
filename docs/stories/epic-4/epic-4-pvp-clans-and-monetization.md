# Epic 4: Асинхронный PvP, Кланы, Задания и Rewarded Ads

> **Фаза:** Фаза 4 | **Приоритет:** P2 | **Статус:** ✅ Completed

Связанный раздел ROADMAP: [Фаза 4 в docs/ROADMAP.md](../../ROADMAP.md#фаза-4-epic-4-асинхронный-pvp-кланы-задания-и-rewarded-ads)

---

## 🎯 Цель Эпика
Замкнуть внешний мета-цикл игры: добычу Очков технологий в асинхронных PvP-взломах дата-центров с расходниками-эксплойтами, кооперативный Клановый ЦОД на 20 игроков с еженедельными войнами и защитой от абьюза наград Топ-3, а также все 5 точек Rewarded Ads и визуальное применение косметических скинов.

---

## 📋 Список Задач (User Stories)

| Код | Название задачи | Целевые модули | Статус | Файл задачи |
|---|---|---|---|---|
| **US-401** | Тактические PvP-взломы (матчмейкинг, 3 вектора, эксплойты, ELO) | `domain/calculators/pvp_calculator.gd`, `ui/screens/pvp/`, `server-side/` | ✅ Completed | [us-401-tactical-pvp-hacking.md](us-401-tactical-pvp-hacking.md) |
| **US-402** | Кланы, Клановый ЦОД, доли дохода $\le 100\%$ и анти-абьюз Топ-3 | `domain/calculators/clan_calculator.gd`, `ui/screens/clans/` | ✅ Completed | [us-402-clans-and-weekly-wars.md](us-402-clans-and-weekly-wars.md) |
| **US-403** | Все 5 точек Rewarded Ads, визуальное применение скинов и задания | `autoload/rewarded_ads_service.gd`, `ui/screens/{datacenter,chip_designer}/` | ✅ Completed | [us-403-monetization-skins-and-rewarded-ads.md](us-403-monetization-skins-and-rewarded-ads.md) |

---

## 🔍 Аудит кода (2027-01-01)

| Компонент | Факт проверки (Runtime Wire-Up & Parity) |
|---|---|
| `PvpCalculator` ↔ `pvp_simulator.py` (`US-401`) | 100% паритет расчёта 3 векторов, эксплойтов и формулы ELO (`test_pvp_parity.py` OK + покупка эксплойтов и выполнение дейлика `q_pvp_hacks`) |
| `ClanCalculator` (`US-402`) | Авто-дублирование лучшего чипа в пул, монтаж клановых стоек со сменой ранга войны, роли, пассивная доля дохода $\le 100\%$ и анти-абьюз сундуков Топ-3 (защита от кика + лимит 1 сундук/нед.) |
| `RewardedAdsService` + скины (`US-403`) | Все 5 точек GDD (`AFK_DOUBLE`, `PROFIT_BOOST_X2`, `LAB_SKIP_15M`, `PVP_FREE_REROLL`, `DC_SPONTANEOUS_BONUS`), отрисовка скинов `OBSIDIAN CARBON` и `CRYO NEON BLADE`, дейлики |
| Лимит размера и тесты | Все файлы `≤ 400` строк (максимум `390` строк); все 6 headless smoke-тестов (`stage0`..`stage4`) проходят с `ExitCode=0`, `0` ошибок |

---

## ✅ Критерии Готовности Эпика (Definition of Done)

- [x] `US-401` – `US-403` закрыты с реальным runtime wire-up во всех экранах и модальных окнах.
- [x] Все 5 рекламных точек, анти-абьюз сундуков Топ-3 и паритет PvP проверены в `stage4_smoke_test.tscn`.
- [x] Каждый `.gd` и `.py` файл соблюдает лимит `≤ 400` строк.
