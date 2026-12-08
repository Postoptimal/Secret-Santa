extends NPC
class_name Animal

signal ate(food: ItemResource)
signal starved
signal petted

@export_group("Needs")
@export var food_tags: Array[StringName] = []
@export var starvation_days: int = 5
@export var starvation_penalty: float = -30.0

@export_group("Petting")
@export var can_be_petted: bool = true
@export var petting_duration: float = 3.0
@export var petting_sanity_gain: float = 5.0

@onready var hunger: StatisticNumber = get_node_or_null("StatisticList/Hunger") as StatisticNumber

var is_being_petted: bool = false

var last_eaten_day: int = -1
var last_evaluated_day: int = -1
var last_petted_day: int = -1


func _ready() -> void:
	super._ready()

	if hunger == null:
		push_error("Animal '%s' needs a StatisticList/Hunger statistic." % name)
		return

	hunger.statistic_changed.connect(_on_hunger_changed)
	hunger.statistic_value = 0.0


func get_hunger() -> int:
	if hunger == null:
		return 0

	return int(hunger.statistic_value)


func can_eat(food: ItemResource) -> bool:
	if food == null:
		return false

	for tag in food.food_tags:
		if food_tags.has(tag):
			return true

	return false


func has_eaten_today() -> bool:
	if day_manager == null:
		return false

	return last_eaten_day == day_manager.current_day


func register_meal(food: ItemResource = null) -> bool:
	if not is_alive or day_manager == null or hunger == null:
		return false

	last_eaten_day = day_manager.current_day
	hunger.statistic_value = 0.0

	ate.emit(food)

	return true


func evaluate_daily_hunger() -> void:
	if not is_alive or day_manager == null or hunger == null:
		return

	if last_evaluated_day == day_manager.current_day:
		return

	last_evaluated_day = day_manager.current_day

	if has_eaten_today():
		hunger.statistic_value = 0.0
	else:
		hunger.statistic_value += 1.0


func _on_hunger_changed(_old_value: float, new_value: float) -> void:
	if new_value >= starvation_days:
		starve()


func starve() -> void:
	if not is_alive:
		return

	stop_walking()

	is_alive = false
	movement_enabled = false
	velocity = Vector2.ZERO

	hide()

	var collision_shape := get_node_or_null("CollisionShape2D") as CollisionShape2D

	if collision_shape != null:
		collision_shape.set_deferred("disabled", true)

	if sanity_manager != null:
		sanity_manager.change_sanity(starvation_penalty)

	starved.emit()

	print(npc_id, " has starved!")


func has_been_petted_today() -> bool:
	if day_manager == null:
		return false

	return last_petted_day == day_manager.current_day


func register_petting() -> void:
	if not is_alive or day_manager == null:
		return

	last_petted_day = day_manager.current_day

	if sanity_manager != null:
		sanity_manager.change_sanity(petting_sanity_gain)

	petted.emit()

	print(npc_id, " was petted.")
