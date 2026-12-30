# US-104: Автосборка APK в GitHub Actions и внутриигровая система обновления с GitHub

> **Эпик:** [Epic 1](epic-1-ui-kit-and-modals.md) | **Модули:** `.github/workflows/`, `client/src/domain/calculators/`, `client/src/network/`, `client/src/autoload/`, `client/src/ui/modals/` | **Статус:** ✅ Completed

---

## 👤 Пользовательская История

- **Как** Игрок на Android,
- **Я хочу**, чтобы новые версии игры автоматически собирались в GitHub Actions, публиковались в GitHub Releases, скачивались самой игрой в её системную папку `user://updates/`, устанавливались через пакетный установщик Android и автоматически очищали скачанный `.apk` файл после установки,
- **Чтобы** обновлять игру в один клик напрямую с GitHub без ручного скачивания через браузер и засорения памяти телефона.

---

## 📋 ТЗ для AI-агента

- **Файлы создания / изменения (`≤ 400` строк каждый):**
  - `client/src/domain/calculators/semver.gd` (`SemVer` — полное сравнение версий и предрелизов по SemVer 2.0.0 §11) [NEW]
  - `client/src/network/github_release_parser.gd` (`GithubReleaseParser` — парсинг CDN `update-manifest.json` и фолбэка GitHub Releases API) [NEW]
  - `client/src/network/update_cache_store.gd` (`UpdateCacheStore` — системное хранилище `user://updates/`, проверка размера и `SHA-256`, учёт `pending_install.json` и автоочистка `.apk`/`.part`) [NEW]
  - `client/src/network/android_apk_installer.gd` (`AndroidApkInstaller` — мост `JavaClassWrapper` + `AndroidRuntime` + встроенный `FileProvider` `filesRoot` + `REQUEST_INSTALL_PACKAGES`) [NEW]
  - `client/src/autoload/update_service.gd` (`UpdateService` — проверка каналов `dev`/`stable`, потоковая загрузка, установка и автоудаление установщика) [NEW]
  - `client/src/ui/modals/update_modal.gd` (`UpdateModal` — выбор канала `dev`/`stable`, прогресс-бар скачивания, установка и очистка кэша установщика) [NEW]
  - `client/src/ui/shell/modal_layer.gd`, `top_hud.gd`, `ui/modals/settings_modal.gd`, `autoload/event_bus.gd`, `project.godot`, `export_presets.cfg` [MODIFY]
  - `.github/workflows/build-release.yml` (сборка подписанного `.apk`, генерация `update-manifest.json` с `SHA-256`, публикация в GitHub Release и канал `channel-dev`/`channel-stable`) [MODIFY]
  - `client/src/tests/stage1_updater_smoke_test.gd` и `.tscn` [NEW]

---

## 🔄 Журнал статуса (Status Log)

| Дата | Агент | Статус | Заметки и проверка wire-up |
|---|---|---|---|
| 2026-12-30 | AI Agent | 🏗️ In Progress | Старт реализации системы автообновления APK с GitHub и обновления CI-пайплайна |
| 2026-12-30 | AI Agent | ✅ Completed | Проверен runtime wire-up (`TopHud` пилл `⬆ vX.Y.Z` + `SettingsModal` → `ModalLayer("update")` → `UpdateModal` → `UpdateService` → `UpdateCacheStore` + `AndroidApkInstaller`). В Godot 4.8 прошли все 3 сцены (`stage0_smoke_test.tscn`, `stage1_smoke_test.tscn`, `stage1_updater_smoke_test.tscn`) с `STAGE1_UPDATER_SMOKE_TEST_PASSED`, `ExitCode=0`, `0` ошибок и `0` предупреждений; максимум строк по проекту `353 ≤ 400`. |

## ✅ Критерии Приёмки (DoD)

- [x] `SemVer` корректно сравнивает `0.1.0-dev.2 < 0.1.0-dev.3 < 0.1.0-dev.10 < 0.1.0-rc.1 < 0.1.0`.
- [x] Скачивание `.apk` идёт потоково в системную директорию `user://updates/` с проверкой размера и `SHA-256`.
- [x] На Android `AndroidApkInstaller` проверяет `canRequestPackageInstalls()` и передаёт `content://<pkg>.fileprovider/...` в системный установщик пакетов с `FLAG_GRANT_READ_URI_PERMISSION`.
- [x] Скачанный `.apk` и временные `.part` файлы автоматически удаляются при старте уже обновлённой версии (а также при отмене/очистке/перед новой загрузкой).
- [x] Все файлы `≤ 400` строк; smoke-тест `stage1_updater_smoke_test.tscn` проходит в Godot 4.8 с `0` ошибок и `0` предупреждений.
