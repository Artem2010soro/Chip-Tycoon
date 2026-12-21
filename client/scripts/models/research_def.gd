class_name ResearchDef
extends RefCounted
## ResearchDef — определение исследования (конечного или бесконечного).
## Загружается из resources/lab_config.json, чтобы клиент и сервер
## использовали одну и ту же таблицу баланса (data-driven).

# --- Идентификация ---
var id: String = ""
var name: String = ""
var desc: String = ""

# --- Стоимость запуска ---
var cost_money: int = 0
var cost_tech: int = 0

# --- Длительность (секунды) ---
var duration_seconds: float = 0.0

# --- Зависимости (id исследований) ---
var requires: Array[String] = []

# --- Рост стоимости/длительности для бесконечных ---
var cost_growth: float = 1.0
var duration_growth: float = 1.0

# --- Эффект после завершения ---
var effect: Dictionary = {}


static func from_dict(d: Dictionary) -> ResearchDef:
	var r := ResearchDef.new()
	r.id = str(d.get("id", ""))
	r.name = str(d.get("name", ""))
	r.desc = str(d.get("desc", ""))
	r.cost_money = int(d.get("cost_money", 0))
	r.cost_tech = int(d.get("cost_tech", 0))
	r.duration_seconds = float(d.get("duration_seconds", 0.0))
	r.cost_growth = float(d.get("cost_growth", 1.0))
	r.duration_growth = float(d.get("duration_growth", 1.0))
	r.requires = _str_array(d.get("requires", []))
	r.effect = d.get("effect", {})
	return r


static func _str_array(arr: Array) -> Array[String]:
	var out: Array[String] = []
	for item in arr:
		out.append(str(item))
	return out
