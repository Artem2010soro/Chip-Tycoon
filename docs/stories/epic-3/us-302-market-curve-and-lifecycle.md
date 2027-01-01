# US-302: Экономика Рынка, глобальный 14-дневный тренд и 24-часовая кривая устаревания (`MarketCurve`)

> **Эпик:** [Epic 3](epic-3-core-math-and-simulation.md) | **Модули:** `client/src/domain/calculators/market_curve.gd`, `client/src/ui/screens/market/`, `client/src/network/` | **Статус:** ✅ Completed

---

## 👤 Пользовательская История

- **Как** Игрок,
- **Я хочу**, чтобы выпущенные на Рынок чипы приносили максимальную выручку в первые 24 часа с учётом совпадения с 2-недельным Глобальным трендом и плавно снижали доходность по кривой устаревания до базового минимума,
- **Чтобы** регулярно разрабатывать новые архитектуры и обновлять модельный ряд в торговых слотах.

---

## 📋 ТЗ для AI-агента

- **Файлы (`≤ 400` строк каждый):**
  - `client/src/domain/calculators/market_curve.gd` (`86` строк) [NEW]
  - `client/src/ui/screens/market/market_slot_card.gd` (отрисовка реальной кривой `MarketCurve`) [MODIFY]
  - `client/src/network/local_mock_stage2_ops.gd` (динамический пересчёт выручки слотов по `now_utc - listed_at_utc`) [MODIFY]

---

## 🔄 Журнал статуса (Status Log)

| Дата | Агент | Статус | Заметки и проверка wire-up |
|---|---|---|---|
| 2027-01-01 | AI Agent | 🏗️ In Progress | Старт реализации `MarketCurve` и живого расчёта устаревания 24ч |
| 2027-01-01 | AI Agent | ✅ Completed | Проверен runtime wire-up в `MarketSlotCard` + `LocalMockStage2Ops.recompute_full_simulation` и автотест `stage3_smoke_test.tscn` (`0..24ч = 100%`, далее спад к `30%`, `STAGE3_SMOKE_TEST_PASSED`). |

## ✅ Критерии Приёмки (DoD)

- [x] `MarketCurve` держит `100%` спроса в интервале `0..24ч` и плавно снижает коэффициент удержания до базовых `30%` после 24 часов.
- [x] Мультипликатор Глобального тренда применяется по характеристикам и классу чипа, а доход Рынка входит в ленивый тик экономики.
