@warning_ignore_start("unused_signal")
extends Node
## Глобальная шина событий UI и состояния (Autoload: EventBus).

enum TabId {
	MARKET = 0,
	CHIP_DESIGNER = 1,
	DATACENTER = 2,
	LABORATORY = 3,
	PVP = 4,
	CLANS = 5,
}

signal state_bootstrapped(state: Dictionary)
signal currencies_updated(currencies: Dictionary)
signal economy_updated(economy: Dictionary)
signal profile_updated(profile: Dictionary)
signal settings_updated(settings: Dictionary)
signal shop_updated(shop: Dictionary)
signal datacenter_updated(datacenter: Dictionary)
signal chip_designer_updated(designer: Dictionary, inventory: Array)
signal laboratory_updated(laboratory: Dictionary)
signal market_updated(market: Dictionary)
signal pvp_updated(pvp: Dictionary)
signal clan_updated(clan: Dictionary)

signal tab_requested(tab_id: int)
signal tab_changed(tab_id: int)
signal tab_badge_changed(tab_key: String, badge_color_key: String)

signal modal_requested(modal_id: String, payload: Dictionary)
signal modal_closed(modal_id: String)
signal power_saving_changed(enabled: bool)

signal update_state_changed(state_snapshot: Dictionary)
signal update_available(remote_info: Dictionary)
signal update_download_progress(downloaded_bytes: int, total_bytes: int, percent: float)
signal rewarded_ad_completed(placement_id: int, reward_data: Dictionary)
signal spontaneous_bonus_changed(is_ready: bool)
signal network_status_changed(mode_label: String, status: String, latency_ms: int)
