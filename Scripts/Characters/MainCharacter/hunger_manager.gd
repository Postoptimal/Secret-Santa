
extends Node
class_name HungerManager

signal hunger_changed(old_value: float, new_value: float)
signal player_starved
signal player_ate

@export var day_manager: DayManager

@export_group("Hunger Animation")
@export var hunger_animation: StringName = &"hunger"

@export_group("Hunger Audio")
@export var hunger_sound: AudioStream
@export var hungry_volume_db: float = -18.0
@export var starving_volume_db: float = -10.0

@export_group("Feedback Timing")
@export var hungry_interval: float = 22.5
@export var starving_interval: float = 10.0
@export var hungry_initial_delay: float = 4.0
@export var starving_initial_delay: float = 1.5

@onready var player = get_parent()
@onready var player_stats: StatisticList = $"../StatisticList"
@onready var hunger: StatisticNumber = $"../StatisticList/Hunger"
@onready var sprite: AnimatedSprite2D = $"../NodesToFlip/AnimatedSprite2D"
@onready var locomotion_visuals: LocomotionVisuals = $"../LocomotionVisuals"

var last_evaluated_day := -1
var time_until_feedback := 0.0
var hunger_feedback_active := false


func _ready() -> void:
	hunger.maximum_statistic_value = get_config().player_starvation_days

	hunger.statistic_changed.connect(_on_hunger_changed)
	hunger.statistic_value = 0.0

	player_stats.set_value_of(Stats.ATE_TODAY, false)

	sprite.animation_finished.connect(_on_animation_completed)
	sprite.animation_looped.connect(_on_animation_completed)

	if day_manager != null:
		day_manager.day_started.connect(_on_day_started)

	reset_feedback_timer()


func _process(delta: float) -> void:
	if hunger_feedback_active:
		if not player.activity_active:
			hunger_feedback_active = false
		return

	if not can_count_hunger_feedback():
		return

	time_until_feedback = maxf(0.0, time_until_feedback - delta)

	if time_until_feedback == 0.0 and can_play_hunger_feedback():
		start_hunger_feedback()


func start_hunger_feedback() -> void:
	if not sprite.sprite_frames.has_animation(hunger_animation):
		return

	if not player.start_activity(hunger_animation):
		return

	hunger_feedback_active = true

	time_until_feedback = (
		starving_interval
		if is_critically_hungry()
		else hungry_interval
	)

	play_hunger_feedback()


func _on_animation_completed() -> void:
	if hunger_feedback_active and sprite.animation == hunger_animation:
		call_deferred("_finish_hunger_feedback")


func _finish_hunger_feedback() -> void:
	if not hunger_feedback_active:
		return

	hunger_feedback_active = false

	if player.activity_active and player.activity_animation == hunger_animation:
		player.finish_activity()


func can_count_hunger_feedback() -> bool:
	return (
		is_instance_valid(day_manager)
		and get_hunger() > 0
		and not is_starving()
		and not get_tree().paused
		and not day_manager.is_introduction
		and not day_manager.is_epilogue
		and day_manager.timer_running
		and day_manager.get_world_stats().get_value_of(Stats.GAME_STATE)
			== Stats.GameState.PLAYING
	)


func can_play_hunger_feedback() -> bool:
	return (
		can_count_hunger_feedback()
		and not player.activity_active
		and player_stats.get_value_of("canmove") == true
		and not locomotion_visuals.is_inside_unlocked_bedroom()
	)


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


func play_hunger_feedback() -> void:
	if hunger_sound == null or SfxPlayer.is_playing(hunger_sound):
		return

	var volume := (
		starving_volume_db
		if is_critically_hungry()
		else hungry_volume_db
	)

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
	time_until_feedback = (
		starving_initial_delay
		if is_critically_hungry()
		else hungry_initial_delay
	)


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
