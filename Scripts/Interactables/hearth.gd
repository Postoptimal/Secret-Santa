extends InteractableArea
class_name Hearth

signal hearth_lit
signal hearth_extinguished

@export var day_manager: DayManager
@export var warmth_manager: WarmthManager
@export var sanity_manager: SanityManager

@onready var rest_area: Area2D = $RestArea

var rest_time: float = 0.0


func _ready() -> void:
	super._ready()

	if day_manager != null:
		day_manager.day_started.connect(_on_day_started)


func _process(delta: float) -> void:
	if not can_restore_sanity():
		rest_time = 0.0
		return

	rest_time += delta

	while rest_time >= GameData.HEARTH_SANITY_INTERVAL:
		rest_time -= GameData.HEARTH_SANITY_INTERVAL

		sanity_manager.change_sanity(
			GameData.HEARTH_SANITY_GAIN
		)


func is_lit() -> bool:
	if warmth_manager == null:
		return false

	return warmth_manager.hearth_lit


func can_interact(inventory_node: Inventory) -> bool:
	if not super.can_interact(inventory_node):
		return false

	if day_manager == null or warmth_manager == null:
		return false

	if not day_manager.timer_running:
		return false

	if inventory_node == null or is_lit():
		return false

	return inventory_node.has_item_id(&"firewood")


func _on_interact(inventory_node: Inventory) -> void:
	var firewood := inventory_node.take_top_instance()

	if firewood == null:
		return

	ignite()


func ignite() -> void:
	if warmth_manager == null or is_lit():
		return

	warmth_manager.set_hearth_lit(true)
	hearth_lit.emit()

	print("Hearth lit.")


func extinguish() -> void:
	if not is_lit():
		return

	warmth_manager.set_hearth_lit(false)
	rest_time = 0.0

	hearth_extinguished.emit()

	print("Hearth extinguished.")


func can_restore_sanity() -> bool:
	if not is_lit():
		return false

	if day_manager == null or sanity_manager == null:
		return false

	if not day_manager.timer_running:
		return false

	if warmth_manager.current_location != WarmthManager.Location.COTTAGE:
		return false

	var player := warmth_manager.get_parent() as CharacterBody2D

	if player == null:
		return false

	if not rest_area.overlaps_body(player):
		return false

	return player.velocity.is_zero_approx()


func _on_day_started(_day: int) -> void:
	extinguish()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return

	if not event.pressed or event.echo:
		return

	match event.keycode:
		KEY_KP_2:
			extinguish()

		KEY_P:
			print("Hearth lit: ", is_lit())
			print("Overlapping bodies: ", rest_area.get_overlapping_bodies())
			print("Day manager assigned: ", day_manager != null)
			print("Sanity manager assigned: ", sanity_manager != null)
			print("Can restore sanity: ", can_restore_sanity())
			print("Rest time: ", rest_time)
