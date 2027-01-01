# Релизные каналы, сборка APK в GitHub Actions и система самообновления (CI / Release)

Документ описывает модель версионирования, автоматической сборки `.apk` в GitHub Actions и внутриигрового самообновления **Chip Tycoon Simulator** из репозитория https://github.com/Artem2010soro/Chip-Tycoon.git.

---

## 1. Каналы релизов и схема версий (SemVer 2.0.0)

| Канал | Ветка / Триггер | Формат SemVer | Формат в `pyproject.toml` (PEP 440) | Указатель канала в GitHub Releases |
|---|---|---|---|---|
| **dev** | Ветка `dev`, теги `v0.Y.0-dev.N` / `vX.Y.Z-rc.N` | `0.1.0-dev.3`, `0.2.0-rc.1` | `0.1.0.dev3`, `0.2.0rc1` | `channel-dev` (`update-manifest.json`) |
| **stable** | Ветка `main`, теги `vX.Y.Z` | `0.1.0`, `0.2.0` … `1.0.0` | `0.1.0`, `0.2.0` … `1.0.0` | `channel-stable` (`update-manifest.json`) |

### Четыре синхронизируемые точки версии
При каждом изменении версии обновляются **одновременно**:
1. `client/project.godot` → `config/version="0.1.0-dev.3"` (+ `client/export_presets.cfg` → `version/name`)
2. `server-side/app/core/config.py` → `app_version: str = "0.1.0-dev.3"`
3. `server-side/pyproject.toml` → `version = "0.1.0.dev3"` *(PEP 440 эквивалент для `setuptools`)*
4. `CHANGELOG.md` → заголовок `## [0.1.0-dev.3] - YYYY-MM-DD`

---

## 2. Рабочий пайплайн `.github/workflows/build-release.yml`

```text
push в dev / main, тег v*.*.* или ручной workflow_dispatch
  ├──► JDK 17 + Godot 4.8 Headless + Export Templates (кэш actions/cache)
  ├──► Android SDK 36 (cmdline-tools;latest, platform-tools, build-tools;36.1.0, platforms;android-36)
  ├──► Постоянный ключ подписи APK (secrets.ANDROID_KEYSTORE_BASE64 или кэшируемый ci-persistent-dev.keystore)
  ├──► Server Pytest Gate (20/20) + Headless Smoke Tests: stage0..stage4, stage6 + live Uvicorn E2E (stage5 & stage6)
  ├──► Сборка подписанного ChipTycoon-v<VER>.apk (+ опционально Android AAB .aab; versionCode = 100 + GITHUB_RUN_NUMBER)
  ├──► Генерация update-manifest.json (version, version_code, channel, apk_url, apk_sha256, apk_size_bytes)
  ├──► Публикация APK + update-manifest.json в GitHub Release v<VER>
  └──► Обновление указателя канала channel-dev / channel-stable свежим update-manifest.json
```

### Совместимость цифровой подписи при обновлении поверх игры
Android разрешает установку новой версии поверх установленного пакета (`com.artem2010soro.chiptycoon`) только при совпадении сертификата подписи и `versionCode >= текущего`. В GitHub Actions ключ `ci-persistent-dev.keystore` сохраняется между запусками через `actions/cache` (либо берётся из `secrets.ANDROID_KEYSTORE_BASE64`), а `version/code` монотонно растёт как `100 + GITHUB_RUN_NUMBER`.

---

## 3. Архитектура внутриигрового самообновления с GitHub (`US-104`)

1. **Проверка без лимита 60 запросов/час:**
   * `UpdateService` сначала запрашивает `https://github.com/Artem2010soro/Chip-Tycoon/releases/download/channel-<dev|stable>/update-manifest.json` (раздаётся через GitHub CDN без жёсткого rate-limit `api.github.com` на мобильном CGNAT) и переключается на `/repos/.../releases` только в качестве резерва.
   * Сравнение версий выполняет `SemVer` строго по §11 SemVer 2.0.0 (`0.1.0-dev.2 < 0.1.0-dev.3 < 0.1.0-dev.10 < 0.1.0-rc.1 < 0.1.0`).
2. **Потоковая загрузка в системную директорию и проверка целостности:**
   * Новый `.apk` скачивается потоково (`HTTPRequest.download_file`) во внутреннюю системную директорию приложения `user://updates/<apk_name>.part` (на Android — приватный `Context.getFilesDir()/updates/`, не требующий `WRITE_EXTERNAL_STORAGE`).
   * После скачивания `UpdateCacheStore` сверяет точный размер в байтах и контрольную сумму `SHA-256` с `update-manifest.json` и атомарно переименовывает `.part` → `.apk` (битые файлы немедленно удаляются).
3. **Запуск пакетного установщика Android:**
   * `AndroidApkInstaller` проверяет `PackageManager.canRequestPackageInstalls()` (`android.permission.REQUEST_INSTALL_PACKAGES` прописан в `permissions/custom_permissions` файла `client/export_presets.cfg` и проверен через `aapt2 dump permissions`), при необходимости открывает системный экран `MANAGE_UNKNOWN_APP_SOURCES` и автоматически продолжает установку по возвращении фокуса в игру.
   * Файл из `user://updates/` передаётся системному установщику через встроенный в шаблон Godot 4.8 `androidx.core.content.FileProvider` (`com.artem2010soro.chiptycoon.fileprovider`, корень `filesRoot`) с флагом `FLAG_GRANT_READ_URI_PERMISSION`.
4. **Гарантированное автоудаление установщика:**
   * При каждом запуске игры и возврате фокуса (`NOTIFICATION_APPLICATION_FOCUS_IN`) `UpdateService.cleanup_installer_files()` проверяет `user://updates/` и автоматически удаляет установочные `.apk` уже установленной (или более старой) версии, прерванные `.part`-файлы и устаревшие кэши старше 24 часов, освобождая внутреннюю память устройства.
