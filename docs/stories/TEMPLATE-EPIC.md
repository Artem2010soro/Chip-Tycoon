# Epic X: [Название эпика]

> **Фаза:** Фаза X | **Приоритет:** P0 / P1 / P2 | **Статус:** 📝 Planned / 🏗️ In Progress / ✅ Completed

Связанный раздел ROADMAP: [Фаза X в docs/ROADMAP.md](../../ROADMAP.md)

---

## 🎯 Цель Эпика

[Краткое описание игровой и архитектурной цели эпика и ожидаемого наблюдаемого результата для игрока.]

---

## 📋 Список Задач (User Stories)

| Код | Название задачи | Целевые модули | Статус | Файл задачи |
|---|---|---|---|---|
| **US-X01** | Название задачи 1 | `client/src/...`, `server-side/app/...` | 📝 Planned | [us-x01-name.md](us-x01-name.md) |

---

## 🏗️ Архитектурные ограничения

- **Стек и утилиты:** `UiPalette`, `ThemeApplier`, `FontRegistry`, `NumberFormatter`, `BackendGateway`, `ApiResponse` ([docs/STACK.md](../../STACK.md)).
- **Лимит размера файлов:** каждый `.gd` и `.py` файл **≤ 400 строк** ([docs/CODE_STYLE.md](../../CODE_STYLE.md)).
- **Dual-Mode Gateway:** UI не меняет балансы напрямую; любые новые DTO синхронны между `LocalMockGateway` и `server-side/app/schemas/`.

---

## ✅ Критерии Готовности Эпика (Definition of Done)

- [ ] Все User Stories эпика переведены в `✅ Completed` по правилу **Runtime Wire-Up Gate** (`AGENTS.md`).
- [ ] Все затронутые файлы соблюдают лимит `≤ 400` строк.
- [ ] Smoke-тесты Godot проходят без ошибок и предупреждений; серверные тесты (`pytest`, если применимо) зелёные.
- [ ] Обновлены `CHANGELOG.md`, чекбоксы [docs/ROADMAP.md](../../ROADMAP.md) и профильная документация (`docs/`, `GDD/`).
