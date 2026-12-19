extends DaySystem

@export var end_of_day_manager: EndOfDayManager

@export_group("Daytime Music")
@export var daytime_track: AudioStream
@export_range(0, 12, 1) var first_day: int = 0
@export_range(0, 12, 1) var last_day: int = 5
@export_range(-80.0, 12.0, 0.5) var daytime_volume_db: float = -12.0

@export_group("Fading")
@export var introduction_fade_in_duration: float = 5.0
@export var fade_in_duration: float = 0.75
@export var fade_out_duration: float = 0.35

var active_track: AudioStream


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	var desired_track: AudioStream = daytime_track if should_play_daytime_music() else null

	if desired_track == active_track:
		return

	if active_track != null:
		MusicPlayer.stop_audio(
			active_track,
			true,
			fade_out_duration
		)

	active_track = desired_track

	if active_track != null:
		MusicPlayer.stop_audio(active_track)

		var duration := (
			introduction_fade_in_duration
			if day_manager.is_introduction
			else fade_in_duration
		)

		MusicPlayer.play(
			active_track,
			true,
			false,
			duration,
			true,
			daytime_volume_db,
			0.0,
			false,
			true
		)


func should_play_daytime_music() -> bool:
	if not is_instance_valid(day_manager) or daytime_track == null:
		return false

	if SceneManager.is_changing_scene:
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
		and day_manager.game_state != Stats.GameState.DEAD
		and day_manager.game_state != Stats.GameState.WON
	)


func _exit_tree() -> void:
	if not is_instance_valid(MusicPlayer):
		return

	if active_track != null:
		MusicPlayer.stop_audio(active_track)

	if daytime_track != null and daytime_track != active_track:
		MusicPlayer.stop_audio(daytime_track)
