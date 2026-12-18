
extends Sprite2D

@export_group("Reaction Textures")
@export var familiar_texture: Texture2D
@export var question_texture: Texture2D
@export var horror_texture: Texture2D
@export var heart_texture: Texture2D
@export var heart_colour: Color = Color("#FF5757")

@export_group("Animation")
@export_range(0.1, 2.0, 0.05) var indicator_scale: float = 0.5
@export var appearance_duration: float = 0.2
@export var disappearance_duration: float = 0.2

@onready var player = get_parent()
@onready var interaction_area: InteractionArea = $"../NodesToRotate/InteractionArea"
@onready var inventory: Inventory = $"../Inventory"

var current_reaction: int = InteractionArea.Reaction.NONE
var current_target_id: int = 0
var appearance_tween: Tween
var disappearing: bool = false

var held_visual_hidden: bool = false
var previous_held_alpha: float = 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()


func _process(_delta: float) -> void:
	if not can_show_reaction():
		clear_reaction_immediately()
		return

	var target := interaction_area.get_interaction_target()

	if not is_instance_valid(target):
		fade_out_reaction()
		return

	var reaction: int = interaction_area.get_reaction(target)
	var reaction_texture := get_reaction_texture(reaction)

	if reaction_texture == null:
		fade_out_reaction()
		return

	if disappearing or reaction != current_reaction or target.get_instance_id() != current_target_id:
		show_reaction(
			target,
			reaction,
			reaction_texture
		)

	update_held_item_visibility()


func show_reaction(
	target: Area2D,
	reaction: int,
	reaction_texture: Texture2D
) -> void:
	cancel_tween()

	disappearing = false
	current_reaction = reaction
	current_target_id = target.get_instance_id()

	texture = reaction_texture
	scale = Vector2.ZERO
	self_modulate = heart_colour if reaction == InteractionArea.Reaction.HEART else Color.WHITE
	self_modulate.a = 1.0

	show()
	update_held_item_visibility()

	appearance_tween = create_tween()

	appearance_tween.tween_property(
		self,
		"scale",
		Vector2.ONE * indicator_scale,
		appearance_duration
	).set_trans(
		Tween.TRANS_CUBIC
	).set_ease(
		Tween.EASE_OUT
	)


func fade_out_reaction() -> void:
	if disappearing or not visible:
		return

	cancel_tween()

	disappearing = true

	appearance_tween = create_tween()

	appearance_tween.tween_property(
		self,
		"self_modulate:a",
		0.0,
		disappearance_duration
	).set_trans(
		Tween.TRANS_SINE
	).set_ease(
		Tween.EASE_OUT
	)

	appearance_tween.tween_callback(
		finish_disappearance
	)


func finish_disappearance() -> void:
	disappearing = false
	current_reaction = InteractionArea.Reaction.NONE
	current_target_id = 0
	appearance_tween = null

	hide()
	restore_held_item()


func clear_reaction_immediately() -> void:
	cancel_tween()

	disappearing = false
	current_reaction = InteractionArea.Reaction.NONE
	current_target_id = 0

	hide()
	restore_held_item()


func cancel_tween() -> void:
	if appearance_tween != null:
		appearance_tween.kill()
		appearance_tween = null


func get_reaction_texture(reaction: int) -> Texture2D:
	match reaction:
		InteractionArea.Reaction.FAMILIAR:
			return familiar_texture

		InteractionArea.Reaction.QUESTION:
			return question_texture

		InteractionArea.Reaction.HORROR:
			return horror_texture

		InteractionArea.Reaction.HEART:
			return heart_texture

	return null


func update_held_item_visibility() -> void:
	if not is_instance_valid(inventory.held_items_anchor):
		return

	if inventory.is_empty():
		restore_held_item()
		return

	var anchor := inventory.held_items_anchor

	if not held_visual_hidden:
		previous_held_alpha = anchor.modulate.a
		held_visual_hidden = true

	anchor.modulate.a = 0.0


func restore_held_item() -> void:
	if not held_visual_hidden:
		return

	if is_instance_valid(inventory):
		if is_instance_valid(inventory.held_items_anchor):
			inventory.held_items_anchor.modulate.a = previous_held_alpha

	held_visual_hidden = false


func can_show_reaction() -> bool:
	if get_tree().paused:
		return false

	if player.activity_active:
		return false

	if not player.statistic_list.get_value_of("canmove"):
		return false

	var warmth_manager: WarmthManager = player.warmth_manager

	if warmth_manager == null:
		return false

	var day_manager := warmth_manager.day_manager

	if day_manager == null:
		return false

	if day_manager.get_world_stats().get_value_of(
		Stats.GAME_STATE
	) != Stats.GameState.PLAYING:
		return false


	var introduction_manager := interaction_area.introduction_manager

	if is_instance_valid(introduction_manager):
		if introduction_manager.entering_cottage:
			return false

		if is_instance_valid(introduction_manager.day_transition):
			if introduction_manager.day_transition.transition_running:
				return false

	if day_manager.is_introduction:
		return (
			is_instance_valid(introduction_manager)
			and introduction_manager.suitcase_spawned
		)

	if day_manager.is_epilogue:
		return true

	return day_manager.timer_running


func _exit_tree() -> void:
	restore_held_item()
