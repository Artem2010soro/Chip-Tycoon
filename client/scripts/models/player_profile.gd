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

# --- Контейнеры игровых объектов (заполняются в M2+) ---
var saved_blueprints: Dictionary = {}   # id -> ChipBlueprint
var installed_chips: Dictionary = {}    # slot -> chip_id

# --- Рынок (M3) ---
var market_listings: Dictionary = {}    # slot(int) -> MarketListing
var last_income_claim: float = 0.0      # unix-время последнего сбора дохода


func set_defaults() -> void:
	player_id = "local_player"
	nickname = "Инженер"
	money = 1000
	crystals = 0
	tech_points = 0
	unlocked_chip_types = ["CPU"]
	market_slots = 1
	rack_slots = 2
	saved_blueprints = {}
	installed_chips = {}
	market_listings = {}
	last_income_claim = Time.get_unix_time_from_system()
