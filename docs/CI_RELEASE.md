# Релизные каналы и сборка в GitHub Actions (CI / Release)

Документ описывает модель версионирования, ветвления и автоматической сборки **Chip Tycoon Simulator** в репозитории https://github.com/Artem2010soro/Chip-Tycoon.git.

---

## 1. Каналы релизов и схема версий (SemVer 2.0.0)

| Канал | Ветка / Триггер | Формат SemVer | Формат в `pyproject.toml` (PEP 440) | Назначение |
|---|---|---|---|---|
| **dev** | Ветка `dev`, теги `v0.Y.0-dev.N` | `0.1.0-dev.1`, `0.1.0-dev.2` | `0.1.0.dev1`, `0.1.0.dev2` | Промежуточные срезы этапов разработки, внутренние тесты UI и механик |
| **rc** | Теги `vX.Y.Z-rc.N` | `0.2.0-rc.1`, `1.0.0-rc.1` | `0.2.0rc1`, `1.0.0rc1` | Предрелизные кандидаты перед слиянием этапа в `main` или выкладкой в сторы |
| **stable** | Ветка `main`, теги `vX.Y.Z` | `0.1.0`, `0.2.0` … `1.0.0` | `0.1.0`, `0.2.0` … `1.0.0` | Завершённые стабильные этапы и публичные релизы Google Play / App Store |

### Четыре синхронизируемые точки версии
При каждом изменении версии обновляются **одновременно**:
1. `client/project.godot` → `config/version="0.1.0-dev.1"`
2. `server-side/app/core/config.py` → `app_version: str = "0.1.0-dev.1"`
3. `server-side/pyproject.toml` → `version = "0.1.0.dev1"` *(PEP 440 эквивалент для `setuptools`)*
4. `CHANGELOG.md` → заголовок `## [0.1.0-dev.1] - YYYY-MM-DD`

---

## 2. Целевой пайплайн GitHub Actions

```text
push / PR в dev или main
  ├──► job: verify-semver        (проверка синхронности версий и лимита ≤400 строк)
  ├──► job: client-headless-test (ubuntu-latest: godot 4.8 --import + smoke tests)
  └──► job: server-test-docker   (ubuntu-latest: pytest + сборка Dockerfile с postgres/redis)

git tag v*.*.*
  ├──► job: export-android       (ubuntu-latest: JDK 17 + Godot 4.8 -> .apk / .aab артефакт)
  ├──► job: export-windows       (ubuntu-latest: кросс-экспорт десктопного превью .zip)
  ├──► job: export-ios           (macos-latest: Xcode -> подписанный .ipa при наличии Apple Secrets)
  └──► job: publish-release      (прикрепление бинарных артефактов к GitHub Release + образ в GHCR)
```

---

## 3. Подготовка к мобильному экспорту в CI

1. **Файлы пресетов экспорта Godot 4:**
   * `client/export_presets.cfg` **хранится в Git** (содержит конфигурацию разрешений экрана, архитектур `arm64-v8a` и пакета приложения без секретных паролей).
   * `client/export_credentials.cfg` **игнорируется в `.gitignore`** — секреты подписи передаются только через GitHub Actions Secrets:
     * Android: `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEYALIAS_NAME`, `ANDROID_KEYALIAS_PASSWORD`.
     * iOS: `IOS_BUILD_CERTIFICATE_BASE64`, `IOS_P12_PASSWORD`, `IOS_PROVISION_PROFILE_BASE64`, `IOS_KEYCHAIN_PASSWORD`.
2. **Обязательный прогрев кэша классов на чистом раннере:**
   * Перед любым вызовом `--export-release` или тестовой сцены раннер обязан выполнить `godot --headless --path client --import`, так как каталог `client/.godot/` не хранится в репозитории.
3. **Чистота лицензий ассетов перед публичным релизом:**
   * Перед выкладкой сборок в открытый доступ и магазины приложений все шрифты в `client/assets/fonts/` должны иметь открытую коммерчески совместимую лицензию (SIL Open Font License 1.1: *JetBrains Mono* / *IBM Plex*).
