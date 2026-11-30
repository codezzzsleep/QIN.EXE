class_name ConquestFormationButton
extends Button

var unit_id := ""
var slot := ""
var accept_unit: Callable

func _get_drag_data(_position: Vector2) -> Variant:
	if unit_id.is_empty() or disabled:
		return null
	var preview := Label.new()
	preview.text = text
	preview.add_theme_color_override("font_color", Color("#f3dba3"))
	set_drag_preview(preview)
	return {"conquest_unit": unit_id}

func _can_drop_data(_position: Vector2, data: Variant) -> bool:
	return not disabled and not slot.is_empty() and data is Dictionary and data.has("conquest_unit")

func _drop_data(_position: Vector2, data: Variant) -> void:
	if accept_unit.is_valid():
		accept_unit.call(str(data.conquest_unit), slot)
