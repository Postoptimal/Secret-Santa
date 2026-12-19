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
@export var chimney_smoke: CPUParticles2D

@onready var rest_area: Area2D = $RestArea
@onready var fire_audio: AudioStreamPlayer2D = $FireAudio
@onready var hearth_sprite: AnimatedSprite2D = $HearthSprite
@onready var flames: AnimatedSprite2D = $Flames
@export var embers: CPUParticles2D

var rest_time := 0.0
var has_been_lit := false


func _ready() -> void:
	super._ready()

	fire_audio.volume_db = fire_loop_volume_db
	fire_audio.stop()

	if day_manager != null:
		day_manager.day_started.connect(_on_day_started)

	hearth_lit.connect(update_fire_visuals)
	hearth_extinguished.connect(update_fire_visuals)

	update_fire_visuals()


func _process(delta: float) -> void:
	if not can_restore_sanity():
		rest_time = 0.0
		return

	var config := GameBalance.get_active().activities
	rest_time += delta

	while rest_time >= config.hearth_sanity_interval:
		rest_time -= config.hearth_sanity_interval
		sanity_manager.change_sanity(config.hearth_sanity_gain)


func update_fire_visuals() -> void:
	var lit := is_lit()

	has_been_lit = has_been_lit or lit

	if lit:
		hearth_sprite.play(&"logs")
		flames.show()
		flames.play(&"burning")
	else:
		hearth_sprite.play(&"ashes" if has_been_lit else &"empty")
		flames.stop()
		flames.hide()

	if embers != null:
		embers.emitting = lit
		
	if chimney_smoke != null:
		chimney_smoke.emitting = lit


func is_lit() -> bool:
	return warmth_manager != null and warmth_manager.hearth_lit


func can_interact(inventory_node: Inventory) -> bool:
	if not super.can_interact(inventory_node):
		return false

	if day_manager == null or warmth_manager == null:
		return false

	return (
		day_manager.timer_running
		and inventory_node != null
		and not is_lit()
		and inventory_node.has_item_id(&"firewood")
	)


func _on_interact(inventory_node: Inventory) -> void:
	if inventory_node.take_top_instance() != null:
		ignite()


func ignite() -> void:
	if warmth_manager == null or is_lit():
		return

	warmth_manager.set_hearth_lit(true)

	SfxPlayer.play(
		ignite_sfx, false, false,
		0.5, false, ignite_volume_db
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
		extinguish_sfx, false, false,
		0.5, false, extinguish_volume_db
	)

	hearth_extinguished.emit()
	print("Hearth extinguished.")


func can_restore_sanity() -> bool:
	if not is_lit() or day_manager == null or sanity_manager == null:
		return false

	if not day_manager.timer_running:
		return false

	if warmth_manager.current_location != WarmthManager.Location.COTTAGE:
		return false

	var player := warmth_manager.get_parent() as CharacterBody2D

	return (
		player != null
		and rest_area.overlaps_body(player)
		and player.velocity.is_zero_approx()
	)


func _on_day_started(day: int) -> void:
	if day != 10:
		extinguish()
