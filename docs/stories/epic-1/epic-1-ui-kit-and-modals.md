# Epic 1: UI-Kit и общие модальные окна (Профиль, Настройки, Лидерборды, Магазин)

> **Фаза:** Фаза 1 | **Приоритет:** P0 | **Статус:** ✅ Completed

Связанный раздел ROADMAP: [Фаза 1 в docs/ROADMAP.md](../../ROADMAP.md#фаза-1-epic-1-ui-kit-и-сервисные-модальные-окна)

---

## 🎯 Цель Эпика

Собрать переиспользуемую библиотеку UI-компонентов (`TechPanel`, `StatMiniCard`, `UpgradeCard`, `SegmentedTabs`, `TechSlider`, `TechToggle`, `ModalFrame`), заменить временную карточку `ModalLayer` на полноценные модальные экраны **Профиля**, **Настроек**, **Таблиц лидеров** и **Магазина/Заданий**, а также добавить серверные Pydantic-схемы `profile.py` и стабы роутеров.

---

## 📋 Список Задач (User Stories)

| Код | Название задачи | Целевые модули | Статус | Файл задачи |
|---|---|---|---|---|
| **US-101** | Библиотека переиспользуемых виджетов UI-Kit | `client/src/ui/components/` | ✅ Completed | [us-101-ui-kit-components.md](us-101-ui-kit-components.md) |
| **US-102** | Модальные окна Профиля и Таблиц лидеров | `client/src/ui/modals/`, `ui/shell/modal_layer.gd` | ✅ Completed | [us-102-profile-and-leaderboards.md](us-102-profile-and-leaderboards.md) |
| **US-103** | Модальные окна Настроек, Магазина и схемы `profile.py` | `client/src/ui/modals/`, `network/`, `server-side/app/` | ✅ Completed | [us-103-settings-shop-and-dto.md](us-103-settings-shop-and-dto.md) |
| **US-104** | Автосборка APK в GitHub Actions и самообновление с GitHub | `.github/workflows/`, `client/src/autoload/`, `network/`, `ui/modals/` | ✅ Completed | [us-104-github-apk-self-updater.md](us-104-github-apk-self-updater.md) |

---

## 🔍 Аудит кода (2026-12-30)

| Компонент | Факт проверки (Runtime Wire-Up) |
|---|---|
| UI-Kit (`client/src/ui/components/`) | Все 7 компонентов инстанцируются и работают внутри 4 модальных окон без фонового `_process()` |
| `ProfileModal` + `LeaderboardsModal` | Открываются из `TopHud` (аватар → Профиль → Рейтинги / Настройки с возвратом), работает смена ника (`0 💎` → `50 💎`) и загрузка всех 4 рейтингов |
| `SettingsModal` + `ShopQuestsModal` | Открываются из Профиля ⚙️ и капсулы баланса `TopHud`; покупка/смена скинов, бусты, бонус `+10 💎` и клейм дейликов обновляют `TopHud` через `EventBus` |
| FastAPI контракты | `schemas/profile.py` и роутеры `/api/v1/auth/guest`, `/api/v1/profile`, `/api/v1/leaderboards/{board_type}` зарегистрированы в `api/v1/router.py` |
| `UpdateService` + `UpdateModal` | Проверка `update-manifest.json` (`channel-dev` / `channel-stable`), загрузка в `user://updates/`, сверка `SHA-256`, мост `AndroidApkInstaller` (`FileProvider`) и автоочистка `.apk` после обновления |
| Размер файлов и чистота | Максимум `353` строки (`settings_modal.gd` ≤ 400); `STAGE1_SMOKE_TEST_PASSED` и `STAGE1_UPDATER_SMOKE_TEST_PASSED` с `0` ошибок и `0` предупреждений в Godot 4.8 |

---

## ✅ Критерии Готовности Эпика (Definition of Done)

- [x] `US-101` – `US-103` закрыты с реальным открытием всех 4 модальных окон из `TopHud` и переходов внутри них.
- [x] Все изменения настроек, смены имени и покупок проходят через `BackendGateway` (`LocalMockGateway`), а не прямую запись в `GameState`.
- [x] Каждый файл `.gd` и `.py` соблюдает лимит `≤ 400` строк.
- [x] Smoke-тест `stage1_smoke_test.tscn` проверяет инстанцирование компонентов и все сценарии модальных окон без ошибок.
