# US-601: Математическая балансировка прогрессии `CPU → GPU → TPU` и визуально-звуковая полировка

> **Эпик:** [Epic 6](epic-6-balance-polish-release.md) | **Модули:** `client/src/domain/calculators/`, `client/assets/shaders/`, `client/src/autoload/`, `client/src/ui/`, `server-side/app/services/` | **Статус:** ✅ Completed

---

## 👤 Пользовательская История (User Story)

- **Как** Игрок и Инженер ЦОД,
- **Я хочу** ощущать выверенную математическую прогрессию от стартовых `CPU 4×4 (14NM/7NM)` через мидгейм `GPU 5×5` (с боттлнеками шины/питания/охлаждения) к эндгейму `TPU 6×6..7×7 (3NM/2NM)` с бесконечными исследованиями, а также видеть GPU-шейдер тепловизора, плавные импульсы трафика ЦОД и слышать процедурный звуковой/тактильный отклик,
- **Чтобы** игровой цикл («game feel») и глубина экономики соответствовали коммерческому мобильному стандарту при 100% паритете клиента и сервера.

---

## 📋 ТЗ для AI-агента (Task Spec)

- **Целевые модули:** `client/src/domain/calculators/`, `client/assets/shaders/`, `client/src/autoload/`, `client/src/ui/screens/`, `server-side/app/services/`
- **Файлы для создания / изменения (`≤ 400` строк каждый):**
  - `client/src/domain/calculators/progression_balance_calc.gd` [NEW] — аналитика фазы прогрессии (`CPU → GPU → TPU`), расчёт окупаемости кристалла (ROI в минутах), ступеней техпроцесса (`7NM → 5NM → 3NM → 2NM`) и диагностика узкого места ЦОД.
  - `server-side/app/services/progression_balance.py` [NEW] — 100% серверное зеркало `ProgressionBalanceCalc`.
  - `client/src/domain/calculators/lab_progression_calc.gd` & `server-side/app/services/laboratory_service.py` [MODIFY] — синхронное продвижение техпроцесса `tech_node_label` (`7NM → 5NM → 3NM → 2NM`) при апгрейде подложки `tech_die_6x6` и открытии `tech_tpu_arch`.
  - `client/src/ui/screens/chip_designer/chip_designer_screen.gd` & `chip_grid_canvas.gd` [MODIFY] — снятие старого зажима `6×6` в пользу полного эндгейма `4×4..7×7`, вывод прогноза ROI чипа и подключение GPU-шейдера тепловизора.
  - `client/assets/shaders/thermal_vision.gdshader` [NEW] — мобильный шейдер ИК-тепловизора по предрассчитанной `ImageTexture` (`4×4..8×8`, билинейная фильтрация, изотермы, 0 динамических циклов в `fragment()`).
  - `client/src/ui/screens/datacenter/datacenter_mnemonic_view.gd` & `datacenter_screen.gd` [MODIFY] — кэширование `StyleBoxFlat` вне `_draw()`, двунаправленные неоновые импульсы трафика в `60 FPS`, упрощение фоновых частиц в режиме `30 FPS` Battery Saver и советник фазы прогрессии.
  - `client/src/autoload/synth_sound_bank.gd` [NEW] & `client/src/autoload/audio_haptics.gd` [MODIFY] — процедурный PCM-синтезатор UI SFX (`tap`, `upgrade`, `fabricate`, `victory`, `alert`) и фонового эмбиент-дрона с привязкой к слайдерам `music_volume` / `sfx_volume` и мобильной вибрации Haptics.
- **Шаги реализации:**
  1. Реализовать `ProgressionBalanceCalc` (GDScript) и `progression_balance.py` (Python), синхронизировать техпроцессы `7NM..2NM` и сетку `7×7`, подключить советник фазы/ROI в экраны Конструктора и ЦОД.
  2. Написать мобильный шейдер `thermal_vision.gdshader` с передачей температур через `ImageTexture` и оптимизировать мнемосхему ЦОД под `60 FPS` / `30 FPS`.
  3. Реализовать процедурный звуковой банк `SynthSoundBank` и расширить `AudioHaptics` реальным воспроизведением звука и тактильных паттернов по событиям `EventBus`.
- **Команды проверки:**
  - Сервер: `APP_ENV=test STORAGE_BACKEND=memory pytest server-side/tests -v`
  - Клиент: `godot --headless --path client res://src/tests/stage6_smoke_test.tscn`

---

## 🔄 Журнал статуса и прогресса (Status Log)

| Дата | Автор / Агент | Статус | Заметки и проверка wire-up |
|---|---|---|---|
| 2027-01-01 | AI Agent | 🏗️ In Progress | Карточка US-601 создана, начата калибровка прогрессии `CPU → GPU → TPU` и полировка шейдера/аудио |
| 2027-01-01 | AI Agent | ✅ Completed | Проверен runtime wire-up: `pytest server-side/tests` (`20/20 PASSED`), `stage6_smoke_test.tscn` (offline + live `uvicorn`, `Exit=0`, `0` ошибок/предупреждений) — паритет `14NM→2NM` и ROI, сетка `7×7`, GPU-шейдер `thermal_vision.gdshader` (`ImageTexture 7×7`), `SynthSoundBank` + `AudioHaptics` |

### 📝 Заметки по реализации
- Все математические формулы прогрессии зеркалируются 1-в-1 между `ProgressionBalanceCalc` (GDScript) и `progression_balance.py` (Python) с проверкой в `pytest` и `stage6_smoke_test.tscn`.
- В `AudioHaptics` для режима `--headless` (драйвер `Dummy`) отключена постановка потоков в очередь микшера при сохранении полного расчёта громкости и ротации голосов, что исключает `ObjectDB` утечки `AudioStreamPlaybackWAV` при мгновенном `quit(0)`.

---

## ✅ Критерии Приёмки (Acceptance Criteria / DoD)

- [x] Код реализован, все новые и изменённые `.gd` / `.py` файлы **≤ 400 строк**.
- [x] **Runtime wire-up:** советник прогрессии/ROI, сетка `7×7`, шейдер `thermal_vision.gdshader` и синтезатор `AudioHaptics` реально работают в `AppShell`, `ChipDesignerScreen`, `DatacenterScreen` и `SettingsModal`.
- [x] **Наблюдаемый эффект:** переключение «Тепловизор» включает GPU-шейдер с `ImageTexture`, апгрейды/выпуск чипов/бои вызывают звуковые и тактильные паттерны, а эндгейм открывает `7×7` и `2NM`.
- [x] UI не мутирует `GameState` в обход `BackendGateway`; контракты синхронизированы с `server-side/app/schemas/`.
- [x] Godot запускается с `0` ошибок и `0` предупреждений; тесты проходят ($\ge 80\%$ покрытия).
- [x] Обновлены `CHANGELOG.md`, `docs/ROADMAP.md` и реестр `docs/stories/README.md`.
