# US-003: Autoload-сервисы и двухрежимный шлюз BackendGateway

> **Эпик:** [Epic 0](epic-0-foundation-shell-api.md) | **Модули:** `client/src/autoload/`, `client/src/network/` | **Статус:** ✅ Completed

---

## 👤 Пользовательская История

- **Как** Архитектор клиента,
- **Я хочу**, чтобы UI общался с состоянием только через `BackendGateway` (`LocalMockGateway` / `HttpApiGateway`) с UUID `request_id` и серверным временем UTC,
- **Чтобы** исключить прямые мутации баланса из UI и обеспечить бесшовный переход на авторитарный сервер на Этапе 5.

---

## 📋 Реализованные файлы (`≤ 400` строк)

- `client/src/autoload/event_bus.gd`, `time_service.gd`, `audio_haptics.gd` (`Engine.max_fps = 30` в эко-режиме), `backend_gateway.gd`, `game_state.gd`
- `client/src/network/dto/api_envelope.gd` (генератор RFC 4122 UUID v4 `request_id` и конверт ответа)
- `client/src/network/api_interface.gd`, `local_mock_gateway.gd` (173 строки), `http_api_gateway.gd`
- `client/src/tests/stage0_smoke_test.gd` и `stage0_smoke_test.tscn`

---

## 🔄 Журнал статуса (Status Log)

| Дата | Агент | Статус | Заметки и проверка wire-up |
|---|---|---|---|
| 2026-12-30 | AI Agent | ✅ Completed | Проверена идемпотентность повторного вызова `claim_idle_income` с одним `request_id` и переключение `30/60 FPS` в `stage0_smoke_test.gd` |

## ✅ Критерии Приёмки (DoD)

- [x] `GameState` загружает профиль и начисляет доход исключительно через ответы `BackendGateway`.
- [x] Повторный запрос с тем же `request_id` в `LocalMockGateway` возвращает кэшированный ответ без двойного начисления.
