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
