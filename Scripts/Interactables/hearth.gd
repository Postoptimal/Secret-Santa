extends InteractableArea
class_name Hearth

signal hearth_lit
signal hearth_extinguished

@export var day_manager: DayManager
@export var warmth_manager: WarmthManager
@export var sanity_manager: SanityManager

@export_group("Sound Effects")
@export var ignite_sfx: AudioStream
@export var extinguish_sfx: AudioStream
@export var ignite_volume_db: float = -2.0
@export var extinguish_volume_db: float = -2.0
@export var fire_loop_volume_db: float = -10.0

@onready var rest_area: Area2D = $RestArea
@onready var fire_audio: AudioStreamPlayer2D = $FireAudio

var rest_time: float = 0.0


func _ready() -> void:
	super._ready()

	fire_audio.volume_db = fire_loop_volume_db

	if day_manager != null:
		day_manager.day_started.connect(_on_day_started)

	fire_audio.stop()


func _process(delta: float) -> void:
	if not can_restore_sanity():
		rest_time = 0.0
		return

	rest_time += delta

	while rest_time >= GameBalance.get_active().activities.hearth_sanity_interval:
		rest_time -= GameBalance.get_active().activities.hearth_sanity_interval

		sanity_manager.change_sanity(
			GameBalance.get_active().activities.hearth_sanity_gain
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

	SfxPlayer.play(
		ignite_sfx,
		false,
		false,
		0.5,
		false,
		ignite_volume_db
	)

	if fire_audio.stream != null:
		fire_audio.play()

	hearth_lit.emit()

	print("Hearth lit.")


func extinguish() -> void:
	if not is_lit():
		return

	warmth_manager.set_hearth_lit(false)
	rest_time = 0.0

	fire_audio.stop()

	SfxPlayer.play(
		extinguish_sfx,
		false,
		false,
		0.5,
		false,
		extinguish_volume_db
	)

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



func _on_day_started(day: int) -> void:
	if day == 10:
		return

	extinguish()
