extends Node

@export var event_day: int = 10

@export_group("Gameplay references")
@export var end_of_day_manager: EndOfDayManager
@export var hearth: Hearth

@export_group("Head")
@export var fisherman_head: FishermanHead

@export_group("Bedroom key")
@export var key_scene: PackedScene
@export var key_resource: ItemResource
@export var key_position: Marker2D

@onready var horror_manager: ScriptedHorrorManager = get_parent()

var event_triggered: bool = false
var head_examined: bool = false


func _ready() -> void:
	horror_manager.day_changed.connect(_on_day_changed)

	fisherman_head.interacted.connect(
		_on_head_examined
	)


func _on_day_changed(day: int) -> void:
	if day != event_day:
		return

	if event_triggered:
		return

	trigger_event()


func trigger_event() -> void:
	if event_triggered:
		return

	event_triggered = true

	end_of_day_manager.return_player_to_bed()

	hearth.extinguish()

	fisherman_head.reveal()

	print("[HORROR] Something fell down the chimney.")
	print("[HORROR] Sophia woke up.")
	print("[HORROR] The fisherman's head has appeared.")

	horror_manager.request_narrative(
		&"head_event_awakening"
	)


func spawn_bedroom_key() -> void:
	if key_scene == null or key_resource == null:
		push_warning("[HORROR] Bedroom key not configured.")
		return

	if key_position == null:
		push_warning("[HORROR] Bedroom key position not configured.")
		return

	var spawned := key_scene.instantiate()

	if not spawned is ItemNode:
		spawned.free()
		push_warning("[HORROR] Invalid key scene.")
		return

	var key := spawned as ItemNode

	key.item_resource = key_resource

	key_position.get_parent().add_child(key)
	key.global_position = key_position.global_position

	print("[HORROR] Fisherman's bedroom key is available.")


func _on_head_examined(
	_inventory_node: Inventory
) -> void:
	if not event_triggered or head_examined:
		return

	head_examined = true

	fisherman_head.enabled = false

	spawn_bedroom_key()

	horror_manager.request_narrative(
		&"fisherman_head_examined"
	)

	horror_manager.complete_event(
		&"head_event"
	)
