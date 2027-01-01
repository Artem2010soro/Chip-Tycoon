class_name ClanCalculator
extends RefCounted
## Математика Кланов, Кланового ЦОД, долей дохода (<= 100%) и анти-абьюз защиты еженедельных сундуков Топ-3 (US-402).

const MAX_CLAN_MEMBERS := 20
const MAX_CLAN_MOUNTED_CHIPS := 6
const CLAN_DOLLARS_PER_POWER_MIN := 1550.0

const CHEST_REWARDS := {
	1: {"title": "ЗОЛОТОЙ СУНДУК #1", "money": 2500000000.0, "crystals": 500, "tech_points": 80},
	2: {"title": "СЕРЕБРЯНЫЙ СУНДУК #2", "money": 1400000000.0, "crystals": 300, "tech_points": 50},
	3: {"title": "БРОНЗОВЫЙ СУНДУК #3", "money": 800000000.0, "crystals": 180, "tech_points": 30},
}


static func can_manage_clan(role: String) -> bool:
	return role == "leader" or role == "coleader"


## Автоматическое бесплатное дублирование лучшего чипа игрока в пул Кланового ЦОД.
static func sync_player_best_chip(clan: Dictionary, player_nick: String, best_class: String, best_name: String, best_score: float) -> void:
	var pool: Array = clan.get("pool_chips", [])
	var updated := false
	for item in pool:
		if str(item.get("owner_nickname", "")) == player_nick:
			item["chip_class"] = best_class
			item["model_name"] = best_name
			item["compute_score"] = maxf(float(item.get("compute_score", 0.0)), best_score)
			updated = true
			break
	if not updated:
		pool.append({
			"owner_nickname": player_nick,
			"chip_class": best_class,
			"model_name": best_name,
			"compute_score": best_score,
			"mounted_in_clan_dc": pool.size() < MAX_CLAN_MOUNTED_CHIPS,
		})

	for m in clan.get("members", []):
		if str(m.get("nickname", "")) == player_nick:
			m["best_chip_class"] = best_class
			m["best_chip_name"] = best_name
			m["best_chip_score"] = maxf(float(m.get("best_chip_score", 0.0)), best_score)
	recalculate_clan_dc(clan)


## Пересчитывает силу Кланового ЦОД, пассивный доход клана и позицию в еженедельной войне.
static func recalculate_clan_dc(clan: Dictionary) -> void:
	var mounted_sum := 0.0
	var mounted_count := 0
	for chip in clan.get("pool_chips", []):
		if bool(chip.get("mounted_in_clan_dc", false)) and mounted_count < MAX_CLAN_MOUNTED_CHIPS:
			mounted_sum += float(chip.get("compute_score", 0.0))
			mounted_count += 1

	# Масштабируем клановый кластер (синергия стойки корпорации ×10.5)
	var total_power := roundf(maxf(38000.0, mounted_sum * 10.7))
	clan["clan_dc_power"] = total_power
	clan["clan_income_per_min"] = roundf(total_power * CLAN_DOLLARS_PER_POWER_MIN)

	var standings: Array = clan.get("war_standings", [])
	for row in standings:
		if bool(row.get("is_player_clan", false)):
			row["clan_tag"] = str(clan.get("clan_tag", row.get("clan_tag", "")))
			row["clan_name"] = str(clan.get("clan_name", row.get("clan_name", "")))
			row["war_score"] = total_power
	standings.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("war_score", 0.0)) > float(b.get("war_score", 0.0))
	)
	for i in range(standings.size()):
		var rnk := i + 1
		standings[i]["rank"] = rnk
		if bool(standings[i].get("is_player_clan", false)):
			clan["war_rank"] = rnk


## Возвращает пассивную долю дохода игрока ($/мин) от Кланового ЦОД (при сумме долей <= 100%).
static func player_clan_income_per_min(clan: Dictionary, player_id: String) -> float:
	if not bool(clan.get("in_clan", false)):
		return 0.0
	var total_pct := 0
	var my_pct := 0
	for m in clan.get("members", []):
		var pct := clampi(int(m.get("income_share_pct", 0)), 0, 100)
		total_pct += pct
		if str(m.get("player_id", "")) == player_id:
			my_pct = pct
	if total_pct > 100 or my_pct <= 0:
		return 0.0
	return roundf(float(clan.get("clan_income_per_min", 0.0)) * (float(my_pct) / 100.0))


## Проверка права на еженедельный сундук Топ-3 с анти-абьюз защитой от кика и лимитом 1 сундук в неделю.
static func evaluate_weekly_chest_claim(clan: Dictionary) -> Dictionary:
	if bool(clan.get("anti_abuse_chest_locked_this_week", false)):
		return {"ok": false, "code": "CHEST_WEEKLY_LIMIT", "message": "Анти-абьюз: клановый сундук уже получен на этой неделе (лимит 1/нед.)."}

	var pts := int(clan.get("personal_weekly_pts", 0))
	var min_pts := maxi(1, int(clan.get("min_weekly_pts_for_chest", 1000)))
	var qualified_latch := bool(clan.get("qualified_chest_despite_kick", false)) or (pts >= min_pts)
	if not qualified_latch:
		return {"ok": false, "code": "LOW_WEEKLY_CONTRIBUTION", "message": "Наберите минимальный недельный вклад (%d / %d) для сундука." % [pts, min_pts]}

	var rank := int(clan.get("qualified_war_rank", clan.get("war_rank", 4)))
	if bool(clan.get("in_clan", false)):
		rank = int(clan.get("war_rank", 4))
	if not CHEST_REWARDS.has(rank):
		return {"ok": false, "code": "NOT_IN_TOP3", "message": "Клан должен занять Топ-3 в еженедельной войне."}

	return {"ok": true, "reward": CHEST_REWARDS[rank].duplicate(true)}
