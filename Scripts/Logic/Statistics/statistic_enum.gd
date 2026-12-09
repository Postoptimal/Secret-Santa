@tool
class_name StatisticEnum extends Statistic

@export_group("statistic value")
@export var options: PackedStringArray : set = _set_options
@export var statistic_value: int : set = _set_statistic_value


func _set_options(new_value: PackedStringArray) -> void:
	var size_changed := new_value.size() != options.size()

	options = new_value
	_apply_limits()

	if size_changed:
		notify_property_list_changed()


func _set_statistic_value(new_value: int) -> void:
	var old_value: int = statistic_value

	if is_node_ready():
		new_value = _resolve_index(new_value)

	statistic_value = new_value

	if old_value != new_value:
		statistic_changed.emit(old_value, new_value)


func _resolve_index(index: int) -> int:
	if options.is_empty():
		return 0

	if check_limits:
		return clampi(index, 0, options.size() - 1)

	return posmod(index, options.size())


func _reapply() -> void:
	statistic_value = statistic_value


func _validate_property(property: Dictionary) -> void:
	if property.name != "statistic_value" or options.is_empty():
		return

	var labels := PackedStringArray()

	for option in options:
		labels.append(option.replace(",", " ").replace(":", " "))

	property.hint = PROPERTY_HINT_ENUM
	property.hint_string = ",".join(labels)


func get_option_name() -> StringName:
	if statistic_value < 0 or statistic_value >= options.size():
		return &""

	return StringName(options[statistic_value])


func get_option_index(option_name: StringName) -> int:
	return options.find(String(option_name))


func set_by_name(option_name: StringName) -> bool:
	var index := get_option_index(option_name)

	if index == -1:
		push_error("StatisticEnum: '%s' has no option '%s'" % [get_lookup_id(), option_name])
		return false

	statistic_value = index
	return true


func is_option(option_name: StringName) -> bool:
	return get_option_name() == option_name
