class_name MarketListing
extends RefCounted
## MarketListing — публикация сохранённого чертежа на рынке в одном торговом слоте.
## Хранит ссылку на чертёж (по id в saved_blueprints), время публикации и номер слота.

var slot: int = 0
var blueprint_id: String = ""
var published_at: float = 0.0


func age_hours(now: float) -> float:
	return maxf(0.0, (now - published_at) / 3600.0)


func to_dict() -> Dictionary:
	return {
		"slot": slot,
		"blueprint_id": blueprint_id,
		"published_at": published_at,
	}


static func from_dict(d: Dictionary) -> MarketListing:
	var l := MarketListing.new()
	l.slot = int(d.get("slot", 0))
	l.blueprint_id = str(d.get("blueprint_id", ""))
	l.published_at = float(d.get("published_at", 0.0))
	return l
