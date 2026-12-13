extends CharacterBody2D
class_name Cat

signal cat_starved
signal cat_ate
signal cat_petted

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

@onready var animated_sprite_2d: AnimatedSprite2D = $AnimatedSprite2D
@onready var statistic_list: StatisticList = $StatisticList
@onready var hunger: StatisticNumber = $StatisticList/Hunger

var is_alive: bool = true
var movement_enabled: bool = true

var home_position: Vector2
var target_position: Vector2
var idle_time_remaining: float = 0.0
var is_walking: bool = true

var last_eaten_day: int = -1
var last_evaluated_day: int = -1
var last_petted_day: int = -1
var is_being_petted: bool = false
var is_missing: bool = false

var cat_tween_rotation = create_tween()
var cat_tween_scale = create_tween()

func _ready() -> void:
	cat_name = GameData.get_cat_name(cat_id, cat_name)
	if cat_sprite_frames != null:
		animated_sprite_2d.sprite_frames = cat_sprite_frames

	home_position = global_position

	start_idle()
	
	hunger.statistic_changed.connect(_on_hunger_changed)
	hunger.statistic_value = 0.0
	
	#start_walk_tween()
	
func _physics_process(delta: float) -> void:
	if not is_alive or not movement_enabled:
		velocity = Vector2.ZERO
		return

	if is_walking:
		update_movement()
	else:
		idle_time_remaining -= delta

		if idle_time_remaining <= 0.0:
			start_walking()


func start_idle() -> void:
	is_walking = false
	velocity = Vector2.ZERO

	idle_time_remaining = randf_range(
		minimum_idle_time,
		maximum_idle_time
	)

	play_animation(&"idle")


func start_walking() -> void:
	var direction := Vector2.RIGHT.rotated(
		randf_range(0.0, TAU)
	)

	var distance := randf_range(
		wander_radius * 0.25,
		wander_radius
	)

	target_position = home_position + direction * distance

	is_walking = true

	play_animation(&"walk")

func start_walk_tween() -> void:
	cat_tween_rotation = create_tween()
	cat_tween_scale = create_tween()
	
	cat_tween_rotation.tween_property(animated_sprite_2d, "rotation", deg_to_rad(-20), 0.7)
	cat_tween_scale.tween_property(animated_sprite_2d, "scale", Vector2(1.0, 1.0), 0.35)
	cat_tween_scale.tween_property(animated_sprite_2d, "scale", Vector2(1.1, 0.9), 0.35)
	cat_tween_rotation.tween_property(animated_sprite_2d, "rotation", deg_to_rad(20), 0.7)
	cat_tween_scale.tween_property(animated_sprite_2d, "scale", Vector2(1.0, 1.0), 0.35)
	cat_tween_scale.tween_property(animated_sprite_2d, "scale", Vector2(1.1, 0.9), 0.35)
	cat_tween_rotation.set_loops()
	cat_tween_scale.set_loops()
	pass

func update_movement() -> void:
	if global_position.distance_to(target_position) <= 2.0:
		start_idle()
		return

	var direction := global_position.direction_to(target_position)

	velocity = direction * walk_speed

	if direction.x > 0.0:
		animated_sprite_2d.flip_h = true
	elif direction.x < 0.0:
		animated_sprite_2d.flip_h = false

	if move_and_slide():
		start_idle()


func play_animation(animation_name: StringName) -> void:
	if animated_sprite_2d.sprite_frames == null:
		return

	if animated_sprite_2d.sprite_frames.has_animation(animation_name):
		animated_sprite_2d.play(animation_name)


func set_movement_enabled(value: bool) -> void:
	movement_enabled = value
	start_idle()

func get_hunger() -> int:
	return int(hunger.statistic_value)


func has_eaten_today() -> bool:
	if day_manager == null:
		return false

	return last_eaten_day == day_manager.current_day


func register_meal() -> bool:
	if not is_alive or day_manager == null:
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
	if not is_alive:
		return

	is_alive = false
	movement_enabled = false
	is_walking = false
	velocity = Vector2.ZERO

	hide()
	$CollisionShape2D.set_deferred("disabled", true)

	if sanity_manager != null:
		sanity_manager.change_sanity(
			GameBalance.get_active().cats.starvation_penalty
		)

	cat_starved.emit()

	print(cat_id, " has starved!")




func has_been_petted_today() -> bool:
	if day_manager == null:
		return false

	return last_petted_day == day_manager.current_day


func register_petting() -> void:
	if not is_alive or day_manager == null:
		return

	last_petted_day = day_manager.current_day

	if sanity_manager != null:
		sanity_manager.change_sanity(
			GameBalance.get_active().cats.petting_sanity_gain
		)

	cat_petted.emit()

	print(cat_id, " was petted.")
	
	#For later.
func is_available() -> bool:
	return is_alive and not is_missing
