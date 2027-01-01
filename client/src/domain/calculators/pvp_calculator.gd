class_name PvpCalculator
extends RefCounted
## Тактическая боевая математика PvP-взломов ЦОД (US-401): генератор целей, скрипты-эксплойты, 3 вектора и рейтинг ELO (100% паритет с pvp_simulator.py).

const ELO_K_FACTOR := 32.0
const EXPLOIT_UNIT_COST_MONEY := 120000000.0

const EXPLOIT_MODIFIERS := {
	"none": {"compute": 1.00, "network": 1.00, "defense": 1.00, "title": "БЕЗ СКРИПТА"},
	"exp_packet_flood": {"compute": 1.00, "network": 1.30, "defense": 0.85, "title": "PACKET FLOOD v3"},
	"exp_thermal_spike": {"compute": 1.30, "network": 0.85, "defense": 1.00, "title": "THERMAL SPIKE"},
	"exp_ice_shield": {"compute": 0.85, "network": 1.00, "defense": 1.30, "title": "CRYO FIREWALL"},
}

const ARCHETYPES := [
	{"nick": "CryoArchitect", "tag": "ZERO", "w_c": 0.29, "w_n": 0.28, "w_d": 0.43},
	{"nick": "TensorLord", "tag": "CORE", "w_c": 0.44, "w_n": 0.30, "w_d": 0.26},
	{"nick": "DarkFiberNode", "tag": "ROOT", "w_c": 0.28, "w_n": 0.44, "w_d": 0.28},
	{"nick": "WaferKing", "tag": "TSMC", "w_c": 0.35, "w_n": 0.33, "w_d": 0.32},
	{"nick": "VoltMaster", "tag": "GRID", "w_c": 0.38, "w_n": 0.27, "w_d": 0.35},
	{"nick": "IceWall", "tag": "APEX", "w_c": 0.26, "w_n": 0.31, "w_d": 0.43},
]


static func apply_exploit(vectors: Dictionary, exploit_id: String) -> Dictionary:
	var mod: Dictionary = EXPLOIT_MODIFIERS.get(exploit_id, EXPLOIT_MODIFIERS["none"])
	return {
		"compute": _round1(float(vectors.get("compute", 1000.0)) * float(mod["compute"])),
		"network": _round1(float(vectors.get("network", 1000.0)) * float(mod["network"])),
		"defense": _round1(float(vectors.get("defense", 1000.0)) * float(mod["defense"])),
	}


## Симуляция боя «камень-ножницы-бумага» (Вычисл. -> Защита, Сеть -> Вычисл., Защита -> Сеть) + ELO Арпада Эло.
static func resolve_hack(
	attacker_vectors: Dictionary,
	defender_vectors: Dictionary,
	attacker_elo: int,
	defender_elo: int,
	exploit_id: String,
	base_reward_money: float,
	base_reward_tp: int
) -> Dictionary:
	var atk := apply_exploit(attacker_vectors, exploit_id)
	var def_c := maxf(1.0, float(defender_vectors.get("compute", 1000.0)))
	var def_n := maxf(1.0, float(defender_vectors.get("network", 1000.0)))
	var def_d := maxf(1.0, float(defender_vectors.get("defense", 1000.0)))

	var r1 := float(atk["compute"]) / def_d
	var r2 := float(atk["network"]) / def_c
	var r3 := float(atk["defense"]) / def_n

	var wins := 0
	if r1 >= 1.0:
		wins += 1
	if r2 >= 1.0:
		wins += 1
	if r3 >= 1.0:
		wins += 1

	var norm_sum := minf(1.6, r1) + minf(1.6, r2) + minf(1.6, r3)
	var breach_pct := clampi(int(floor((norm_sum / 4.8) * 100.0 + 0.5)), 12, 99)
	var victory := (wins >= 2) or (wins == 1 and breach_pct >= 68)

	var expected := 1.0 / (1.0 + pow(10.0, float(defender_elo - attacker_elo) / 400.0))
	var actual := 1.0 if victory else 0.0
	var raw_elo := int(floor(ELO_K_FACTOR * (actual - expected) + 0.5))
	var elo_delta := maxi(6, raw_elo) if victory else mini(-6, raw_elo)

	var money_gain := base_reward_money if victory else 0.0
	var tp_gain := base_reward_tp if victory else 0
	var mod_cfg: Dictionary = EXPLOIT_MODIFIERS.get(exploit_id, EXPLOIT_MODIFIERS["none"])

	return {
		"victory": victory,
		"vectors_won": wins,
		"breach_score_pct": breach_pct,
		"elo_delta": elo_delta,
		"defender_elo_delta": -elo_delta,
		"money_delta": money_gain,
		"tech_points_delta": tp_gain,
		"exploit_used": str(mod_cfg["title"]),
		"modified_attacker": atk,
	}


static func generate_target_pool(player_elo: int, player_dc_power: float, seed_val: int) -> Array[Dictionary]:
	var base_pwr := maxf(4500.0, player_dc_power)
	var scales: Array[float] = [0.84, 0.96, 1.08, 1.20]
	var elo_offsets: Array[int] = [-38, -12, 19, 52]
	var targets: Array[Dictionary] = []

	for i in range(4):
		var arch_idx := posmod(seed_val + i * 2, ARCHETYPES.size())
		var arch: Dictionary = ARCHETYPES[arch_idx]
		var pwr := roundf(base_pwr * scales[i])
		var t_elo := maxi(800, player_elo + elo_offsets[i])
		var vc := roundf(pwr * float(arch["w_c"]))
		var vn := roundf(pwr * float(arch["w_n"]))
		var vd := roundf(pwr * float(arch["w_d"]))

		var exp_win := 1.0 / (1.0 + pow(10.0, float(t_elo - player_elo) / 400.0))
		var est_elo := maxi(6, int(floor(ELO_K_FACTOR * (1.0 - exp_win) + 0.5)))

		targets.append({
			"target_id": "tgt_%d_%d" % [i, posmod(seed_val, 10000)],
			"nickname": str(arch["nick"]),
			"clan_tag": str(arch["tag"]),
			"hack_rating": t_elo,
			"estimated_dc_power": pwr,
			"vectors": {"compute": vc, "network": vn, "defense": vd},
			"reward_money": roundf(180000000.0 + pwr * 16500.0),
			"reward_tech_points": 5 + i * 3,
			"reward_elo": est_elo,
		})
	return targets


static func _round1(val: float) -> float:
	return floor(val * 10.0 + 0.5) / 10.0
