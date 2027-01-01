# US-401: Тактические PvP-взломы ЦОД (генератор корзин матчмейкинга, 3 вектора боя, эксплойты и ELO)

> **Эпик:** [Epic 4](epic-4-pvp-clans-and-monetization.md) | **Модули:** `client/src/domain/calculators/pvp_calculator.gd`, `client/src/ui/screens/pvp/`, `server-side/app/services/pvp_simulator.py` | **Статус:** ✅ Completed

---

## 👤 Пользовательская История

- **Как** Атакующий инженер ЦОД,
- **Я хочу** подбирать правдоподобные вражеские дата-центры по рейтингу ELO и мощности ЦОД, применять и докупать скрипты-эксплойты, проводить тактический бой «камень-ножницы-бумага» по 3 боевым параметрам с пересчётом рейтинга по формуле ELO, добычей Очков технологий (Ⓟ) и защитой ресурсов обороняющегося,
- **Чтобы** PvP-взломы замыкали цикл добычи Очков технологий для Лаборатории без грифинга валют защитника.

---

## 📋 ТЗ для AI-агента

- **Файлы (`≤ 400` строк каждый):**
  - `client/src/domain/calculators/pvp_calculator.gd` (`123` строки) [NEW]
  - `server-side/app/services/pvp_simulator.py` (`73` строки) [NEW]
  - `server-side/app/api/v1/endpoints/pvp.py` (`125` строк) [MODIFY]
  - `client/src/ui/screens/pvp/pvp_screen.gd` (`280` строк) [MODIFY]
  - `server-side/tests/test_pvp_parity.py` + `client/src/tests/stage4_smoke_test.gd` [NEW]

---

## 🔄 Журнал статуса (Status Log)

| Дата | Агент | Статус | Заметки и проверка wire-up |
|---|---|---|---|
| 2027-01-01 | AI Agent | 🏗️ In Progress | Старт реализации `PvpCalculator`, ELO-матчмейкинга и `pvp_simulator.py` |
| 2027-01-01 | AI Agent | ✅ Completed | Проверен 100% паритет расчёта 3 векторов, эксплойта `THERMAL SPIKE` и ELO (`K=32`) между GDScript и Python (`test_pvp_parity.py` OK + `stage4_smoke_test.tscn` `STAGE4_SMOKE_TEST_PASSED`, покупка эксплойта и выполнение дейлика `q_pvp_hacks`). |

## ✅ Критерии Приёмки (DoD)

- [x] Генератор целей подбирает 4 противника по корзине ELO и эффективной мощности ЦОД игрока.
- [x] Скрипты-эксплойты реально меняют векторы боя атакующего (`+30% / -15%`), а итог боя пересчитывает ELO по формуле Арпада Эло (`K=32`).
- [x] При обороне ЦОД защитник теряет только ELO (`money_delta = 0`, `tech_points_delta = 0`).
