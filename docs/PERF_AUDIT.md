# Отчёт аудита мобильной производительности (`client-perf-audit`, Этап 6)

> **Дата аудита:** `2027-01-01`  
> **Целевой профиль:** Смартфоны `1080×2400` Portrait, рендерер `Forward Mobile`, `60 FPS` (`≤ 16.6 мс`) / `30 FPS` Battery Saver (`≤ 33.3 мс`), мобильные сети `3G/4G/LTE` (`HTTPS REST/JSON + Gzip`).

---

## 1. Сводка узких мест и выполненных оптимизаций по приоритетам

| Приоритет | Контур | Обнаруженное узкое место | Статус и выполненное решение |
|---|---|---|---|
| **High** | **GPU / Память (`_draw()`)** | Постоянная аллокация новых объектов `StyleBoxFlat` через `ThemeApplier.make_panel(...)` внутри цикла `_draw()` на 60 FPS в мнемосхеме ЦОД и сетке Конструктора чипов. | ✅ **Исправлено:** все 15 стилей `StyleBoxFlat` предкэшированы один раз в `_init()` в [datacenter_mnemonic_view.gd](file:///d:/programming%20projects/Chip%20Tycoon%20Simulator/client/src/ui/screens/datacenter/datacenter_mnemonic_view.gd) и [chip_grid_canvas.gd](file:///d:/programming%20projects/Chip%20Tycoon%20Simulator/client/src/ui/screens/chip_designer/chip_grid_canvas.gd) (`0` аллокаций на кадр). |
| **High** | **CPU / Скрытые вкладки** | Все 6 предзагруженных экранов в `AppShell` оставались в `PROCESS_MODE_INHERIT` даже при `visible == false`, вызывая холостые проверки `_process(delta)` на неактивных вкладках. | ✅ **Исправлено:** в [app_shell.gd](file:///d:/programming%20projects/Chip%20Tycoon%20Simulator/client/src/ui/shell/app_shell.gd) неактивным экранам выставляется `Node.PROCESS_MODE_DISABLED` (`0.00 мс` CPU на 5 скрытых вкладках). |
| **Medium** | **GPU / Шейдер тепловизора** | Режим «Тепловизор» рисовался плоскими прямоугольниками CPU без аппаратной билинейной интерполяции градиента температур по кристаллу. | ✅ **Исправлено:** добавлен мобильный шейдер [thermal_vision.gdshader](file:///d:/programming%20projects/Chip%20Tycoon%20Simulator/client/assets/shaders/thermal_vision.gdshader) (`0` циклов в `fragment()`), читающий крошечную текстуру `ImageTexture` (`4×4..7×7` `FORMAT_RGBA8`, `filter_linear`), которая пересобирается **только** при изменении модулей. |
| **Medium** | **UI Hierarchy / Длинные списки** | `LeaderboardsModal` пересоздавал все строки рейтинга через `queue_free()` / `new()`, а `PvpScreen` рендерил неограниченный журнал обороны. | ✅ **Исправлено:** в [leaderboards_modal.gd](file:///d:/programming%20projects/Chip%20Tycoon%20Simulator/client/src/ui/modals/leaderboards_modal.gd) внедрён фиксированный пул `PAGE_WINDOW_SIZE = 15` переиспользуемых строк с пагинацией для Топ-100; журнал обороны в [pvp_screen.gd](file:///d:/programming%20projects/Chip%20Tycoon%20Simulator/client/src/ui/screens/pvp/pvp_screen.gd) ограничен окном из 12 записей. |
| **Low** | **CPU / Фоновые таймеры и Батарея** | `RewardedAdsService._process()` тикал на 60 FPS даже при готовом бонусе (`spontaneous_bonus_ready == true`), а фоновый эмбиент и микро-частицы ЦОД не отключались в режиме `30 FPS`. | ✅ **Исправлено:** [rewarded_ads_service.gd](file:///d:/programming%20projects/Chip%20Tycoon%20Simulator/client/src/autoload/rewarded_ads_service.gd) вызывает `set_process(false)` вне кулдауна; `AudioHaptics.set_battery_saver(true)` ограничивает `Engine.max_fps = 30`, останавливает фоновый эмбиент-дрон и отключает второстепенные частицы шин/радиатора в [datacenter_mnemonic_view.gd](file:///d:/programming%20projects/Chip%20Tycoon%20Simulator/client/src/ui/screens/datacenter/datacenter_mnemonic_view.gd). |
| **Low** | **Размер APK / Шрифты** | Временные шрифты занимали `2.75 МБ` и не имели открытой лицензии SIL OFL. | ✅ **Исправлено:** установлены *JetBrains Mono* и *IBM Plex Sans* (`SIL OFL 1.1`), суммарный вес уменьшен до `0.96 МБ` (`-65.1%`). |

---

## 2. Замеры сетевого бюджета и Gzip-сжатия (`server-side/` ↔ `HttpApiGateway`)

Проверка выполнена на боевом ASGI-контуре `app.main:app` (`GZipMiddleware(minimum_size=512)`) с заголовком клиента `Accept-Encoding: gzip` ([http_json_client.gd](file:///d:/programming%20projects/Chip%20Tycoon%20Simulator/client/src/network/http_json_client.gd)):

| Эндпоинт API | Частота вызова | Raw JSON | Gzip Payload | Экономия трафика | Блокировка UI |
|---|---|---|---|---|---|
| `POST /api/v1/economy/bootstrap` | 1 раз при входе / реконнекте | `21 162 B` (`20.7 KB`) | **`6 387 B` (`6.24 KB`)** | **`-69.8%`** | При старте |
| `POST /api/v1/economy/claim-idle` | Раз в `10 сек` (ленивый чекпоинт) | `11 217 B` (`10.95 KB`) | **`3 442 B` (`3.36 KB`)** | **`-69.3%`** | `0 мс` (фоновый `Thread` в `GameState`) |
| Перестановка модулей в Конструкторе чипов и `Схема ↔ Тепловизор` | Неограниченно (каждый тап/свайп) | `0 B` | **`0 B`** | **`100% локально`** | `0 мс` (`ChipCalculator` + `ThermalSolver`) |

Средний расход мобильного трафика в активной сессии составляет **~`20 KB/мин` (`~1.2 MB/час`)**, что укладывается в жёсткий бюджет мобильных сетей с высокой задержкой и пакетными потерями.
