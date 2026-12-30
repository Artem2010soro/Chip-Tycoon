class_name NumberFormatter
extends RefCounted
## Форматирование валют, мощностей, частот, температур и таймеров для моноширинного UI.

const SUFFIXES: Array[String] = ["", "K", "M", "B", "T", "Qa", "Qi", "Sx"]


## Форматирует денежную сумму: $9.66B, $22.4M, $1.52K, $83M, $890M, $450.
static func format_money(amount: float, show_sign: bool = false) -> String:
	var sign_prefix := ""
	if amount < 0.0:
		sign_prefix = "-"
	elif show_sign and amount > 0.0:
		sign_prefix = "+"
	return "%s$%s" % [sign_prefix, format_compact(absf(amount))]


## Форматирует большие числа компактно: 9.58K, 22.4M, 9.66B, 1.40T.
static func format_compact(value: float, forced_decimals: int = -1) -> String:
	var abs_val := absf(value)
	var sign_str := "-" if value < 0.0 else ""
	if abs_val < 1000.0:
		if forced_decimals >= 0:
			return sign_str + String.num(abs_val, forced_decimals)
		if is_equal_approx(abs_val, roundf(abs_val)):
			return "%s%d" % [sign_str, int(roundf(abs_val))]
		return "%s%.1f" % [sign_str, abs_val]

	var tier := 0
	var scaled := abs_val
	while scaled >= 1000.0 and tier < SUFFIXES.size() - 1:
		scaled /= 1000.0
		tier += 1

	var decimals := forced_decimals
	if decimals < 0:
		if scaled < 10.0:
			decimals = 2
		elif scaled < 100.0:
			decimals = 0 if is_equal_approx(scaled, roundf(scaled)) else 1
		else:
			decimals = 0

	var num_str := "%.*f" % [decimals, scaled]
	return "%s%s%s" % [sign_str, num_str, SUFFIXES[tier]]


## Форматирует целое число с разделителями тысяч: 2,400,916 или 15,790.
static func format_grouped_int(value: int) -> String:
	var is_neg := value < 0
	var raw := str(absi(value))
	var out := ""
	var count := 0
	for i in range(raw.length() - 1, -1, -1):
		if count > 0 and count % 3 == 0:
			out = "," + out
		out = raw[i] + out
		count += 1
	return ("-" + out) if is_neg else out


## Форматирует электрическую мощность: 4.7 kW, 650 W, 1.25 MW (вход в киловаттах по умолчанию).
static func format_power_kw(kw_value: float) -> String:
	var abs_kw := absf(kw_value)
	if abs_kw < 1.0:
		return "%d W" % int(roundf(kw_value * 1000.0))
	if abs_kw >= 1000.0:
		var mw := kw_value / 1000.0
		return "%.2f MW" % mw if absf(mw) < 10.0 else "%.1f MW" % mw
	if abs_kw < 100.0:
		return "%.1f kW" % kw_value
	return "%d kW" % int(roundf(kw_value))


## Форматирует тактовую частоту: 3.07 GHz.
static func format_frequency_ghz(ghz: float) -> String:
	if ghz < 1.0:
		return "%d MHz" % int(roundf(ghz * 1000.0))
	return "%.2f GHz" % ghz


## Форматирует температуру: 77°C.
static func format_temperature(celsius: float, with_unit: bool = true) -> String:
	var deg := int(roundf(celsius))
	return "%d°C" % deg if with_unit else "%d°" % deg


## Форматирует длительность на русском: 21м 42с, 5ч 29м, 2д 14ч, 45с.
static func format_duration(total_seconds: int) -> String:
	var secs := maxi(0, total_seconds)
	if secs < 60:
		return "%dс" % secs
	var minutes := int(floor(float(secs) / 60.0)) % 60
	var hours := int(floor(float(secs) / 3600.0)) % 24
	var days := int(floor(float(secs) / 86400.0))
	var rem_secs := secs % 60
	if days > 0:
		return "%dд %02dч" % [days, hours]
	if hours > 0:
		return "%dч %02dм" % [hours, minutes]
	return "%dм %02dс" % [minutes, rem_secs]
