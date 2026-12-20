extends DaySystem

const PhantomController = preload("res://Scripts/Characters/Fisherman/phantom_branko.gd")

@export var end_of_day_manager: EndOfDayManager

@export_group("Daytime Music")
@export var daytime_track: AudioStream
@export_range(0, 12, 1) var first_day: int = 0
@export_range(0, 12, 1) var last_day: int = 5
@export_range(-80.0, 12.0, 0.5) var daytime_volume_db: float = -12.0

@export_group("Nighttime Music")
@export var nighttime_track: AudioStream
@export_range(-80.0, 12.0, 0.5) var nighttime_volume_db := -16.0

@export_group("Branko")
@export var fisherman: Fisherman
@export var phantom_branko: PhantomController
@export_range(0.0, 1.0, 0.01) var phantom_motif_chance := 0.25
@export var dining_table: DiningTable
@export var branko_motif: AudioStream
@export var branko_motif_volume_db := -16.0
@export var dinner_track: AudioStream
@export var dinner_volume_db := -16.0

@export_group("Branko's Belongings")
@export var unfinished_flute: ReadableObject
@export var ghost_motif_objects: Array[InteractableArea] = []
@export var ghost_motif_volume_db := -16.0
@export var flute_uses_ghost_after_disappearance := true
@export var flute_ghost_start_day := 5

@export_group("Fading")
@export var introduction_fade_in_duration: float = 5.0
@export var fade_in_duration: float = 0.75
@export var fade_out_duration: float = 0.35
@export var motif_fade_in_duration := 0.3
@export var resume_fade_in_duration := 0.75

var active_track: AudioStream
var active_motif: AudioStream
var motif_volume_db: float
var motif_bus: StringName
var motif_day: int
var motif_delay: float
var motif_started := false
var dinner_playing := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	if is_instance_valid(fisherman):
		fisherman.conversation_started.connect(_on_branko_conversation)

	if is_instance_valid(phantom_branko):
		phantom_branko.phantom_vanished.connect(_on_phantom_vanished)

	if is_instance_valid(dining_table):
		dining_table.food_eaten.connect(_on_food_eaten)

	if is_instance_valid(unfinished_flute):
		unfinished_flute.first_read.connect(_on_flute_read)

	for object in ghost_motif_objects:
		if is_instance_valid(object) and not object.interacted.is_connected(_on_ghost_object_interacted):
			object.interacted.connect(_on_ghost_object_interacted)


func _process(delta: float) -> void:
	if not can_play_music():
		stop_motif()
		if active_track != null:
			MusicPlayer.stop_audio(active_track, true, fade_out_duration)
			active_track = null
		return

	var desired_track := get_desired_background_track()

	if active_track != null and active_track != desired_track:
		MusicPlayer.stop_audio(active_track, active_motif == null, fade_out_duration)
		active_track = null

	if active_motif != null:
		if motif_day != day_manager.current_day:
			finish_motif()
		elif not motif_started:
			motif_delay -= delta
			if motif_delay <= 0.0:
				start_motif()
		elif not MusicPlayer.is_playing(active_motif):
			finish_motif()

		if active_motif != null:
			return

	if desired_track == active_track:
		return

	active_track = desired_track
	var duration := (
		introduction_fade_in_duration
		if day_manager.is_introduction
		else fade_in_duration
	)

	# Let the old background finish its fade instead of cutting it off
	# with a single-play call. Clear any earlier instance of the new track.
	MusicPlayer.stop_audio(active_track)
	MusicPlayer.play(active_track, false, false, duration, true, get_background_volume(active_track), 0.0, false, true)


func _on_branko_conversation(during_dinner: bool) -> void:
	if not during_dinner:
		play_branko_motif()


func _on_food_eaten(_food: ItemResource) -> void:
	if day_manager.is_night and dining_table.is_branko_at_table():
		play_motif(dinner_track, dinner_volume_db, true)


func _on_flute_read() -> void:
	if not is_instance_valid(day_manager):
		return

	var ghost := (
		flute_uses_ghost_after_disappearance
		and day_manager.current_day >= flute_ghost_start_day
	)
	play_branko_motif(ghost)


func _on_phantom_vanished(is_fishing: bool) -> void:
	if is_fishing or phantom_motif_chance >= 1.0 or randf() < phantom_motif_chance:
		play_branko_motif(true)


func _on_ghost_object_interacted(_inventory: Inventory) -> void:
	play_branko_motif(true)


func play_branko_motif(ghost: bool = false) -> void:
	play_motif(
		branko_motif,
		ghost_motif_volume_db if ghost else branko_motif_volume_db,
		false,
		&"Ghost" if ghost else &""
	)


func play_motif(
	track: AudioStream,
	volume_db: float,
	is_dinner: bool = false,
	bus: StringName = &""
) -> void:
	if track == null or not can_play_music():
		return

	if dinner_playing and not is_dinner:
		return

	if active_motif == null:
		motif_delay = 0.0
		if active_track != null:
			MusicPlayer.pause_audio(active_track, fade_out_duration)
			motif_delay = fade_out_duration
	else:
		MusicPlayer.stop_audio(active_motif)
		if motif_started:
			motif_delay = 0.0

	active_motif = track
	motif_volume_db = volume_db
	motif_bus = bus
	motif_day = day_manager.current_day
	motif_started = false
	dinner_playing = is_dinner

	if motif_delay <= 0.0:
		start_motif()


func start_motif() -> void:
	motif_started = true

	# Keep the paused music player alive and play the motif on a separate one.
	MusicPlayer.play(active_motif, false, false, motif_fade_in_duration, true, motif_volume_db, 0.0, false, false, motif_bus)


func finish_motif() -> void:
	stop_motif()

	if active_track != null:
		MusicPlayer.resume_audio(active_track, get_background_volume(active_track), resume_fade_in_duration)


func stop_motif() -> void:
	if active_motif != null:
		MusicPlayer.stop_audio(active_motif)

	active_motif = null
	motif_started = false
	dinner_playing = false
	motif_delay = 0.0


func can_play_music() -> bool:
	return (
		is_instance_valid(day_manager)
		and not SceneManager.is_changing_scene
		and day_manager.game_state != Stats.GameState.DEAD
		and day_manager.game_state != Stats.GameState.WON
	)


func get_desired_background_track() -> AudioStream:
	if day_manager.is_regular_day and day_manager.is_night:
		return nighttime_track

	return daytime_track if should_play_daytime_music() else null


func get_background_volume(track: AudioStream) -> float:
	return nighttime_volume_db if track == nighttime_track else daytime_volume_db


func should_play_daytime_music() -> bool:
	if not can_play_music() or daytime_track == null:
		return false

	if day_manager.is_introduction:
		if not is_instance_valid(end_of_day_manager):
			return false

		if not end_of_day_manager.introduction_finished:
			return false

	return (
		day_manager.current_day >= first_day
		and day_manager.current_day <= last_day
		and not day_manager.is_night
	)


func _exit_tree() -> void:
	if not is_instance_valid(MusicPlayer):
		return

	stop_motif()

	if active_track != null:
		MusicPlayer.stop_audio(active_track)

	if daytime_track != null and daytime_track != active_track:
		MusicPlayer.stop_audio(daytime_track)

	if nighttime_track != null and nighttime_track != active_track:
		MusicPlayer.stop_audio(nighttime_track)
