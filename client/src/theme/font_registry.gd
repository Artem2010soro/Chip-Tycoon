class_name FontRegistry
extends RefCounted
## Загрузчик встроенных моноширинных шрифтов TechMono напрямую через FreeType (без зависимости от .import кэша).

static var _regular: FontFile
static var _bold: FontFile
static var _theme_patched: bool = false


static func get_regular() -> Font:
	if _regular == null:
		_regular = FontFile.new()
		var err := _regular.load_dynamic_font("res://assets/fonts/TechMono-Regular.ttf")
		if err != OK:
			push_warning("FontRegistry: fallback to default theme font for Regular")
			return ThemeDB.fallback_font
	return _regular


static func get_bold() -> Font:
	if _bold == null:
		_bold = FontFile.new()
		var err := _bold.load_dynamic_font("res://assets/fonts/TechMono-Bold.ttf")
		if err != OK:
			return get_regular()
	return _bold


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
