class_name ApiInterface
extends RefCounted
## Единый контракт взаимодействия клиента с сервером (Dual-Mode: LocalMockGateway / HttpApiGateway).


func check_health() -> Dictionary:
	push_error("ApiInterface.check_health() is not implemented")
	return {}


func fetch_bootstrap_state(_request: Dictionary) -> Dictionary:
	push_error("ApiInterface.fetch_bootstrap_state() is not implemented")
	return {}


func claim_idle_income(_request: Dictionary) -> Dictionary:
	push_error("ApiInterface.claim_idle_income() is not implemented")
	return {}


func claim_afk_income(_request: Dictionary) -> Dictionary:
	push_error("ApiInterface.claim_afk_income() is not implemented")
	return {}


func update_client_settings(_request: Dictionary) -> Dictionary:
	push_error("ApiInterface.update_client_settings() is not implemented")
	return {}


func rename_player(_request: Dictionary) -> Dictionary:
	push_error("ApiInterface.rename_player() is not implemented")
	return {}


func fetch_leaderboard(_request: Dictionary) -> Dictionary:
	push_error("ApiInterface.fetch_leaderboard() is not implemented")
	return {}


func claim_community_reward(_request: Dictionary) -> Dictionary:
	push_error("ApiInterface.claim_community_reward() is not implemented")
	return {}


func purchase_shop_offer(_request: Dictionary) -> Dictionary:
	push_error("ApiInterface.purchase_shop_offer() is not implemented")
	return {}


func equip_cosmetic(_request: Dictionary) -> Dictionary:
	push_error("ApiInterface.equip_cosmetic() is not implemented")
	return {}


func claim_daily_quest(_request: Dictionary) -> Dictionary:
	push_error("ApiInterface.claim_daily_quest() is not implemented")
	return {}


func update_dc_allocation(_request: Dictionary) -> Dictionary:
	push_error("ApiInterface.update_dc_allocation() is not implemented")
	return {}


func upgrade_dc_infra(_request: Dictionary) -> Dictionary:
	push_error("ApiInterface.upgrade_dc_infra() is not implemented")
	return {}


func mount_dc_chip(_request: Dictionary) -> Dictionary:
	push_error("ApiInterface.mount_dc_chip() is not implemented")
	return {}


func fabricate_chip(_request: Dictionary) -> Dictionary:
	push_error("ApiInterface.fabricate_chip() is not implemented")
	return {}


func start_lab_research(_request: Dictionary) -> Dictionary:
	push_error("ApiInterface.start_lab_research() is not implemented")
	return {}


func speedup_lab_research(_request: Dictionary) -> Dictionary:
	push_error("ApiInterface.speedup_lab_research() is not implemented")
	return {}


func unlock_lab_slot(_request: Dictionary) -> Dictionary:
	push_error("ApiInterface.unlock_lab_slot() is not implemented")
	return {}


func list_market_chip(_request: Dictionary) -> Dictionary:
	push_error("ApiInterface.list_market_chip() is not implemented")
	return {}


func unlist_market_slot(_request: Dictionary) -> Dictionary:
	push_error("ApiInterface.unlist_market_slot() is not implemented")
	return {}


func reroll_pvp_targets(_request: Dictionary) -> Dictionary:
	push_error("ApiInterface.reroll_pvp_targets() is not implemented")
	return {}


func execute_pvp_hack(_request: Dictionary) -> Dictionary:
	push_error("ApiInterface.execute_pvp_hack() is not implemented")
	return {}


func mutate_clan(_request: Dictionary) -> Dictionary:
	push_error("ApiInterface.mutate_clan() is not implemented")
	return {}


func buy_pvp_exploit(_request: Dictionary) -> Dictionary:
	push_error("ApiInterface.buy_pvp_exploit() is not implemented")
	return {}


func claim_spontaneous_ad_bonus(_request: Dictionary) -> Dictionary:
	push_error("ApiInterface.claim_spontaneous_ad_bonus() is not implemented")
	return {}


func verify_iap_receipt(_request: Dictionary) -> Dictionary:
	push_error("ApiInterface.verify_iap_receipt() is not implemented")
	return {}
