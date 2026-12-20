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

@export_group("Bush Rustles")
@export var bush_sounds: Array[AudioStream] = []
@export var bush_volume_db := -28.0
@export var bush_interval := Vector2(18.0, 40.0)

@export_group("Crickets")
@export var cricket_sounds: Array[AudioStream] = []
@export var last_cricket_day := 5
@export var cricket_volume_db := -30.0
@export var cricket_interval := Vector2(8.0, 20.0)

@export_group("Ghost Meows")
@export var cats: Array[Cat] = []
@export var ghost_meow_sounds: Array[AudioStream] = []
@export var ghost_meow_volume_db := -23.0
@export var ghost_meow_interval := Vector2(25.0, 60.0)

@export_group("Cottage Drips")
@export var drip_sounds: Array[AudioStream] = []
@export var drip_volume_db := -27.0
@export var drip_cluster_interval := Vector2(12.0, 30.0)
@export var drip_gap_interval := Vector2(0.20, 0.85)

@export_group("Cottage Skitters")
@export var skitter_sounds: Array[AudioStream] = []
@export var skitter_volume_db := -26.0
@export var skitter_interval := Vector2(20.0, 45.0)

@export_group("Wildlife Panning")
@export var ambient_pan_distance := Vector2(45.0, 150.0)
@export_range(0.0, 3.0, 0.1) var ambient_panning_strength := 1.8

@export_group("Outdoor Ambience")
@export var calm_outdoor_sound: AudioStream
@export var heavy_outdoor_sound: AudioStream
@export var last_calm_day := 5
@export var calm_outdoor_volume_db := -30.0
@export var heavy_outdoor_volume_db := -23.0
@export var ambience_fade_duration := 1.0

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

class AmbientCue:
	var audio: AudioStreamPlayer2D
	var last_sound: AudioStream
	var time_remaining := 0.0
	var active := false

var birds := AmbientCue.new()
var bushes := AmbientCue.new()
var crickets := AmbientCue.new()
var ghost_meows := AmbientCue.new()
var drips := AmbientCue.new()
var skitters := AmbientCue.new()
var drips_remaining := 0
var current_background: AudioStream


func _ready() -> void:
	setup_wind()

	for cue in [birds, bushes, crickets, ghost_meows, drips, skitters]:
		cue.audio = AudioStreamPlayer2D.new()
		cue.audio.bus = &"SFX"
		cue.audio.attenuation = 0.0
		cue.audio.max_distance = 1000.0
		cue.audio.panning_strength = ambient_panning_strength
		add_child(cue.audio)
		
	ghost_meows.audio.bus = &"Ghost"
	if AudioServer.get_bus_index(&"Drips") != -1:
		drips.audio.bus = &"Drips"

func _process(delta: float) -> void:
	if not is_instance_valid(player) or not is_instance_valid(day_manager) or not is_instance_valid(warmth_manager):
		return

	update_wind()
	update_outdoor_ambience(delta)
	update_ghost_meows(delta)
	update_drips(delta)
	update_skitters(delta)


func _exit_tree() -> void:
	SfxPlayer.stop_audio(current_background, true, ambience_fade_duration)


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


# OUTDOOR AMBIENCE

func can_play_ambience() -> bool:
	return (
		(day_manager.timer_running or day_manager.is_introduction)
		and not day_manager.is_epilogue
		and not SceneManager.is_changing_scene
	)


func can_play_outdoors() -> bool:
	return (
		can_play_ambience()
		and warmth_manager.current_location == WarmthManager.Location.OUTDOORS
	)


func has_dead_cat() -> bool:
	for cat in cats:
		if is_instance_valid(cat) and not cat.is_alive:
			return true

	return false


func update_ghost_meows(delta: float) -> void:
	update_cue(
		ghost_meows, ghost_meow_sounds,
		can_play_ambience() and has_dead_cat(),
		ghost_meow_interval, ghost_meow_volume_db, delta
	)


func update_outdoor_ambience(delta: float) -> void:
	var outdoors := can_play_outdoors()
	var day := day_manager.current_day
	var winter_day := day_manager.get_calendar().get_winter_day(day)
	var night := day_manager.is_night
	var storm := current_wind_mode in [WindMode.EARLY, WindMode.HEAVY]

	update_cue(
		birds, bird_sounds,
		outdoors and birds_enabled and day >= first_bird_day and winter_day <= last_bird_day and not night,
		Vector2(minimum_bird_interval, maximum_bird_interval),
		bird_volume_db, delta
	)

	update_cue(
		bushes, bush_sounds,
		outdoors and day >= 0,
		bush_interval, bush_volume_db, delta
	)

	update_cue(
		crickets, cricket_sounds,
		outdoors and day >= 0 and winter_day <= last_cricket_day and night and not storm,
		cricket_interval, cricket_volume_db, delta
	)

	var background: AudioStream = null
	var background_volume := calm_outdoor_volume_db

	if outdoors:
		if storm:
			background = heavy_outdoor_sound
			background_volume = heavy_outdoor_volume_db
		elif day >= 0 and winter_day <= last_calm_day:
			background = calm_outdoor_sound

	update_background(background, background_volume)


func update_cue(
	cue: AmbientCue,
	sounds: Array[AudioStream],
	allowed: bool,
	interval: Vector2,
	volume: float,
	delta: float
) -> void:
	if not allowed or sounds.is_empty():
		stop_cue(cue)
		return

	if not cue.active:
		cue.active = true
		cue.time_remaining = random_interval(interval)

	cue.time_remaining -= delta

	if cue.time_remaining > 0.0:
		return

	cue.time_remaining = random_interval(interval)

	if cue.audio.playing:
		return

	play_cue(cue, sounds, volume)


func play_cue(
	cue: AmbientCue,
	sounds: Array[AudioStream],
	volume: float,
	reposition: bool = true
) -> bool:
	var sound := get_random_sound(sounds, cue.last_sound)

	if sound == null:
		return false

	if reposition:
		var distance := randf_range(
			minf(ambient_pan_distance.x, ambient_pan_distance.y),
			maxf(ambient_pan_distance.x, ambient_pan_distance.y)
		)
		var side := -1.0 if randf() < 0.5 else 1.0

		cue.audio.global_position = player.global_position + Vector2(
			side * distance, randf_range(-20.0, 20.0)
		)

	cue.last_sound = sound
	cue.audio.stream = sound
	cue.audio.volume_db = volume
	cue.audio.play()
	return true


# COTTAGE DRIPS

func can_play_indoors() -> bool:
	return (
		can_play_ambience()
		and day_manager.current_day >= 0
		and warmth_manager.current_location == WarmthManager.Location.COTTAGE
	)


func update_skitters(delta: float) -> void:
	update_cue(
		skitters, skitter_sounds,
		can_play_indoors(),
		skitter_interval, skitter_volume_db, delta
	)


func update_drips(delta: float) -> void:
	if not can_play_indoors() or drip_sounds.is_empty():
		stop_cue(drips)
		drips_remaining = 0
		return

	if not drips.active:
		drips.active = true
		drips.time_remaining = random_interval(drip_cluster_interval)

	# Leave actual silence between sounds, even with different clip lengths.
	if drips.audio.playing:
		return

	drips.time_remaining -= delta

	if drips.time_remaining > 0.0:
		return

	var new_cluster := drips_remaining == 0

	if new_cluster:
		var roll := randf()
		drips_remaining = 1 if roll < 0.65 else (2 if roll < 0.93 else 3)

	if not play_cue(drips, drip_sounds, drip_volume_db, new_cluster):
		drips_remaining = 0
		drips.time_remaining = random_interval(drip_cluster_interval)
		return

	drips_remaining -= 1
	drips.time_remaining = random_interval(
		drip_gap_interval if drips_remaining > 0 else drip_cluster_interval
	)


func random_interval(interval: Vector2) -> float:
	return randf_range(minf(interval.x, interval.y), maxf(interval.x, interval.y))


func stop_cue(cue: AmbientCue) -> void:
	if not cue.active:
		return

	cue.active = false

	if cue.audio.playing:
		var fade := cue.audio.create_tween()
		fade.tween_property(cue.audio, "volume_db", -60.0, 0.5)
		fade.tween_callback(cue.audio.stop)


func update_background(sound: AudioStream, volume: float) -> void:
	if sound == current_background:
		if sound == null or SfxPlayer.is_playing(sound):
			return
	else:
		SfxPlayer.stop_audio(current_background, true, ambience_fade_duration)
		current_background = sound

	if sound != null:
		SfxPlayer.play(sound, false, false, ambience_fade_duration, true, volume, 0.0, false, true)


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

	var day := day_manager.get_calendar().get_winter_day(day_manager.current_day)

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
