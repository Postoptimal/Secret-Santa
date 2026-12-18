extends Node

@export_group("Wind")
@export var wind_sound: AudioStream
@export var wind_volume_db := -34.0
@export var wind_fade_duration := 2.0

@export_group("Birds")
@export var bird_sounds: Array[AudioStream] = []
@export var bird_volume_db := -23.0
@export var minimum_bird_interval := 10.0
@export var maximum_bird_interval := 25.0

@export_group("Overworld Restrictions")
@export var day_manager: DayManager
@export var warmth_manager: WarmthManager
@export var first_bird_day := 1
@export var last_bird_day := 5

var bird_timer := Timer.new()
var last_bird: AudioStream


func _ready() -> void:
	if wind_sound != null:
		SfxPlayer.play(
			wind_sound, false, false,
			wind_fade_duration, true,
			wind_volume_db, 0.0, false, true
		)

	add_child(bird_timer)
	bird_timer.one_shot = true
	bird_timer.timeout.connect(_play_bird)

	set_process(day_manager != null)
	_schedule_bird()


func _process(_delta: float) -> void:
	if last_bird != null and not _can_play_birds():
		SfxPlayer.stop_audio(last_bird, true, 0.5)
		last_bird = null


func _can_play_birds() -> bool:
	if SceneManager.is_changing_scene:
		return false

	if day_manager == null:
		return true

	return (
		day_manager.current_day >= first_bird_day
		and day_manager.current_day <= last_bird_day
		and day_manager.timer_running
		and not day_manager.is_night
		and warmth_manager != null
		and warmth_manager.current_location == WarmthManager.Location.OUTDOORS
	)


func _schedule_bird() -> void:
	if not bird_sounds.is_empty():
		bird_timer.start(randf_range(
			minimum_bird_interval,
			maximum_bird_interval
		))


func _play_bird() -> void:
	_schedule_bird()

	if not _can_play_birds() or SfxPlayer.is_playing(last_bird):
		return

	var sounds := bird_sounds.filter(
		func(sound): return sound != null
	)

	if sounds.size() > 1:
		sounds.erase(last_bird)

	if sounds.is_empty():
		return

	last_bird = sounds.pick_random()

	SfxPlayer.play(
		last_bird, false, false,
		0.5, false, bird_volume_db
	)


func _exit_tree() -> void:
	SfxPlayer.stop_audio(wind_sound, true, 0.75)
	SfxPlayer.stop_audio(last_bird, true, 0.5)
