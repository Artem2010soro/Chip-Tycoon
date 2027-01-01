class_name FontRegistry
extends RefCounted
## Загрузчик открытых шрифтов SIL OFL 1.1: TechMono (JetBrains Mono) для цифр/телеметрии и TechUI (IBM Plex Sans) для заголовков (0 аллокаций в _draw).

static var _mono_regular: FontFile
static var _mono_bold: FontFile
static var _ui_regular: FontFile
static var _ui_bold: FontFile
static var _theme_patched: bool = false


static func get_regular() -> Font:
	if _mono_regular == null:
		_mono_regular = _load_ttf("res://assets/fonts/TechMono-Regular.ttf", ThemeDB.fallback_font)
	return _mono_regular


static func get_bold() -> Font:
	if _mono_bold == null:
		_mono_bold = _load_ttf("res://assets/fonts/TechMono-Bold.ttf", get_regular())
	return _mono_bold


static func get_ui_regular() -> Font:
	if _ui_regular == null:
		_ui_regular = _load_ttf("res://assets/fonts/TechUI-Regular.ttf", get_regular())
	return _ui_regular


static func get_ui_bold() -> Font:
	if _ui_bold == null:
		_ui_bold = _load_ttf("res://assets/fonts/TechUI-Bold.ttf", get_bold())
	return _ui_bold


static func apply_to_project_theme() -> void:
	if _theme_patched:
		return
	_theme_patched = true
	var theme := ThemeDB.get_project_theme()
	if theme == null:
		return
	var reg := get_regular()
	var bold := get_bold()
	theme.default_font = reg
	theme.set_font("font", "Label", reg)
	theme.set_font("font", "Button", bold)
	theme.set_font("font", "ProgressBar", bold)


static func _load_ttf(res_path: String, fallback: Font) -> Font:
	var ff := FontFile.new()
	var err := ff.load_dynamic_font(res_path)
	if err != OK:
		push_warning("FontRegistry: fallback font used for %s" % res_path)
		return fallback
	return ff
