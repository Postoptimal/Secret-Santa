extends InteractableArea
class_name CatInteraction

signal cat_fed(food: ItemResource)

enum VocalMood { NORMAL, ANGRY, SAD }

@export_group("Audio")
@export var purring_sound: AudioStream
@export var normal_meows: Array[AudioStream] = []
@export var angry_sound: AudioStream
@export var sad_meows: Array[AudioStream] = []
@export var feeding_sound: AudioStream

@export_group("Audio Volume")
@export var purring_volume_db := -12.0
@export var meowing_volume_db := -10.0
@export var angry_volume_db := -8.0
@export var sad_volume_db := -10.0
@export var feeding_volume_db := -15.0

@export_group("Vocalisation")
@export var normal_interval := Vector2(25.0, 45.0)
@export var angry_interval := Vector2(12.0, 20.0)
@export var sad_interval := Vector2(6.0, 12.0)
@export var angry_hunger_threshold := 3
@export var purr_fade_duration := 0.3

@export_group("Proximity Vocalisation")
@export var greeting_distance := 32.0
@export_range(0.0, 1.0, 0.05) var greeting_chance := 0.25

@onready var cat: Cat = get_parent() as Cat
@onready var vocal_audio: AudioStreamPlayer2D = $VocalAudio

var vocal_delay := 0.0
var last_mood := -1
var sophia_in_range := false
var fade_tween: Tween


func _ready() -> void:
	super._ready()
	vocal_audio.finished.connect(_on_vocal_finished)
	cat.cat_starved.connect(stop_vocal)


func _process(delta: float) -> void:
	if get_tree().paused:
		return

	var entered_range := update_proximity()

	if not can_play_cat_audio():
		stop_vocal()
		last_mood = -1
		return

	if cat.is_being_petted or fade_tween != null:
		return

	var mood := get_vocal_mood()

	if mood != last_mood:
		stop_vocal()
		last_mood = mood
		reset_vocal_delay()

	if vocal_audio.playing:
		return

	vocal_delay -= delta

	if (entered_range and randf() < greeting_chance) or vocal_delay <= 0.0:
		play_mood_vocalisation(mood)
		reset_vocal_delay()


func update_proximity() -> bool:
	var in_range := false

	if is_instance_valid(cat) and is_instance_valid(cat.sanity_manager):
		var player := cat.sanity_manager.get_parent() as Node2D

		if player != null:
			in_range = cat.global_position.distance_to(player.global_position) <= greeting_distance

	var entered_range := in_range and not sophia_in_range
	sophia_in_range = in_range

	return entered_range


func can_play_cat_audio() -> bool:
	if not is_instance_valid(cat):
		return false

	if not cat.is_available() or not cat.is_visible_in_tree():
		return false

	var day := cat.day_manager

	if day == null or day.is_introduction:
		return false

	return (
		day.get_world_stats().get_value_of(Stats.GAME_STATE) == Stats.GameState.PLAYING
		and (day.timer_running or day.is_epilogue)
	)


func get_vocal_mood() -> int:
	var hunger: int = cat.get_hunger()
	var critical := maxi(1, GameBalance.get_active().cats.starvation_days - 1)

	if hunger >= critical:
		return VocalMood.SAD

	if hunger >= angry_hunger_threshold:
		return VocalMood.ANGRY

	return VocalMood.NORMAL


func reset_vocal_delay() -> void:
	var intervals: Array[Vector2] = [
		normal_interval,
		angry_interval,
		sad_interval
	]

	var interval := intervals[get_vocal_mood()]

	vocal_delay = randf_range(
		minf(interval.x, interval.y),
		maxf(interval.x, interval.y)
	)


func play_mood_vocalisation(mood: int) -> void:
	match mood:
		VocalMood.NORMAL:
			play_random_vocal(normal_meows, meowing_volume_db)
		VocalMood.ANGRY:
			play_vocal(angry_sound, angry_volume_db)
		VocalMood.SAD:
			play_random_vocal(sad_meows, sad_volume_db)


func play_random_vocal(sounds: Array[AudioStream], volume: float) -> void:
	var available: Array[AudioStream] = []

	for sound in sounds:
		if sound != null:
			available.append(sound)

	if available.is_empty():
		stop_vocal()
	else:
		play_vocal(available.pick_random(), volume)


func play_vocal(sound: AudioStream, volume: float) -> void:
	stop_vocal()

	if sound == null:
		return

	vocal_audio.stream = sound
	vocal_audio.volume_db = volume
	vocal_audio.play()


func stop_vocal() -> void:
	if fade_tween != null:
		fade_tween.kill()
		fade_tween = null

	vocal_audio.stop()


func stop_purring() -> void:
	if not vocal_audio.playing:
		return

	fade_tween = create_tween()
	fade_tween.tween_property(vocal_audio, "volume_db", -60.0, purr_fade_duration)
	fade_tween.tween_callback(finish_purr_fade)


func finish_purr_fade() -> void:
	fade_tween = null
	vocal_audio.stop()


func _on_vocal_finished() -> void:
	if (
		cat.is_being_petted
		and purring_sound != null
		and vocal_audio.stream == purring_sound
		and can_play_cat_audio()
	):
		vocal_audio.play()


func can_interact(inventory_node: Inventory) -> bool:
	if not super.can_interact(inventory_node):
		return false

	if cat == null or not cat.is_available() or cat.is_being_petted:
		return false

	var day := cat.day_manager

	if day == null or inventory_node == null:
		return false

	if day.is_epilogue:
		return inventory_node.is_empty()

	if not day.timer_running:
		return false

	if inventory_node.is_empty():
		return day.remaining_time >= GameBalance.get_active().activities.petting_duration

	var held_item := inventory_node.get_top_item()

	return held_item != null and held_item.edible_by_cats


func _on_interact(inventory_node: Inventory) -> void:
	if inventory_node.is_empty():
		pet_cat(inventory_node)
	else:
		feed_cat(inventory_node)


func feed_cat(inventory_node: Inventory) -> void:
	var food_instance := inventory_node.take_top_instance()

	if food_instance == null:
		return

	if not cat.register_meal():
		inventory_node.add_item_instance(food_instance)
		return

	var food := food_instance.definition

	if cat.sanity_manager != null:
		cat.sanity_manager.change_sanity(food.sanity_on_feeding_cat)

	last_mood = VocalMood.NORMAL
	play_mood_vocalisation(last_mood)
	reset_vocal_delay()

	if feeding_sound != null:
		SfxPlayer.play(feeding_sound, false, false, 0.5, false, feeding_volume_db)

	cat_fed.emit(food)
	print(cat.cat_id, " ate: ", food.name)


func pet_cat(inventory_node: Inventory) -> void:
	var player := inventory_node.get_parent()

	if not player.start_activity(&"petting"):
		return

	cat.is_being_petted = true
	cat.set_movement_enabled(false)

	play_vocal(purring_sound, purring_volume_db)

	await get_tree().create_timer(
		GameBalance.get_active().activities.petting_duration,
		false
	).timeout

	stop_purring()

	if cat.is_alive:
		cat.register_petting()
		cat.set_movement_enabled(true)

	cat.is_being_petted = false
	player.finish_activity()
	reset_vocal_delay()
