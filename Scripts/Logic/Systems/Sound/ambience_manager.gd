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
var current_wind_player: int = 0
var last_wind_sound: AudioStream


func _ready() -> void:
	setup_wind()


func _process(_delta: float) -> void:
	if not is_instance_valid(player):
		return

	if not is_instance_valid(day_manager):
		return

	if not is_instance_valid(warmth_manager):
		return

	update_wind()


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

	var remaining := (
		duration - current_audio.get_playback_position()
	)

	var overlap := minf(
		wind_overlap_duration,
		duration * 0.5
	)

	if remaining <= overlap and not next_audio.playing:
		if play_wind(next_player):
			current_wind_player = next_player


func get_wind_mode() -> WindMode:
	if not wind_enabled:
		return WindMode.NONE

	if not day_manager.timer_running:
		return WindMode.NONE

	var day := day_manager.current_day

	if day < 5:
		return WindMode.NONE

	if day == 5:
		var config := day_manager.get_day_config()

		if config == null:
			return WindMode.NONE

		if not day_manager.is_night:
			return WindMode.NONE

		if day_manager.get_elapsed_time() < config.opening_night_duration:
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
	for audio in wind_players:
		audio.stop()

	current_wind_mode = new_mode
	current_wind_player = 0

	if current_wind_mode != WindMode.NONE:
		play_wind(current_wind_player)


func get_random_wind_sound() -> AudioStream:
	var available_sounds: Array[AudioStream] = []

	for sound in wind_sounds:
		if sound != null:
			available_sounds.append(sound)

	if available_sounds.is_empty():
		return null

	if available_sounds.size() > 1:
		available_sounds.erase(last_wind_sound)

	return available_sounds.pick_random()


func play_wind(player_index: int) -> bool:
	var sound := get_random_wind_sound()

	if sound == null:
		return false

	var audio := wind_players[player_index]

	match current_wind_mode:
		WindMode.EARLY:
			audio.volume_db = early_volume_db
			audio.global_position = player.global_position

		WindMode.HEAVY:
			audio.volume_db = heavy_volume_db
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
	match current_wind_mode:
		WindMode.EARLY, WindMode.HEAVY:
			for audio in wind_players:
				audio.global_position = player.global_position

		WindMode.WINDOW:
			var window := get_nearest_window()

			if window == null:
				return

			for audio in wind_players:
				audio.global_position = window.global_position


func get_nearest_window() -> Marker2D:
	var nearest: Marker2D = null
	var nearest_distance: float = INF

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
