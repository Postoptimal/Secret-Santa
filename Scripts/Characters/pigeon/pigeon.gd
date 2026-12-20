extends InteractableArea
class_name Pigeon

signal hunted

enum State {
	FLYING_IN,
	IDLE,
	FLYING_OUT,
	DEAD
}

@export var corpse_item: ItemResource
@export var fly_speed := 120.0
@export var idle_duration := 5.0
@export var killing_duration := 1.0
@export var screen_margin := 24.0
@export var art_faces_right := true
@export_group("Audio")
@export var hit_sound: AudioStream
@export var hit_volume_db := -12.0
@export var idle_sound: AudioStream
@export var idle_volume_db := -12.0
@export var fly_in_sound: AudioStream
@export var fly_in_volume_db := -12.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

var state := State.FLYING_IN
var day_manager: DayManager
var items_parent: Node2D
var landing_position: Vector2
var flight_direction := 1.0
var idle_remaining := 0.0


func _ready() -> void:
	super._ready()
	enabled = false
	required_item_id = &"axe"
	outline_nodes = [sprite]
	set_physics_process(false)


func begin_flight(start: Vector2, landing: Vector2) -> bool:
	if corpse_item == null or not is_instance_valid(items_parent):
		return false

	for animation in [&"fly", &"idle", &"dead"]:
		if not sprite.sprite_frames.has_animation(animation) or sprite.sprite_frames.get_frame_count(animation) == 0:
			push_warning("Pigeon: missing animation '%s'." % animation)
			return false

	global_position = start
	landing_position = landing
	flight_direction = 1.0 if landing.x >= start.x else -1.0
	sprite.flip_h = flight_direction < 0.0 if art_faces_right else flight_direction > 0.0

	state = State.FLYING_IN
	z_index = 6
	sprite.play(&"fly")
	play_pigeon_sound(fly_in_sound, fly_in_volume_db)
	set_physics_process(true)
	return true


func _physics_process(delta: float) -> void:
	match state:
		State.FLYING_IN:
			global_position = global_position.move_toward(
				landing_position, fly_speed * delta
			)
			if global_position.is_equal_approx(landing_position):
				state = State.IDLE
				z_index = 0
				idle_remaining = idle_duration
				enabled = true
				sprite.play(&"idle")
				play_pigeon_sound(idle_sound, idle_volume_db)

		State.IDLE:
			idle_remaining -= delta
			if idle_remaining <= 0.0:
				state = State.FLYING_OUT
				enabled = false
				z_index = 6
				sprite.play(&"fly")

		State.FLYING_OUT:
			global_position.x += flight_direction * fly_speed * delta
			var screen_position := get_canvas_transform() * global_position

			# Test against the current camera, not where the camera was on arrival.
			if not get_viewport_rect().grow(screen_margin).has_point(screen_position):
				queue_free()


func can_interact(inventory_node: Inventory) -> bool:
	if state != State.IDLE or not super.can_interact(inventory_node):
		return false

	if day_manager == null or not day_manager.timer_running:
		return false

	if day_manager.game_state != Stats.GameState.PLAYING:
		return false

	var player = inventory_node.get_parent()
	return not player.activity_active and player.statistic_list.get_value_of("canmove") == true


func _on_interact(inventory_node: Inventory) -> void:
	var player = inventory_node.get_parent()

	if not player.start_activity(&"chopping"):
		return

	state = State.DEAD
	enabled = false
	set_physics_process(false)
	sprite.play(&"dead")
	hunted.emit()

	play_pigeon_sound(hit_sound, hit_volume_db)

	await get_tree().create_timer(killing_duration, false).timeout

	if is_instance_valid(player) and player.activity_animation == &"chopping":
		player.finish_activity()

	spawn_corpse(inventory_node)


func play_pigeon_sound(sound: AudioStream, volume_db: float) -> void:
	if sound != null:
		SfxPlayer.play(sound, false, false, 0.5, false, volume_db, 0.0, false, false, &"SFX")


func spawn_corpse(inventory_node: Inventory) -> void:
	var scene := corpse_item.world_scene
	if scene == null:
		scene = inventory_node.default_item_scene

	if scene == null:
		push_warning("Pigeon: missing world item scene.")
		return

	var spawned := scene.instantiate()
	var item := spawned as ItemNode
	if item == null:
		spawned.free()
		return

	# Use the last frame of the dead animation for the carryable item.
	var body := corpse_item.duplicate() as ItemResource
	var frames := sprite.sprite_frames
	body.texture = frames.get_frame_texture(&"dead", frames.get_frame_count(&"dead") - 1)

	item.item_resource = body
	item.item_instance = ItemInstance.new(body)
	item.item_instance.mark_moved()
	items_parent.add_child(item)
	item.global_position = global_position
	item.sprite_2d.flip_h = sprite.flip_h

	queue_free()
