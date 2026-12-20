extends InteractableArea
class_name FishermanHead

signal head_petted

@export var head_texture: Texture2D

@export_group("Petting")
@export var day_manager: DayManager
@export var sanity_manager: SanityManager
@export var petting_start_day: int = 11

@onready var sprite_2d: Sprite2D = $Sprite2D

var has_been_examined: bool = false
var is_being_petted: bool = false
var last_petted_day: int = -1
var pettings_today: int = 0


func _ready() -> void:
	super._ready()

	if head_texture != null:
		sprite_2d.texture = head_texture

	enabled = false
	hide()


func reveal() -> void:
	show()
	enabled = true


func mark_examined() -> void:
	has_been_examined = true


func can_interact(inventory_node: Inventory) -> bool:
	if not super.can_interact(inventory_node):
		return false

	if not has_been_examined:
		return true

	if day_manager == null or sanity_manager == null:
		return false

	if day_manager.current_day < petting_start_day:
		return false

	if not day_manager.timer_running:
		return false

	if is_being_petted:
		return false

	if inventory_node == null or not inventory_node.is_empty():
		return false

	return (
		day_manager.remaining_time
		>= GameBalance.get_active().activities.petting_duration
	)


func _on_interact(inventory_node: Inventory) -> void:
	if not has_been_examined:
		return

	pet_head(inventory_node)


func pet_head(inventory_node: Inventory) -> void:
	var player := inventory_node.get_parent()

	if not player.start_activity(&"petting"):
		return

	is_being_petted = true

	var petting_day := day_manager.current_day

	await get_tree().create_timer(
		GameBalance.get_active().activities.petting_duration,
		false
	).timeout

	if day_manager.current_day == petting_day:
		if last_petted_day != petting_day:
			pettings_today = 0

		last_petted_day = petting_day
		pettings_today += 1

		var config := GameBalance.get_active().cats

		if pettings_today <= config.daily_petting_reward_limit:
			sanity_manager.change_sanity(
				config.petting_sanity_gain
			)

		head_petted.emit()

	is_being_petted = false
	player.finish_activity()


func has_been_petted_today() -> bool:
	if day_manager == null:
		return false

	return last_petted_day == day_manager.current_day
