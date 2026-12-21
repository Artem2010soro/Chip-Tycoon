class_name PlayerProfile
extends RefCounted
## PlayerProfile — модель профиля игрока.
## Является источником истины на клиенте (LOCAL_MOCK) и зеркалом
## серверного профиля в режиме REMOTE.

# --- Валюты ---
var money: int = 0
var crystals: int = 0
var tech_points: int = 0

# --- Показатели ---
var player_id: String = ""
var nickname: String = "Инженер"

# --- Прогресс ---
var unlocked_chip_types: Array[String] = ["CPU"]
var market_slots: int = 1
var rack_slots: int = 2
var grid_size: int = 4

# --- Лаборатория (M5) ---
var researched_ids: Array[String] = []        # завершённые конечные исследования
var endless_levels: Dictionary = {}            # research_id -> уровень бесконечного исследования
var active_research_id: String = ""            # текущее активное исследование ("" = нет)
var research_start_time: float = 0.0           # unix-время запуска исследования
var research_end_time: float = 0.0             # unix-время завершения исследования

# --- Контейнеры игровых объектов (заполняются в M2+) ---
var saved_blueprints: Dictionary = {}   # id -> ChipBlueprint
var installed_chips: Dictionary = {}    # slot -> chip_id

# --- Рынок (M3) ---
var market_listings: Dictionary = {}    # slot(int) -> MarketListing
var last_income_claim: float = 0.0      # unix-время последнего сбора дохода

# --- Дата-центр (M4) ---
var power_limit: float = 50.0           # лимит энергосети, Вт
var cooling_limit: float = 60.0         # лимит охлаждения, Вт
var power_level: int = 0                # уровень апгрейда энергосети
var cooling_level: int = 0              # уровень апгрейда охлаждения
var last_dc_claim: float = 0.0          # unix-время последнего сбора дохода ЦОД
var allocation_farm: int = 50           # % мощности в фарм
var allocation_defense: int = 30        # % мощности в защиту
var allocation_attack: int = 20         # % мощности в атаку
var last_allocation_change: float = 0.0 # unix-время последнего изменения распределения


func set_defaults() -> void:
	player_id = "local_player"
	nickname = "Инженер"
	money = 1000
	crystals = 0
	tech_points = 0
	unlocked_chip_types = ["CPU"]
	market_slots = 1
	rack_slots = 2
	grid_size = 4
	researched_ids = []
	endless_levels = {}
	active_research_id = ""
	research_start_time = 0.0
	research_end_time = 0.0
	saved_blueprints = {}
	installed_chips = {}
	market_listings = {}
	last_income_claim = Time.get_unix_time_from_system()
	power_limit = 50.0
	cooling_limit = 60.0
	power_level = 0
	cooling_level = 0
	last_dc_claim = Time.get_unix_time_from_system()
	allocation_farm = 50
	allocation_defense = 30
	allocation_attack = 20
	last_allocation_change = Time.get_unix_time_from_system()
