# US-602: Интеграция мобильных SDK, шрифты SIL OFL, финальный `client-perf-audit` и релизные пакеты (`.apk` / `.aab` / `.ipa`)

> **Эпик:** [Epic 6](epic-6-balance-polish-release.md) | **Модули:** `client/src/autoload/`, `client/src/network/`, `client/assets/fonts/`, `client/export_presets.cfg`, `.github/workflows/` | **Статус:** ✅ Completed

---

## 👤 Пользовательская История (User Story)

- **Как** Игрок на Android / iOS и Релиз-инженер,
- **Я хочу** иметь единый адаптер нативных мобильных SDK (AdMob / AppLovin MAX, Google Play Billing / Apple StoreKit с серверной верификацией чеков, локальные уведомления таймеров Лаборатории), юридически чистые открытые шрифты SIL OFL, проверенный бюджет `60 FPS / 30 FPS` + Gzip и экспорт релизных пакетов `.apk`, `.aab` и `.ipa`,
- **Чтобы** игра была полностью готова к коммерческой публикации и стабильно работала на мобильных устройствах без просадок FPS, лишнего расхода батареи и проблем с лицензиями шрифтов.

---

## 📋 ТЗ для AI-агента (Task Spec)

- **Целевые модули:** `client/src/autoload/`, `client/src/network/`, `client/assets/fonts/`, `client/src/ui/modals/`, `client/export_presets.cfg`, `.github/workflows/build-release.yml`, `docs/PERF_AUDIT.md`
- **Файлы для создания / изменения (`≤ 400` строк каждый):**
  - `client/assets/fonts/TechMono-Regular.ttf`, `TechMono-Bold.ttf`, `TechUI-Regular.ttf`, `TechUI-Bold.ttf`, `OFL.txt` [MODIFY / NEW] — замена временных системных шрифтов на открытые шрифты с поддержкой кириллицы под лицензией **SIL Open Font License 1.1** (*JetBrains Mono* + *IBM Plex Sans*).
  - `client/src/theme/font_registry.gd` [MODIFY] — поддержка моноширинной (`TechMono`) и интерфейсной (`TechUI`) гарнитур с кэшированием `FontFile`.
  - `client/src/autoload/mobile_sdk_bridge.gd` [NEW] — кроссплатформенный мост мобильных SDK:
    1. **Ads (`AdMob` / `AppLovin MAX`):** показ Rewarded Ads с graceful fallback в песочнице/десктопе.
    2. **Billing (`Google Play Billing` / `StoreKit`):** покупка SKU `iap_crystals_200`, `iap_crystals_600`, `iap_crystals_1500` с формированием подписанного чека и отправкой на серверную верификацию `/api/v1/monetization/verify-iap`.
    3. **Notifications (`LocalNotifications`):** автоматическое планирование и отмена локальных push-уведомлений по UTC-таймерам `laboratory.slots` с учётом тумблеров `notifications_enabled` и `notify_timers`.
  - `client/src/network/api_interface.gd`, `backend_gateway.gd`, `http_api_gateway.gd`, `local_mock_gateway.gd`, `local_mock_iap_ops.gd` [MODIFY / NEW] — сквозная поддержка `verify_iap_receipt` в обоих режимах шлюза без превышения 400 строк.
  - `client/src/ui/modals/shop_quests_modal.gd` & `settings_modal.gd` [MODIFY] — покупка пакетов Кристаллов через `MobileSdkBridge.purchase_iap(...)` и отображение статуса SDK / запланированных уведомлений Лаборатории.
  - `client/src/ui/shell/app_shell.gd`, `client/src/ui/modals/leaderboards_modal.gd` [MODIFY] — приостановка `_process()` скрытых вкладок `AppShell`, оконный рендер (windowing) длинных списков рейтинга и отчёт `docs/PERF_AUDIT.md`.
  - `client/export_presets.cfg` & `.github/workflows/build-release.yml` [MODIFY] — добавление пресетов `Android AAB` (`.aab`) и `iOS` (`.ipa`), подключение `stage6_smoke_test.tscn` в CI-гейт при полном сохранении совместимости самообновления `Android` `.apk`.
- **Шаги реализации:**
  1. Загрузить и подключить шрифты SIL OFL 1.1 (`JetBrains Mono` и `IBM Plex Sans`) + `OFL.txt`.
  2. Реализовать `MobileSdkBridge` и сквозной контракт `verify_iap_receipt` (`ShopQuestsModal` → `MobileSdkBridge` → `GameState` → `BackendGateway` → `/api/v1/monetization/verify-iap` / `LocalMockGateway`), подключить планировщик уведомлений таймеров Лабы и интеграцию с `RewardedAdsService`.
  3. Выполнить `client-perf-audit` (приостановка неактивных экранов, кэш `StyleBoxFlat`, оконный список Топ-100, замер Gzip), записать `docs/PERF_AUDIT.md`, настроить экспорт `.apk` / `.aab` / `.ipa` и `stage6_smoke_test.tscn`.
- **Команды проверки:**
  - Сервер: `APP_ENV=test STORAGE_BACKEND=memory pytest server-side/tests -v`
  - Клиент: прогон всех 8 smoke-сцен `stage0..stage6_smoke_test.tscn` через Godot 4.8 Headless + live `uvicorn`.

---

## 🔄 Журнал статуса и прогресса (Status Log)

| Дата | Автор / Агент | Статус | Заметки и проверка wire-up |
|---|---|---|---|
| 2027-01-01 | AI Agent | 🏗️ In Progress | Карточка US-602 создана, начата замена шрифтов на SIL OFL, интеграция `MobileSdkBridge` и аудит производительности |
| 2027-01-01 | AI Agent | ✅ Completed | Проверен runtime wire-up: `MobileSdkBridge` верифицировал IAP (`+200` / `+600 💎` + защита от replay 409) в `LocalMockGateway` и против живого `uvicorn` `/api/v1/monetization/verify-iap`; запланированы/отменены push-таймеры Лабы; шрифты SIL OFL 1.1 импортированы; отчёт `docs/PERF_AUDIT.md`, пресеты `.aab`/`.ipa` и все 8 smoke-сцен (`Exit=0`, `0` ошибок/предупреждений) зелены |

### 📝 Заметки по реализации
- Сохраняется 100% обратная совместимость пресета `Android` (`.apk` + `REQUEST_INSTALL_PACKAGES` + `ci-persistent-dev.keystore`) для работы `UpdateService`, добавлены пресеты `Android AAB` и `iOS`.
- Декомпозирован `LocalMockGateway` (`388 → 278` строк) за счёт выноса `LocalMockMonetizationOps` (`144` строки) для соблюдения инварианта `≤ 400` строк.

---

## ✅ Критерии Приёмки (Acceptance Criteria / DoD)

- [x] Код реализован, все новые и изменённые `.gd` / `.py` файлы **≤ 400 строк**.
- [x] **Runtime wire-up:** `MobileSdkBridge` подключён в Autoload и реально вызывается из `RewardedAdsService`, `ShopQuestsModal` (`verify-iap`), `Laboratory`/`SettingsModal` (таймеры уведомлений).
- [x] **Наблюдаемый эффект:** покупка IAP-пакетов кристаллов проходит серверную верификацию чека и защиту от повтора; старт исследования планирует локальное уведомление по `ends_utc`; все шрифты имеют лицензию SIL OFL 1.1.
- [x] Проведён и задокументирован `client-perf-audit` в `docs/PERF_AUDIT.md`; добавлены пресеты экспорта `.aab` и `.ipa`, `stage6_smoke_test.tscn` включён в `.github/workflows/build-release.yml`.
- [x] Godot запускается с `0` ошибок и `0` предупреждений; все `pytest` и 8 headless smoke-тестов проходят.
- [x] Обновлены `CHANGELOG.md`, `docs/ROADMAP.md` и реестр `docs/stories/README.md`.
