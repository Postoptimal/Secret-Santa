extends CharacterBody2D
class_name Cat

signal cat_starved
signal cat_died
signal cat_ate
signal cat_petted
signal chair_visited

@export_group("Survival")
@export var day_manager: DayManager
@export var sanity_manager: SanityManager

@export_group("Identity")
@export var cat_id: StringName
@export var cat_name: String
@export var cat_sprite_frames: SpriteFrames

@export_group("Movement")
@export var walk_speed: float = 25.0
@export var wander_radius: float = 64.0
@export var minimum_idle_time: float = 2.0
@export var maximum_idle_time: float = 6.0
@export_range(0.1, 5.0, 0.1) var stuck_time := 1.0

@export_group("Hearth Resting")
@export var hearth: Hearth
@export var hearth_rest_spot: Marker2D
@export_range(0.0, 1.0, 0.05) var hearth_rest_chance := 0.5
@export var hearth_rest_duration := Vector2(8.0, 14.0)

@export_group("Empty Chair")
@export var empty_chair_spot: Marker2D
@export var empty_chair_seat: Marker2D
@export_range(0.0, 1.0, 0.05) var chair_visit_chance := 0.15
@export var chair_z_index := 0

@export_group("Affection")
@export var petting_hearts: AffectionParticles

@onready var animated_sprite_2d: AnimatedSprite2D = $AnimatedSprite2D
@onready var hunger: StatisticNumber = $StatisticList/Hunger
@onready var navigation_agent: NavigationAgent2D = $NavigationAgent2D

var is_alive: bool = true
var movement_enabled: bool = true

var home_position: Vector2
var idle_time_remaining: float = 0.0
var is_walking: bool = true
var blocked_time := 0.0

var last_eaten_day: int = -1
var last_evaluated_day: int = -1
var last_petted_day: int = -1
var pettings_today: int = 0
var is_being_petted: bool = false
var is_missing: bool = false
var corpse_collected := false
var default_sprite_transform: Transform2D

var visiting_chair := false
var chair_occupied := false
var chair_return_position: Vector2
var chair_previous_z_index: int


func _ready() -> void:
	default_sprite_transform = animated_sprite_2d.transform
	cat_name = GameData.get_cat_name(cat_id, cat_name)

	if cat_sprite_frames != null:
		animated_sprite_2d.sprite_frames = cat_sprite_frames

	home_position = global_position

	start_idle()

	hunger.statistic_changed.connect(_on_hunger_changed)
	hunger.statistic_value = 0.0


func _physics_process(delta: float) -> void:
	if not is_alive or not movement_enabled:
		velocity = Vector2.ZERO
		return

	if chair_occupied and not is_empty_chair_available():
		leave_chair()
		start_idle()

	if is_walking:
		update_movement(delta)
		return

	if is_sleeping_at_rest_spot() != (animated_sprite_2d.animation == &"sleep"):
		start_idle()

	idle_time_remaining -= delta

	if idle_time_remaining <= 0.0:
		start_walking()


func start_idle() -> void:
	visiting_chair = false
	is_walking = false
	velocity = Vector2.ZERO

	if not is_alive:
		play_animation(&"dead")
		return

	var sleeping := is_sleeping_at_rest_spot()
	var duration := (
		hearth_rest_duration
		if sleeping
		else Vector2(minimum_idle_time, maximum_idle_time)
	)

	idle_time_remaining = randf_range(duration.x, duration.y)
	play_animation(&"sleep" if sleeping else &"idle")


func start_walking() -> void:
	if NavigationServer2D.map_get_iteration_id(navigation_agent.get_navigation_map()) == 0:
		return

	leave_chair()
	visiting_chair = should_visit_empty_chair()
	var target_position: Vector2

	if visiting_chair:
		target_position = empty_chair_spot.global_position

	elif can_rest_at_hearth() and not is_resting_at_hearth() and randf() < hearth_rest_chance:
		target_position = hearth_rest_spot.global_position

	else:
		var direction := Vector2.RIGHT.rotated(randf() * TAU)
		var distance := randf_range(wander_radius * 0.25, wander_radius)
		target_position = home_position + direction * distance

	navigation_agent.target_position = target_position
	blocked_time = 0.0
	is_walking = true

	play_animation(&"walk")


func is_empty_chair_available() -> bool:
	return (
		is_available()
		and is_instance_valid(day_manager)
		and day_manager.current_day >= 5
		and day_manager.current_day <= 8
		and is_instance_valid(empty_chair_spot)
	)


func should_visit_empty_chair() -> bool:
	return (
		is_empty_chair_available()
		and global_position.distance_to(empty_chair_spot.global_position) > 8.0
		and randf() < chair_visit_chance
	)


func arrive_at_empty_chair() -> void:
	if not is_empty_chair_available():
		return

	if global_position.distance_to(empty_chair_spot.global_position) > 8.0:
		return

	if is_instance_valid(empty_chair_seat):
		chair_return_position = global_position
		chair_previous_z_index = z_index
		chair_occupied = true
		global_position = empty_chair_seat.global_position
		z_index = chair_z_index

		$CollisionShape2D.set_deferred("disabled", true)

	chair_visited.emit()


func leave_chair() -> void:
	if not chair_occupied:
		return

	chair_occupied = false
	global_position = chair_return_position
	z_index = chair_previous_z_index

	$CollisionShape2D.set_deferred("disabled", false)


func can_rest_at_hearth() -> bool:
	return (
		is_instance_valid(hearth)
		and is_instance_valid(hearth_rest_spot)
		and hearth.is_lit()
	)


func is_resting_at_hearth() -> bool:
	return (
		can_rest_at_hearth()
		and global_position.distance_to(hearth_rest_spot.global_position) <= 3.0
	)


func is_sleeping_at_rest_spot() -> bool:
	return (
		is_available()
		and movement_enabled
		and not is_walking
		and (chair_occupied or is_resting_at_hearth())
		and animated_sprite_2d.sprite_frames != null
		and animated_sprite_2d.sprite_frames.has_animation(&"sleep")
	)


func update_movement(delta: float) -> void:
	if navigation_agent.is_navigation_finished():
		if visiting_chair:
			arrive_at_empty_chair()

		start_idle()
		return

	var next_position := navigation_agent.get_next_path_position()
	var direction := global_position.direction_to(next_position)
	var distance := global_position.distance_to(next_position)

	velocity = direction * minf(
		walk_speed,
		distance / maxf(delta, 0.001)
	)

	if direction.x != 0.0:
		animated_sprite_2d.flip_h = direction.x > 0.0

	var previous_position := global_position

	move_and_slide()

	if global_position.distance_to(previous_position) < walk_speed * delta * 0.1:
		blocked_time += delta
	else:
		blocked_time = 0.0

	if blocked_time >= stuck_time:
		start_idle()


func play_animation(animation_name: StringName) -> void:
	if animated_sprite_2d.sprite_frames == null:
		return

	if animated_sprite_2d.sprite_frames.has_animation(animation_name):
		animated_sprite_2d.play(animation_name)


func set_movement_enabled(value: bool) -> void:
	movement_enabled = value and is_alive

	if is_alive:
		start_idle()


func get_hunger() -> int:
	return int(hunger.statistic_value)


func has_eaten_today() -> bool:
	if day_manager == null:
		return false

	return last_eaten_day == day_manager.current_day


func register_meal() -> bool:
	if not is_alive or day_manager == null or has_eaten_today():
		return false

	last_eaten_day = day_manager.current_day
	hunger.statistic_value = 0.0

	cat_ate.emit()

	return true


func evaluate_daily_hunger() -> void:
	if not is_alive or day_manager == null:
		return

	if last_evaluated_day == day_manager.current_day:
		return

	last_evaluated_day = day_manager.current_day

	if has_eaten_today():
		hunger.statistic_value = 0.0
	else:
		hunger.statistic_value += 1.0


func _on_hunger_changed(
	_old_value: float,
	new_value: float
) -> void:
	if new_value >= GameBalance.get_active().cats.starvation_days:
		starve()


func starve() -> void:
	if die(GameBalance.get_active().cats.starvation_penalty):
		cat_starved.emit()
		print(cat_id, " has starved!")


func kill_for_food() -> bool:
	if not is_available():
		return false

	return die(GameBalance.get_active().cats.lost_cat_penalty)


func die(sanity_penalty: float) -> bool:
	if not is_alive:
		return false

	leave_chair()

	is_alive = false
	movement_enabled = false
	is_walking = false
	velocity = Vector2.ZERO

	var animation_tree := get_node_or_null("AnimationTree") as AnimationTree

	if animation_tree != null:
		animation_tree.active = false

	animated_sprite_2d.transform = default_sprite_transform

	play_animation(&"dead")

	$CollisionShape2D.set_deferred("disabled", true)

	if is_instance_valid(petting_hearts):
		petting_hearts.emitting = false

	cat_died.emit()

	if sanity_manager != null:
		sanity_manager.change_sanity(sanity_penalty)

	return true


func can_collect_corpse() -> bool:
	return (
		not is_alive
		and not is_missing
		and not corpse_collected
		and is_visible_in_tree()
	)


func collect_corpse(
	inventory_node: Inventory,
	definition: ItemResource
) -> bool:
	if not can_collect_corpse() or not inventory_node.can_hold(definition):
		return false

	var body := definition.duplicate() as ItemResource
	body.name = "%s (dead)" % cat_name
	body.set_meta(&"cat_id", cat_id)

	var frames := animated_sprite_2d.sprite_frames

	if frames != null and frames.has_animation(&"dead") and frames.get_frame_count(&"dead") > 0:
		body.texture = frames.get_frame_texture(&"dead", 0)

	if not inventory_node.add_item_to_inventory(body):
		return false

	corpse_collected = true
	hide()

	return true


func has_been_petted_today() -> bool:
	if day_manager == null:
		return false

	return last_petted_day == day_manager.current_day


func register_petting() -> void:
	if not is_alive or day_manager == null:
		return

	var day := day_manager.current_day

	if last_petted_day != day:
		pettings_today = 0

	last_petted_day = day
	pettings_today += 1

	var config := GameBalance.get_active().cats

	if sanity_manager != null and pettings_today <= config.daily_petting_reward_limit:
		sanity_manager.change_sanity(config.petting_sanity_gain)

	cat_petted.emit()

	play_affection_hearts()


func play_affection_hearts() -> void:
	if is_available() and is_instance_valid(petting_hearts):
		petting_hearts.play_burst()


func is_available() -> bool:
	return is_alive and not is_missing
