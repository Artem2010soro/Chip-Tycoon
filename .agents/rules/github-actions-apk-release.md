---
trigger: always_on
description: "Обязательная сборка проекта в GitHub Actions и автоматическая выгрузка готового .apk + update-manifest.json в GitHub Releases при каждом релизе."
---

# Сборка APK в GitHub Actions и публикация в GitHub Releases

При выпуске любой новой версии или релиза проекта (`dev`, `rc`, `stable`) агент **ОБЯЗАН** обеспечивать сборку и доставку Android `.apk` через **GitHub Actions → GitHub Releases**:

1. **Единый контур сборки (`.github/workflows/build-release.yml`):**
   - Сборка клиентского `.apk` выполняется автоматически в GitHub Actions (с прогоном всех актуальных headless smoke-тестов `res://src/tests/*_smoke_test.tscn` перед экспортом).
   - При добавлении новых smoke-тестов следующих этапов обязательно подключай их в шаг `Import Project & Run All Headless Smoke Tests` файла `.github/workflows/build-release.yml` (со строгим `get_tree().quit(0)` / `get_tree().quit(1)`).
2. **Обязательная выгрузка `.apk` и манифеста в GitHub Releases (с верификацией через `gh`):**
   - Каждый релиз обязан публиковать в **GitHub Releases** готовый подписанный `ChipTycoon-v<VER>.apk` и `update-manifest.json` (`version`, `version_code`, `channel`, `apk_url`, `apk_sha256`, `apk_size_bytes`), а также обновлять указатель канала `channel-dev` или `channel-stable` для внутриигровой системы самообновления (`UpdateService`).
   - Перед завершением любого релиза агент **ОБЯЗАН** проверить через `gh release view v<VER> -R Artem2010soro/Chip-Tycoon --json assets`, что файл `ChipTycoon-v<VER>.apk` реально имеет `state: "uploaded"` на странице релиза. Если облачный раннер GitHub Actions (`ubuntu-latest`) стоит в очереди (`queued`) или недоступен на аккаунте, агент обязан собрать подписанный `.apk` локально через Godot 4.8 Headless и немедленно выгрузить `ChipTycoon-v<VER>.apk` + `update-manifest.json` в `v<VER>` и `channel-<dev|stable>` через `gh release create` / `gh release upload --clobber`, чтобы ни один релиз не оставался без `.apk`.
   - Запрещено хранить бинарные `.apk` в Git-индексе репозитория (каталог `/builds/` и `*.apk` остаются в `.gitignore`) — артефакты доставляются через GitHub Releases.
3. **Совместимость обновлений поверх установленной игры:**
   - Не ломай совместимость подписи (`ci-persistent-dev.keystore` / `secrets.ANDROID_KEYSTORE_BASE64`), монотонный рост `version/code` и наличие `android.permission.REQUEST_INSTALL_PACKAGES` в `permissions/custom_permissions` (`client/export_presets.cfg`), чтобы игроки могли обновлять игру поверх установленной версии через `UpdateService` (`user://updates/` с последующим автоудалением установщика).
