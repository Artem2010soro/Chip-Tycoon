extends Node
## Синхронизация времени по UTC-меткам сервера (Autoload: TimeService).

var _server_offset_sec: int = 0


func sync_with_server_utc(server_utc: int) -> void:
	if server_utc <= 0:
		return
	var local_now := int(Time.get_unix_time_from_system())
	_server_offset_sec = server_utc - local_now


func now_utc() -> int:
	return int(Time.get_unix_time_from_system()) + _server_offset_sec


func remaining_seconds(target_end_utc: int) -> int:
	return maxi(0, target_end_utc - now_utc())
