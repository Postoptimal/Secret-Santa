extends Node
class_name SanityManager

signal sanity_changed(old_value: float, new_value: float)
signal sanity_depleted

enum SanityLevel {
	HIGH,
	MEDIUM,
	LOW,
	CRITICAL,
	DEPLETED
}

@onready var sanity: StatisticNumber = $"../StatisticList/Sanity"


func _ready() -> void:
	sanity.statistic_changed.connect(_on_sanity_changed)
	sanity.statistic_value = GameData.STARTING_SANITY


func get_sanity() -> float:
	return sanity.statistic_value


func set_sanity(value: float) -> void:
	sanity.statistic_value = value


func change_sanity(amount: float) -> void:
	sanity.statistic_value += amount


func get_sanity_ratio() -> float:
	return get_sanity() / sanity.maximum_statistic_value


func get_sanity_level() -> SanityLevel:
	var value := get_sanity()

	if value <= 0.0:
		return SanityLevel.DEPLETED

	if value <= GameData.CRITICAL_SANITY_THRESHOLD:
		return SanityLevel.CRITICAL

	if value <= GameData.LOW_SANITY_THRESHOLD:
		return SanityLevel.LOW

	if value <= GameData.MEDIUM_SANITY_THRESHOLD:
		return SanityLevel.MEDIUM

	return SanityLevel.HIGH


func _on_sanity_changed(old_value: float, new_value: float) -> void:
	sanity_changed.emit(old_value, new_value)

	if new_value <= 0.0 and old_value > 0.0:
		sanity_depleted.emit()
		print("Sanity depleted!")


# Temporary debug controls
func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return

	if not event.pressed or event.echo:
		return

	match event.keycode:
		KEY_KP_4:
			change_sanity(-25.0)

		KEY_KP_6:
			change_sanity(25.0)

		KEY_KP_5:
			print(
				"Sanity: ", get_sanity(),
				" | Level: ", SanityLevel.keys()[get_sanity_level()],
				" | Ratio: ", get_sanity_ratio()
			)
