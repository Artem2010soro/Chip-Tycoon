# US-503: Реализация всех 8 авторитарных сервисов из `technical GDD.md`

> **Эпик:** [Epic 5](epic-5-authoritative-backend.md) | **Модули:** `server-side/app/services/`, `server-side/app/api/v1/endpoints/` | **Статус:** ✅ Completed

---

## 👤 Пользовательская История (User Story)

- **Как** Игрок и оператор сервера,
- **Я хочу**, чтобы все 8 бизнес-сервисов (`Auth & Profile`, `Chip Validator`, `Laboratory & UTC Research`, `Data Center & Lazy Idle Economy`, `PvP Hacking` с `battle_id` TTL 15м, `Clan & Weekly War Worker` с анти-абьюзом Топ-3, `Leaderboards` в Redis `ZSET` и `Monetization & S2S Anti-Fraud`) пересчитывали экономику и бои строго на сервере по `server_utc`,
- **Чтобы** исключить читерство с подменой мощности чипов, времени устройства, наград PvP и покупок.

---

## 📋 ТЗ для AI-агента (Task Spec)

- **Целевые модули:** `server-side/app/services/`, `server-side/app/api/v1/endpoints/`
- **Файлы для создания / изменения (`≤ 400` строк каждый):**
  - `server-side/app/services/seed_factory.py` [NEW] — генератор начального состояния нового профиля игрока и дефолтных кланов/лидербордов (полный контрактный паритет с клиентом).
  - `server-side/app/services/datacenter_economy.py` [NEW] — ленивая экономика `(server_utc - last_claim_utc) * net_rate`, `MarketCurve` 24ч + тренд 14д, боттлнек `CPU → GPU/TPU`, троттлинг PSU/охлаждения, защита от банкротства и AFK-отчёт (`×2`).
  - `server-side/app/services/laboratory_service.py` [NEW] — очередь слотов Лаборатории по `server_utc`, формула масштабирования бесконечных технологий (`×1.26` цена, `×1.12` время), разблокировки `TPU` / сетки / слотов и ускорение за 💎 / S2S-рекламу.
  - `server-side/app/services/pvp_service.py` [NEW] — корзины матчмейкинга в Redis, создание и восстановление сессии боя `pvp:battle:{battle_id}` (TTL 15 минут при обрыве сети), валидация эксплойтов и расчёт ELO.
  - `server-side/app/services/clan_service.py` [NEW] — кланы до 20 чел., пул лучших чипов Кланового ЦОД, доли дохода ($\le 100\%$), еженедельный воркер подведения итогов войны и сундуки Топ-3 с анти-абьюз защитой от кика.
  - `server-side/app/services/leaderboard_service.py` [NEW] — синхронизация и чтение 4 рейтингов из Redis `Sorted Sets` (`lb:best_chip`, `lb:dc_power`, `lb:hack_rating`, `lb:clan_power`).
  - `server-side/app/services/monetization_service.py` [NEW] — магазин, косметические скины, ежедневные задания, верификация IAP-чеков Google/Apple и подписанных S2S-коллбэков рекламной сети.
  - `server-side/app/api/v1/endpoints/*.py` [MODIFY] + `economy.py` / `monetization.py` [NEW] — подключение всех эндпоинтов к боевым сервисам вместо стабов Этапа 2.
- **Команды проверки:**
  - `server-side/.venv/Scripts/python.exe -m pytest server-side/tests/ -v`

---

## 🔄 Журнал статуса и прогресса (Status Log)

| Дата | Автор / Агент | Статус | Заметки и проверка wire-up |
|---|---|---|---|
| 2027-01-01 | AI Agent | 🏗️ In Progress | Старт разработки и wire-up всех 8 серверных модулей к роутерам `/api/v1/*` |
| 2027-01-01 | AI Agent | ✅ Completed | Проверена работа всех 8 сервисов через `pytest server-side/tests/` (`16/16 PASSED`) и живые HTTP-вызовы Godot 4.8 → Uvicorn (`stage5_smoke_test.tscn`) |

---

## ✅ Критерии Приёмки (Acceptance Criteria / DoD)

- [x] Все 8 сервисов из `technical GDD.md` реализованы (каждый файл **≤ 400 строк**) и подключены к роутерам FastAPI.
- [x] Нулевое доверие к клиенту: сервер игнорирует `client_utc` в расчётах и сам пересчитывает статы чипов, доход ЦОД/Рынка, таймеры Лабы и исход PvP.
- [x] Поддержано восстановление активной сессии взлома `battle_id` из Redis (TTL 15 минут) и еженедельная выдача сундуков Топ-3 с анти-абьюз флагами.
- [x] Автотесты покрывают все 8 сервисов ($\ge 80\%$) и проходят без ошибок.
