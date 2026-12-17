
extends Node
class_name LocomotionVisuals

@export_group("References")
@export var day_manager: DayManager
@export var bedroom_door: Door
@export var bedroom_mask: ColorRect

@export_group("Idle Animations")
@export var normal_idle: StringName = &"idle"
@export var eyeless_idle: StringName = &"idle_no_eyes"
@export var bloodied_idle: StringName = &"idle_bloodied"

@export_group("Walking Animations")
@export var normal_walk: StringName = &"walking"
@export var eyeless_walk: StringName = &"walking_no_eyes"
@export var bloodied_walk: StringName = &"walking_bloodied"

@export_group("Sanity Thresholds")
@export_range(0.0, 1.0) var permanent_eyeless_threshold := 0.50
@export_range(0.0, 1.0) var permanent_bloodied_threshold := 0.10

@export_group("Post-Branko Overrides")
@export var post_branko_enabled := true
@export var post_branko_day := 5
@export_range(0.0, 1.0) var post_branko_bloodied_chance := 0.01
@export var post_branko_bloodied_cooldown := 20.0

@export_group("Bedroom Override")
@export var bedroom_override_enabled := true

enum CycleMode {
	NORMAL,
	EYELESS,
	BLOODIED_RANDOM,
	BLOODIED_PERMANENT,
	BLOODIED_BEDROOM
}

@onready var actor: CharacterBody2D = get_parent()
@onready var sprite: AnimatedSprite2D = $"../NodesToFlip/AnimatedSprite2D"
@onready var sanity_manager: SanityManager = $"../SanityManager"

var current_mode: int = CycleMode.NORMAL
var walking := false
var active := false
var cycle_completed := false
var bloodied_delay := 0.0

var resume_cycle := false
var saved_progress := 0.0


func _ready() -> void:
	if not is_instance_valid(day_manager):
		day_manager = sanity_manager.day_manager

	sprite.animation_looped.connect(_on_animation_looped)


func _process(delta: float) -> void:
	if not is_instance_valid(day_manager):
		return

	if not day_manager.timer_running:
		return

	if day_manager.is_introduction or day_manager.is_epilogue:
		return

	if day_manager.get_world_stats().get_value_of(Stats.GAME_STATE) != Stats.GameState.PLAYING:
		return

	bloodied_delay = maxf(0.0, bloodied_delay - delta)


func enter_locomotion(is_walking: bool) -> void:
	walking = is_walking
	active = true
	cycle_completed = false

	if resume_cycle:
		var forced_mode := _get_forced_mode()

		if forced_mode != -1:
			current_mode = forced_mode
		elif current_mode != CycleMode.BLOODIED_RANDOM:
			current_mode = _get_baseline_mode()

		_play_at_progress(current_mode, saved_progress)
	else:
		_start_cycle()

	resume_cycle = false


func exit_locomotion() -> void:
	resume_cycle = (
		active
		and not cycle_completed
		and actor.get("activity_active") != true
		and sprite.animation == _get_animation(current_mode)
	)

	if resume_cycle:
		saved_progress = _get_cycle_progress()

	active = false
	cycle_completed = false


func update_locomotion() -> void:
	if not active:
		return

	if sprite.animation != _get_animation(current_mode):
		return

	var forced_mode := _get_forced_mode()

	if forced_mode != -1:
		_set_mode(forced_mode)
		cycle_completed = false
		return

	if cycle_completed:
		cycle_completed = false
		_start_cycle()
		return

	var baseline := _get_baseline_mode()

	if current_mode == CycleMode.BLOODIED_RANDOM:
		if baseline == CycleMode.BLOODIED_PERMANENT:
			_set_mode(baseline)
		return

	_set_mode(baseline)


func _choose_cycle_mode() -> int:
	var forced_mode := _get_forced_mode()

	if forced_mode != -1:
		return forced_mode

	var baseline := _get_baseline_mode()

	if baseline == CycleMode.BLOODIED_PERMANENT:
		return baseline

	if _roll_bloodied():
		return CycleMode.BLOODIED_RANDOM

	return baseline


func _roll_bloodied() -> bool:
	if not _is_post_branko_period():
		return false

	if bloodied_delay > 0.0:
		return false

	if not _has_animation(_get_animation(CycleMode.BLOODIED_RANDOM)):
		return false

	if randf() >= post_branko_bloodied_chance:
		return false

	bloodied_delay = post_branko_bloodied_cooldown

	return true


func _get_baseline_mode() -> int:
	var sanity := _get_sanity_ratio()

	if sanity < permanent_bloodied_threshold:
		if _has_animation(_get_animation(CycleMode.BLOODIED_PERMANENT)):
			return CycleMode.BLOODIED_PERMANENT

	if sanity < permanent_eyeless_threshold:
		if _has_animation(_get_animation(CycleMode.EYELESS)):
			return CycleMode.EYELESS

	return CycleMode.NORMAL


func _get_forced_mode() -> int:
	if _is_epilogue():
		return CycleMode.NORMAL

	if is_inside_unlocked_bedroom():
		return CycleMode.BLOODIED_BEDROOM

	return -1


func _get_animation(mode: int) -> StringName:
	match mode:
		CycleMode.EYELESS:
			return eyeless_walk if walking else eyeless_idle

		CycleMode.BLOODIED_RANDOM, CycleMode.BLOODIED_PERMANENT, CycleMode.BLOODIED_BEDROOM:
			return bloodied_walk if walking else bloodied_idle

		_:
			return normal_walk if walking else normal_idle


func _start_cycle() -> void:
	_play_at_progress(_choose_cycle_mode(), 0.0)


func _set_mode(mode: int) -> void:
	if mode == current_mode:
		return

	if sprite.animation == _get_animation(mode):
		current_mode = mode
		return

	_play_at_progress(mode, _get_cycle_progress())


func _play_at_progress(mode: int, progress: float) -> void:
	var animation := _get_animation(mode)

	if not _has_animation(animation):
		mode = CycleMode.NORMAL
		animation = _get_animation(mode)

	current_mode = mode

	if not _has_animation(animation):
		return

	sprite.play(animation)

	var frames := sprite.sprite_frames
	var count := frames.get_frame_count(animation)
	var duration := _get_cycle_duration(animation)
	var remaining := clampf(progress, 0.0, 0.999999) * duration

	for i in range(count):
		var frame_duration := frames.get_frame_duration(animation, i)

		if remaining < frame_duration or i == count - 1:
			sprite.set_frame_and_progress(
				i,
				clampf(remaining / maxf(frame_duration, 0.001), 0.0, 1.0)
			)
			return

		remaining -= frame_duration


func _get_cycle_duration(animation: StringName) -> float:
	var frames := sprite.sprite_frames
	var duration := 0.0

	for i in range(frames.get_frame_count(animation)):
		duration += frames.get_frame_duration(animation, i)

	return duration


func _get_cycle_progress() -> float:
	var frames := sprite.sprite_frames
	var animation := sprite.animation
	var elapsed := 0.0

	for i in range(sprite.frame):
		elapsed += frames.get_frame_duration(animation, i)

	elapsed += frames.get_frame_duration(animation, sprite.frame) * sprite.frame_progress

	return elapsed / maxf(_get_cycle_duration(animation), 0.001)


func _on_animation_looped() -> void:
	if active:
		cycle_completed = true


func _has_animation(animation: StringName) -> bool:
	return sprite.sprite_frames.has_animation(animation)


func _get_sanity_ratio() -> float:
	return clampf(sanity_manager.get_sanity_ratio(), 0.0, 1.0)


func _is_epilogue() -> bool:
	return is_instance_valid(day_manager) and day_manager.is_epilogue


func _is_post_branko_period() -> bool:
	return (
		post_branko_enabled
		and is_instance_valid(day_manager)
		and day_manager.current_day >= post_branko_day
		and not _is_epilogue()
	)


func is_inside_unlocked_bedroom() -> bool:
	if not bedroom_override_enabled or _is_epilogue():
		return false

	if not is_instance_valid(bedroom_door) or not is_instance_valid(bedroom_mask):
		return false

	if bedroom_door.locked:
		return false

	if not _has_animation(_get_animation(CycleMode.BLOODIED_BEDROOM)):
		return false

	var local_position := bedroom_mask.get_global_transform().affine_inverse() * actor.global_position

	return Rect2(Vector2.ZERO, bedroom_mask.size).has_point(local_position)
