extends CPUParticles2D
class_name ColdBreath

@export_group("References")
@export var warmth_manager: WarmthManager
@export var day_manager: DayManager
@export var exterior_terrain: TileMapLayer

@export_group("Breathing")
@export var minimum_interval: float = 2.0
@export var maximum_interval: float = 4.0

@onready var actor: Node2D = get_parent() as Node2D

var breath_delay: float = 0.0
var cinematic_breath_remaining: float = 0.0


func _ready() -> void:
	emitting = false


func play_cinematic_breath() -> void:
	cinematic_breath_remaining = maxf(
		lifetime + 0.05,
		0.01
	)

	restart()
	emitting = true


func _process(delta: float) -> void:
	# Allow the cinematic particle effect to finish,
	# regardless of temperature or game state.
	if cinematic_breath_remaining > 0.0:
		cinematic_breath_remaining = maxf(
			0.0,
			cinematic_breath_remaining - delta
		)

		return

	if not is_exposed_to_cold():
		breath_delay = 0.0
		emitting = false
		return

	breath_delay -= delta

	if breath_delay > 0.0:
		return

	restart()
	emitting = true

	breath_delay = randf_range(
		minimum_interval,
		maximum_interval
	)


func get_day_manager() -> DayManager:
	if is_instance_valid(warmth_manager):
		return warmth_manager.day_manager

	return day_manager


func is_exposed_to_cold() -> bool:
	if not is_instance_valid(actor):
		return false

	if not actor.is_visible_in_tree():
		return false

	var manager := get_day_manager()

	if manager == null:
		return false

	if not manager.timer_running:
		return false

	if manager.is_introduction or manager.is_epilogue:
		return false

	if manager.get_world_stats().get_value_of(
		Stats.GAME_STATE
	) != Stats.GameState.PLAYING:
		return false

	if is_instance_valid(warmth_manager):
		if warmth_manager.current_location == WarmthManager.Location.OUTDOORS:
			return is_outdoor_cold(manager)

		return warmth_manager.get_warmth_rate() < 0.0

	return is_npc_exposed_to_cold(manager)


func is_outdoor_cold(manager: DayManager) -> bool:
	if manager.is_night:
		return true

	var snow_amount := int(
		manager.get_world_stats().get_value_of(
			Stats.SNOW_AMOUNT
		)
	)

	if snow_amount > 0:
		return true

	var config := manager.get_day_config()

	return config != null and config.snowfall


func is_npc_exposed_to_cold(manager: DayManager) -> bool:
	if not is_instance_valid(exterior_terrain):
		return false

	var cell := exterior_terrain.local_to_map(
		exterior_terrain.to_local(actor.global_position)
	)

	var outdoors := (
		exterior_terrain.get_cell_source_id(cell) != -1
	)

	if outdoors:
		return is_outdoor_cold(manager)

	var hearth_lit: bool = (
		manager.get_world_stats().get_value_of(
			Stats.HEARTH_LIT
		) == true
	)

	if hearth_lit:
		return false

	var config := GameBalance.get_active().warmth

	if manager.get_calendar().is_heating_required(
		manager.current_day
	):
		return config.indoor_unheated_late_rate < 0.0

	return config.indoor_unheated_early_rate < 0.0
