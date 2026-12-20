extends Node2D

@export_group("References")
@export var fisherman: Fisherman
@export var phantom_branko: AnimatedSprite2D
@export var warmth_manager: WarmthManager
@export var catch_point: Marker2D
@export var items_parent: Node2D
@export var catch_sound: AudioStreamPlayer2D

@export_group("Fish")
@export var item_scene: PackedScene
@export var good_fish: ItemResource
@export var rotten_fish: ItemResource
@export_range(0.0, 1.0, 0.01) var rotten_chance: float = 0.5
@export var catch_distance: float = 56.0

var last_catch_day: int = -1
var phantom_has_caught: bool = false


func _process(_delta: float) -> void:
	var day_manager := warmth_manager.day_manager
	var player := warmth_manager.get_parent() as Node2D

	if not day_manager.is_regular_day or not day_manager.timer_running:
		return

	if day_manager.game_state != Stats.GameState.PLAYING:
		return

	if warmth_manager.current_location != WarmthManager.Location.OUTDOORS:
		return

	# Regular Branko.
	if last_catch_day != day_manager.current_day and fisherman.get_state_name() == &"fishing":
		if player.global_position.distance_to(fisherman.global_position) <= catch_distance:
			spawn_fish(fisherman.global_position)
			last_catch_day = day_manager.current_day

	# Phantom Branko.
	if phantom_has_caught:
		return

	var fishing_animation: StringName = phantom_branko.get("fishing_animation")
	var distance := maxf(
		catch_distance,
		float(phantom_branko.get("fishing_disappear_distance")) + 8.0
	)

	for phantom in phantom_branko.get("phantoms"):
		var sprite: AnimatedSprite2D = phantom.sprite

		if not is_instance_valid(sprite):
			continue

		if sprite.animation != fishing_animation:
			continue

		if phantom.vanishing >= 0.0:
			continue

		if player.global_position.distance_to(sprite.global_position) <= distance:
			spawn_fish(sprite.global_position)
			phantom_has_caught = true
			return


func spawn_fish(sound_position: Vector2) -> void:
	var fish := rotten_fish if randf() < rotten_chance else good_fish

	var item := item_scene.instantiate() as ItemNode

	item.item_resource = fish
	item.item_instance = ItemInstance.new(fish)
	item.item_instance.mark_moved()

	items_parent.add_child(item)
	item.global_position = catch_point.global_position

	catch_sound.global_position = sound_position
	catch_sound.play()
