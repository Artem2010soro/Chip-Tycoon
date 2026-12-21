class_name ModuleDef
extends RefCounted
## ModuleDef — статические характеристики модуля чипа.
## Данные загружаются из resources/modules.json, чтобы клиент и сервер
## использовали одну и ту же таблицу баланса (data-driven).

# --- Идентификация ---
var id: String = ""
var display_name: String = ""
var short_name: String = ""

# --- Тип модуля (core, cache_l1, cache_l2, cache_l3, mem_ctrl, bus) ---
var type: String = ""

# --- Экономика ---
var cost: int = 0

# --- Базовые характеристики ---
var power: float = 0.0
var watt: float = 0.0
var heat: float = 0.0

# --- Правила соседства и размещения ---
var edge_bonus: float = 0.0
## adjacency_bonus: { "тип_соседа": { "power": x, "watt": y, "heat": z } }
## Бонус, который получает ЭТОТ модуль за каждого соседнего модуля указанного типа.
var adjacency_bonus: Dictionary = {}


static func from_dict(d: Dictionary) -> ModuleDef:
	var m := ModuleDef.new()
	m.id = str(d.get("id", ""))
	m.display_name = str(d.get("name", ""))
	m.short_name = str(d.get("short", ""))
	m.type = str(d.get("type", ""))
	m.cost = int(d.get("cost", 0))
	m.power = float(d.get("power", 0.0))
	m.watt = float(d.get("watt", 0.0))
	m.heat = float(d.get("heat", 0.0))
	m.edge_bonus = float(d.get("edge_bonus", 0.0))
	m.adjacency_bonus = d.get("adjacency_bonus", {})
	return m
