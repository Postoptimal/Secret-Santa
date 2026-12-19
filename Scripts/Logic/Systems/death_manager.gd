extends DaySystem
class_name DeathManager

signal player_died(cause: DeathCause)

enum DeathCause {
	SANITY,
	FREEZING,
	STARVATION
}

@export var sanity_manager: SanityManager
@export var warmth_manager: WarmthManager
@export var hunger_manager: HungerManager

var death_cause: DeathCause

var is_dead: bool:
	get:
		return day_manager.game_state == Stats.GameState.DEAD


func _ready() -> void:
	sanity_manager.sanity_depleted.connect(kill_player.bind(DeathCause.SANITY))
	warmth_manager.warmth_depleted.connect(kill_player.bind(DeathCause.FREEZING))
	hunger_manager.player_starved.connect(kill_player.bind(DeathCause.STARVATION))


func kill_player(cause: DeathCause) -> void:
	if is_dead or day_manager.is_epilogue:
		return

	day_manager.game_state = Stats.GameState.DEAD

	death_cause = cause
	GameData.last_death_cause = cause

	day_manager.pause_timer()

	print("Sophia died: ", DeathCause.keys()[cause])

	player_died.emit(cause)

	call_deferred("_show_game_over")


func _show_game_over() -> void:
	SceneManager.go("lose_screen")
