extends Node
## GameState — единственный источник истины на клиенте.
## Хранит профиль игрока, валюты, прогресс лаборатории, список чипов
## и конфигурацию дата-центра. Все изменения валидируются здесь.

const PlayerProfile = preload("res://scripts/models/player_profile.gd")

var profile: PlayerProfile

func _ready() -> void:
	profile = PlayerProfile.new()
	profile.set_defaults()
