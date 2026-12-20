extends InteractableArea
class_name CatInteraction

signal cat_fed(food: ItemResource)

enum VocalMood {
	NORMAL,
	ANGRY,
	SAD
}

@export_group("Audio")
@export var purring_sound: AudioStream
@export var normal_meows: Array[AudioStream] = []
@export var angry_sound: AudioStream
@export var sad_meows: Array[AudioStream] = []
@export var feeding_sound: AudioStream
@export var cat_chop_sound: AudioStream

@export_group("Audio Volume")
@export var purring_volume_db: float = -12.0
@export var meowing_volume_db: float = -12.0
@export var angry_volume_db: float = -10.0
@export var sad_volume_db: float = -12.0
@export var feeding_volume_db: float = -15.0

@export var cat_chop_volume_db := -12.0

@export_group("Vocalisation")
@export var normal_interval: Vector2 = Vector2(25.0, 45.0)
@export var angry_interval: Vector2 = Vector2(12.0, 20.0)
@export var sad_interval: Vector2 = Vector2(6.0, 12.0)
@export var angry_hunger_threshold: int = 3
@export var purr_fade_duration: float = 0.3

@export_group("Proximity Vocalisation")
@export var greeting_distance: float = 32.0
@export_range(0.0, 1.0, 0.05) var greeting_chance: float = 0.25
@export_range(0.0, 1.0, 0.05) var affectionate_meow_chance := 0.50

@export_group("Hearth Purring")
@export_range(0.0, 1.0, 0.05) var hearth_purr_chance := 0.5
@export var hearth_purr_volume_db := -22.0

@export_group("Cat Survival")
@export var corpse_item: ItemResource = preload("res://Resources/Items/raw_cat.tres")
@export_range(0.1, 5.0, 0.1) var killing_duration := 1.0

@onready var cat: Cat = get_parent() as Cat
@onready var vocal_audio: AudioStreamPlayer2D = $VocalAudio

@export_group("Blood")
@export var blood_layer: TileMapLayer
@export var blood_source_id := 0
@export var blood_atlas_coords := Vector2i(0, 0)

var vocal_delay: float = 0.0
var last_mood: int = -1
var purring_active: bool = false
var fade_tween: Tween

var sophia_in_range: bool = false
var rest_sleeping := false
var pending_rest_purr := false
var chair_meow_pending := false


func _ready() -> void:
	super._ready()

	vocal_audio.finished.connect(_on_vocal_finished)
	cat.cat_died.connect(stop_vocal)
	cat.chair_visited.connect(_on_chair_visited)


func _process(delta: float) -> void:
	if get_tree().paused:
		return

	var entered_range := update_proximity()

	if not can_play_cat_audio():
		stop_vocal()
		last_mood = -1
		rest_sleeping = false
		pending_rest_purr = false
		chair_meow_pending = false
		return

	if cat.is_being_petted or purring_active:
		rest_sleeping = false
		pending_rest_purr = false
		chair_meow_pending = false
		return

	if fade_tween != null:
		return

	var mood := get_vocal_mood()

	if mood != last_mood:
		stop_vocal()
		last_mood = mood
		reset_vocal_delay()

	if chair_meow_pending:
		chair_meow_pending = false

		if not sad_meows.is_empty():
			play_vocal(sad_meows[0], sad_volume_db)

		reset_vocal_delay()

	if update_rest_purring(mood) or vocal_audio.playing:
		return

	vocal_delay -= delta

	if (entered_range and randf() < greeting_chance) or vocal_delay <= 0.0:
		play_mood_vocalisation(mood)
		reset_vocal_delay()


func _on_chair_visited() -> void:
	chair_meow_pending = true


func update_rest_purring(mood: int) -> bool:
	var sleeping := (
		cat.is_sleeping_at_rest_spot()
		and mood == VocalMood.NORMAL
	)

	if sleeping != rest_sleeping:
		rest_sleeping = sleeping
		pending_rest_purr = false
		reset_vocal_delay()

		# Let the chair arrival meow finish before the purr.
		if not sleeping or not cat.chair_occupied:
			stop_vocal()

		if sleeping:
			pending_rest_purr = cat.chair_occupied or randf() < hearth_purr_chance

	if sleeping and pending_rest_purr and not vocal_audio.playing:
		pending_rest_purr = false
		play_vocal(purring_sound, hearth_purr_volume_db)

	return sleeping


func update_proximity() -> bool:
	if not is_instance_valid(cat):
		sophia_in_range = false
		return false

	if not is_instance_valid(cat.sanity_manager):
		sophia_in_range = false
		return false

	var player := cat.sanity_manager.get_parent() as Node2D

	if player == null:
		sophia_in_range = false
		return false

	var currently_in_range: bool = (
		cat.global_position.distance_to(player.global_position)
		<= greeting_distance
	)

	var entered_range: bool = (
		currently_in_range
		and not sophia_in_range
	)

	sophia_in_range = currently_in_range

	return entered_range


func can_play_cat_audio() -> bool:
	if not is_instance_valid(cat):
		return false

	if not cat.is_available():
		return false

	if not cat.is_visible_in_tree():
		return false

	if cat.day_manager == null:
		return false

	if cat.day_manager.is_introduction:
		return false

	if cat.day_manager.get_world_stats().get_value_of(
		Stats.GAME_STATE
	) != Stats.GameState.PLAYING:
		return false

	return (
		cat.day_manager.timer_running
		or cat.day_manager.is_epilogue
	)


func get_vocal_mood() -> int:
	var hunger: int = cat.get_hunger()

	var critical_hunger: int = maxi(
		1,
		GameBalance.get_active().cats.starvation_days - 1
	)

	if hunger >= critical_hunger:
		return VocalMood.SAD

	if hunger >= angry_hunger_threshold:
		return VocalMood.ANGRY

	return VocalMood.NORMAL


func reset_vocal_delay() -> void:
	var interval: Vector2 = normal_interval

	match get_vocal_mood():
		VocalMood.ANGRY:
			interval = angry_interval

		VocalMood.SAD:
			interval = sad_interval

	vocal_delay = randf_range(
		minf(interval.x, interval.y),
		maxf(interval.x, interval.y)
	)


func play_mood_vocalisation(mood: int) -> void:
	match mood:
		VocalMood.NORMAL:
			play_random_vocal(normal_meows, meowing_volume_db)

			if sophia_in_range and vocal_audio.playing and randf() < affectionate_meow_chance:
				cat.play_affection_hearts()

		VocalMood.ANGRY:
			play_vocal(
				angry_sound,
				angry_volume_db
			)

		VocalMood.SAD:
			play_random_vocal(
				sad_meows,
				sad_volume_db
			)


func play_random_vocal(
	sounds: Array[AudioStream],
	volume: float
) -> void:
	var available_sounds: Array[AudioStream] = []

	for sound in sounds:
		if sound != null:
			available_sounds.append(sound)

	if available_sounds.is_empty():
		return

	play_vocal(
		available_sounds.pick_random(),
		volume
	)


func play_vocal(
	sound: AudioStream,
	volume: float
) -> void:
	if sound == null:
		return

	stop_vocal()

	vocal_audio.stream = sound
	vocal_audio.volume_db = volume
	vocal_audio.play()


func start_purring() -> void:
	stop_vocal()

	if purring_sound == null:
		return

	purring_active = true

	vocal_audio.stream = purring_sound
	vocal_audio.volume_db = purring_volume_db
	vocal_audio.play()


func stop_purring() -> void:
	purring_active = false

	if not vocal_audio.playing:
		return

	if fade_tween != null:
		fade_tween.kill()

	fade_tween = create_tween()

	fade_tween.tween_property(
		vocal_audio,
		"volume_db",
		-60.0,
		purr_fade_duration
	)

	fade_tween.tween_callback(finish_purr_fade)


func finish_purr_fade() -> void:
	fade_tween = null
	vocal_audio.stop()


func stop_vocal() -> void:
	purring_active = false

	if fade_tween != null:
		fade_tween.kill()
		fade_tween = null

	vocal_audio.stop()


func _on_vocal_finished() -> void:
	if (
		purring_active
		and cat.is_being_petted
		and can_play_cat_audio()
	):
		vocal_audio.play()


func can_interact(inventory_node: Inventory) -> bool:
	if not super.can_interact(inventory_node):
		return false

	if not is_instance_valid(cat) or inventory_node == null:
		return false

	if cat.day_manager == null or not cat.day_manager.timer_running:
		return false

	if not cat.is_alive:
		return (
			not cat.day_manager.is_epilogue
			and cat.can_collect_corpse()
			and inventory_node.can_hold(corpse_item)
		)

	if cat.is_missing or not cat.is_visible_in_tree():
		return false

	if cat.is_being_petted:
		return false

	if inventory_node.is_empty():
		return cat.day_manager.remaining_time >= GameBalance.get_active().activities.petting_duration

	if has_axe(inventory_node):
		return (
			cat.day_manager.current_day >= 5
			and not cat.day_manager.is_epilogue
		)
	
	var held_item := inventory_node.get_top_item()

	return (
		held_item != null
		and held_item.edible_by_cats
		and not cat.has_eaten_today()
	)


func has_axe(inventory_node: Inventory) -> bool:
	if inventory_node == null:
		return false

	var held_item := inventory_node.get_top_item()
	return held_item != null and held_item.item_id == &"axe"


func is_horror_interaction(inventory_node: Inventory) -> bool:
	return not cat.is_alive or has_axe(inventory_node)


func _on_interact(inventory_node: Inventory) -> void:
	if not cat.is_alive:
		cat.collect_corpse(inventory_node, corpse_item)
	elif has_axe(inventory_node):
		kill_cat(inventory_node)
	elif inventory_node.is_empty():
		pet_cat(inventory_node)
	else:
		feed_cat(inventory_node)


func kill_cat(inventory_node: Inventory) -> void:
	var player = inventory_node.get_parent()

	if not player.start_activity(&"chopping"):
		return

	var blood_position := cat.global_position

	if cat.kill_for_food():
		spawn_blood(blood_position)
		play_cat_chop()

	await get_tree().create_timer(
		killing_duration,
		false
	).timeout

	if is_instance_valid(player) and player.activity_animation == &"chopping":
		player.finish_activity()

func feed_cat(inventory_node: Inventory) -> void:
	var food_instance := inventory_node.take_top_instance()

	if food_instance == null:
		return

	if not cat.register_meal():
		inventory_node.add_item_instance(food_instance)
		return

	var food := food_instance.definition

	if cat.sanity_manager != null:
		cat.sanity_manager.change_sanity(
			food.sanity_on_feeding_cat
		)

	stop_vocal()

	last_mood = VocalMood.NORMAL

	play_random_vocal(
		normal_meows,
		meowing_volume_db
	)

	reset_vocal_delay()

	if feeding_sound != null:
		SfxPlayer.play(
			feeding_sound,
			false,
			false,
			0.5,
			false,
			feeding_volume_db
		)

	cat_fed.emit(food)

	print(cat.cat_id, " ate: ", food.name)


func pet_cat(inventory_node: Inventory) -> void:
	var player := inventory_node.get_parent()

	if not player.start_activity(&"petting"):
		return

	cat.is_being_petted = true
	cat.set_movement_enabled(false)

	start_purring()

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


func spawn_blood(world_position: Vector2) -> void:
	if not is_instance_valid(blood_layer):
		return

	var cell := blood_layer.local_to_map(
		blood_layer.to_local(world_position)
	)

	blood_layer.set_cell(
		cell,
		blood_source_id,
		blood_atlas_coords
	)

func play_cat_chop() -> void:
	if cat_chop_sound == null:
		return

	var audio := AudioStreamPlayer2D.new()

	audio.stream = cat_chop_sound
	audio.bus = &"Ghost"
	audio.volume_db = cat_chop_volume_db

	add_child(audio)

	audio.finished.connect(audio.queue_free)
	audio.play()
