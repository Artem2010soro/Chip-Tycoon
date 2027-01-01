class_name ChipPreviewCalc
extends RefCounted
## Фасад предпросмотра Конструктора чипов, делегирующий расчёт в канонический ChipCalculator (Этап 3).

const ChipCalculatorScript = preload("res://src/domain/calculators/chip_calculator.gd")
const MODULE_SPECS := ChipCalculatorScript.MODULE_SPECS
const CLASS_MULTIPLIERS := ChipCalculatorScript.CLASS_MULTIPLIERS


static func evaluate_blueprint(chip_class: String, grid_size: int, cells: Array, lab_bonuses: Dictionary = {}) -> Dictionary:
	return ChipCalculatorScript.evaluate(chip_class, grid_size, cells, lab_bonuses)
