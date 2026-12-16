
extends Node
class_name HungerManager

signal hunger_changed(old_value: float, new_value: float)
signal player_starved
signal player_ate

@export var day_manager: DayManager

@export_group("Hunger Audio")
@export var hunger_sound: AudioStream
@export var hungry_volume_db: float = -18.0
@export var starving_volume_db: float = -10.0

@export_group("Feedback Timing")
@export var hungry_interval: float = 45.0
@export var starving_interval: float = 20.0
@export var hungry_initial_delay: float = 8.0
@export var starving_initial_delay: float = 3.0

@onready var player_stats: StatisticList = $"../StatisticList"
@onready var hunger: StatisticNumber = $"../StatisticList/Hunger"

var last_evaluated_day: int = -1
var time_until_feedback: float = 0.0


func _ready() -> void:
	hunger.maximum_statistic_value = get_config().player_starvation_days

	hunger.statistic_changed.connect(_on_hunger_changed)
	hunger.statistic_value = 0.0

	player_stats.set_value_of(Stats.ATE_TODAY, false)

	if day_manager != null:
		day_manager.day_started.connect(_on_day_started)

	reset_feedback_timer()


func _process(delta: float) -> void:
	if hunger_sound == null:
		return

	if not can_play_hunger_feedback():
		return

	time_until_feedback -= delta

	if time_until_feedback > 0.0:
		return

	play_hunger_feedback()

	if is_critically_hungry():
		time_until_feedback = starving_interval
	else:
		time_until_feedback = hungry_interval


func get_config() -> HungerConfig:
	return GameBalance.get_active().hunger


func get_hunger() -> int:
	return int(hunger.statistic_value)


func get_hunger_ratio() -> float:
	return hunger.statistic_value / hunger.maximum_statistic_value


func has_eaten_today() -> bool:
	return player_stats.get_value_of(Stats.ATE_TODAY) == true


func register_meal() -> void:
	if day_manager == null:
		return

	player_stats.set_value_of(Stats.ATE_TODAY, true)
	hunger.statistic_value = 0.0

	stop_hunger_feedback()
	reset_feedback_timer()

	player_ate.emit()


func evaluate_daily_hunger() -> void:
	if day_manager == null:
		return

	if last_evaluated_day == day_manager.current_day:
		return

	last_evaluated_day = day_manager.current_day

	if has_eaten_today():
		hunger.statistic_value = 0.0
	else:
		hunger.statistic_value += 1.0


func is_starving() -> bool:
	return get_hunger() >= get_config().player_starvation_days


func is_critically_hungry() -> bool:
	return get_hunger() >= maxi(
		1,
		get_config().player_starvation_days - 1
	)


func can_play_hunger_feedback() -> bool:
	if day_manager == null:
		return false

	if get_hunger() <= 0 or is_starving():
		return false

	if get_tree().paused:
		return false

	if day_manager.is_introduction or day_manager.is_epilogue:
		return false

	if not day_manager.timer_running:
		return false

	if day_manager.get_world_stats().get_value_of(
		Stats.GAME_STATE
	) != Stats.GameState.PLAYING:
		return false

	if get_parent().get("activity_active") == true:
		return false

	return player_stats.get_value_of("canmove") == true


func play_hunger_feedback() -> void:
	if hunger_sound == null:
		return

	if SfxPlayer.is_playing(hunger_sound):
		return

	var volume: float = hungry_volume_db

	if is_critically_hungry():
		volume = starving_volume_db

	SfxPlayer.play(
		hunger_sound,
		false,
		false,
		0.5,
		false,
		volume,
		0.0,
		false,
		false
	)


func stop_hunger_feedback() -> void:
	if hunger_sound != null:
		SfxPlayer.stop_audio(hunger_sound)


func reset_feedback_timer() -> void:
	if is_critically_hungry():
		time_until_feedback = starving_initial_delay
	else:
		time_until_feedback = hungry_initial_delay


func _on_day_started(_day: int) -> void:
	player_stats.set_value_of(Stats.ATE_TODAY, false)

	stop_hunger_feedback()
	reset_feedback_timer()


func _on_hunger_changed(old_value: float, new_value: float) -> void:
	hunger_changed.emit(old_value, new_value)

	reset_feedback_timer()

	if new_value <= 0.0:
		stop_hunger_feedback()

	var starvation_days := get_config().player_starvation_days

	if new_value >= starvation_days and old_value < starvation_days:
		stop_hunger_feedback()
		player_starved.emit()
		print("Sophia has starved!")


func _exit_tree() -> void:
	stop_hunger_feedback()
