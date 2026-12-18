extends Node2D
class_name AmbienceManager

@export_group("References")
@export var day_manager: DayManager
@export var warmth_manager: WarmthManager
@export var player: Node2D

@export_group("Wind")
@export var wind_enabled: bool = true
@export var wind_sounds: Array[AudioStream] = []
@export var window_sources: Array[Marker2D] = []
@export var wind_overlap_duration: float = 0.5

@export_subgroup("Early Snowfall")
@export var early_volume_db: float = -20.0

@export_subgroup("Heavy Snowfall")
@export var heavy_snowfall_day: int = 8
@export var heavy_volume_db: float = -8.0

@export_subgroup("Isolation")
@export var isolation_day: int = 9
@export var window_volume_db: float = -10.0
@export var window_hearing_distance: float = 64.0

@export_group("Birds")
@export var birds_enabled := true
@export var bird_sounds: Array[AudioStream] = []
@export var first_bird_day := 1
@export var last_bird_day := 5
@export var bird_volume_db := -23.0
@export var minimum_bird_interval := 8.0
@export var maximum_bird_interval := 20.0

@onready var wind_players: Array[AudioStreamPlayer2D] = [
	$WindAudio,
	$WindAudioOverlap
]

enum WindMode {
	NONE,
	EARLY,
	HEAVY,
	WINDOW
}

var current_wind_mode: WindMode = WindMode.NONE
var current_wind_player := 0
var last_wind_sound: AudioStream

var last_bird_sound: AudioStream
var bird_time_remaining := 0.0
var birds_active := false


func _ready() -> void:
	setup_wind()


func _process(delta: float) -> void:
	if not is_instance_valid(player) or not is_instance_valid(day_manager) or not is_instance_valid(warmth_manager):
		return

	update_wind()
	update_birds(delta)


func _exit_tree() -> void:
	SfxPlayer.stop_audio(last_bird_sound, true, 0.5)


# SHARED SOUND SELECTION

func get_random_sound(
	sounds: Array[AudioStream],
	previous: AudioStream
) -> AudioStream:
	var available: Array[AudioStream] = []

	for sound in sounds:
		if sound != null:
			available.append(sound)

	if available.size() > 1:
		available.erase(previous)

	if available.is_empty():
		return null

	return available.pick_random()


# BIRDS

func can_play_birds() -> bool:
	return (
		birds_enabled
		and not bird_sounds.is_empty()
		and day_manager.timer_running
		and day_manager.current_day >= first_bird_day
		and day_manager.current_day <= last_bird_day
		and not day_manager.is_night
		and warmth_manager.current_location == WarmthManager.Location.OUTDOORS
		and not SceneManager.is_changing_scene
	)


func reset_bird_timer() -> void:
	bird_time_remaining = randf_range(
		minimum_bird_interval,
		maximum_bird_interval
	)


func update_birds(delta: float) -> void:
	if not can_play_birds():
		if birds_active:
			birds_active = false
			SfxPlayer.stop_audio(last_bird_sound, true, 0.5)

		return

	if not birds_active:
		birds_active = true
		reset_bird_timer()

	bird_time_remaining -= delta

	if bird_time_remaining > 0.0:
		return

	reset_bird_timer()

	if SfxPlayer.is_playing(last_bird_sound):
		return

	var sound := get_random_sound(bird_sounds, last_bird_sound)

	if sound == null:
		return

	last_bird_sound = sound

	SfxPlayer.play(
		sound, false, false,
		0.5, false, bird_volume_db
	)


# WIND

func setup_wind() -> void:
	for audio in wind_players:
		audio.stop()


func update_wind() -> void:
	var new_mode := get_wind_mode()

	if new_mode != current_wind_mode:
		change_wind_mode(new_mode)

	if current_wind_mode == WindMode.NONE:
		return

	update_wind_positions()

	var current_audio := wind_players[current_wind_player]
	var next_player := 1 - current_wind_player
	var next_audio := wind_players[next_player]

	if not current_audio.playing:
		play_wind(current_wind_player)
		return

	if current_audio.stream == null:
		return

	var duration := current_audio.stream.get_length()
	var remaining := duration - current_audio.get_playback_position()
	var overlap := minf(wind_overlap_duration, duration * 0.5)

	if remaining <= overlap and not next_audio.playing:
		if play_wind(next_player):
			current_wind_player = next_player


func get_wind_mode() -> WindMode:
	if not wind_enabled or not day_manager.timer_running:
		return WindMode.NONE

	var day := day_manager.current_day

	if day < 5:
		return WindMode.NONE

	if day == 5:
		var config := day_manager.get_day_config()

		if config == null or not day_manager.is_night or day_manager.get_elapsed_time() < config.opening_night_duration:
			return WindMode.NONE

	if day >= isolation_day:
		if warmth_manager.current_location != WarmthManager.Location.COTTAGE:
			return WindMode.NONE

		if get_nearest_window() == null:
			return WindMode.NONE

		return WindMode.WINDOW

	if warmth_manager.current_location != WarmthManager.Location.OUTDOORS:
		return WindMode.NONE

	if day >= heavy_snowfall_day:
		return WindMode.HEAVY

	return WindMode.EARLY


func change_wind_mode(new_mode: WindMode) -> void:
	setup_wind()

	current_wind_mode = new_mode
	current_wind_player = 0

	if current_wind_mode != WindMode.NONE:
		play_wind(current_wind_player)


func play_wind(player_index: int) -> bool:
	var sound := get_random_sound(wind_sounds, last_wind_sound)

	if sound == null:
		return false

	var audio := wind_players[player_index]

	match current_wind_mode:
		WindMode.EARLY, WindMode.HEAVY:
			audio.volume_db = early_volume_db if current_wind_mode == WindMode.EARLY else heavy_volume_db
			audio.global_position = player.global_position

		WindMode.WINDOW:
			var window := get_nearest_window()

			if window == null:
				return false

			audio.volume_db = window_volume_db
			audio.max_distance = window_hearing_distance
			audio.global_position = window.global_position

		_:
			return false

	audio.stream = sound
	audio.play()

	last_wind_sound = sound

	return true


func update_wind_positions() -> void:
	if current_wind_mode in [WindMode.EARLY, WindMode.HEAVY]:
		for audio in wind_players:
			audio.global_position = player.global_position


func get_nearest_window() -> Marker2D:
	var nearest: Marker2D = null
	var nearest_distance := INF

	for window in window_sources:
		if not is_instance_valid(window):
			continue

		var distance := player.global_position.distance_to(
			window.global_position
		)

		if distance < nearest_distance:
			nearest_distance = distance
			nearest = window

	return nearest
