# US-002: Оболочка AppShell: TopHud, 6 вкладок BottomNavBar и ModalLayer

> **Эпик:** [Epic 0](epic-0-foundation-shell-api.md) | **Модули:** `client/src/ui/shell/`, `ui/components/`, `ui/screens/` | **Статус:** ✅ Completed

---

## 👤 Пользовательская История

- **Как** Игрок,
- **Я хочу** переключаться между 6 разделами игры одним нажатием в нижней панели, всегда видеть баланс и поток `$/МИН` сверху и открывать модальные окна без перезагрузок,
- **Чтобы** навигация на телефоне ощущалась мгновенной и не перекрывалась вырезами экрана (Safe Area).

---

## 📋 Реализованные файлы (`≤ 400` строк)

- `client/src/ui/shell/app_shell.tscn` и `app_shell.gd` (113 строк, Safe Area + менеджер 6 сцен, старт с `DATACENTER`)
- `client/src/ui/shell/top_hud.gd` (213 строк)
- `client/src/ui/shell/bottom_nav_bar.gd` (176 строк, 6 вкладок + точки уведомлений)
- `client/src/ui/shell/modal_layer.gd` (169 строк, затемнение фона + `Tween` анимация)
- `client/src/ui/components/vector_icon.gd` (149 строк, процедурный `_draw()` всех 11 иконок)
- `client/src/ui/components/screen_scaffold.gd` (195 строк) и 6 сцен в `client/src/ui/screens/*`

---

## 🔄 Журнал статуса (Status Log)

| Дата | Агент | Статус | Заметки и проверка wire-up |
|---|---|---|---|
| 2026-12-30 | AI Agent | ✅ Completed | В `stage0_smoke_test.gd` проверены старт на вкладке ЦОД, переключение всех 6 вкладок и открытие модального окна `profile` |

## ✅ Критерии Приёмки (DoD)

- [x] Все 6 экранов предзагружены в `ScreenContainer` и переключаются через `visible` без потери состояния.
- [x] Векторные иконки и цветные точки уведомлений отрисовываются без растровых артефактов.
