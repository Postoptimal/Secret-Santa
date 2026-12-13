extends Node
class_name DeathManager

signal player_died(cause: DeathCause)

enum DeathCause {
	SANITY,
	FREEZING,
	STARVATION
}

@export var day_manager: DayManager
@export var sanity_manager: SanityManager
@export var warmth_manager: WarmthManager
@export var hunger_manager: HungerManager

var death_cause: DeathCause

var is_dead: bool:
	get:
		return day_manager.get_world_stats().get_value_of(Stats.GAME_STATE) == Stats.GameState.DEAD


func _ready() -> void:
	sanity_manager.sanity_depleted.connect(
		_on_sanity_depleted
	)

	warmth_manager.warmth_depleted.connect(
		_on_warmth_depleted
	)

	hunger_manager.player_starved.connect(
		_on_player_starved
	)


func kill_player(cause: DeathCause) -> void:
	if is_dead or day_manager.is_epilogue:
		return

	day_manager.get_world_stats().set_value_of(
		Stats.GAME_STATE, Stats.GameState.DEAD
	)

	death_cause = cause
	GameData.last_death_cause = cause

	day_manager.pause_timer()

	print("Sophia died: ", DeathCause.keys()[cause])

	player_died.emit(cause)

	call_deferred("_show_game_over")


func _show_game_over() -> void:
	SceneManager.go("lose_screen")


func _on_sanity_depleted() -> void:
	kill_player(DeathCause.SANITY)


func _on_warmth_depleted() -> void:
	kill_player(DeathCause.FREEZING)


func _on_player_starved() -> void:
	kill_player(DeathCause.STARVATION)
