extends Node
## EventBus — глобальная шина сигналов.
## Все межэкранные события публикуются здесь, чтобы UI-контроллеры
## не были связаны друг с другом напрямую.

# --- Экономика и валюты ---
signal money_changed(new_value: int)
signal crystals_changed(new_value: int)
signal tech_points_changed(new_value: int)

# --- Чипы и конструктор ---
signal chip_saved(blueprint_id: String)
signal chip_published(blueprint_id: String)
signal chip_installed(chip_id: String)

# --- Лаборатория ---
signal research_started(research_id: String)
signal research_completed(research_id: String)

# --- Дата-центр ---
signal datacenter_updated()
signal power_allocation_changed()

# --- PvP ---
signal battle_started(battle_id: String)
signal battle_finished(battle_id: String, victory: bool)

# --- Сеть / Backend ---
signal backend_mode_changed(mode: String)
