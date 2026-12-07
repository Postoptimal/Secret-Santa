extends InteractableArea
class_name ResourceSource

signal resource_generated(item: ItemNode)

@export var output_item: ItemResource
@export var output_parent: Node
@export var source_texture: Texture2D

@onready var output_point: Marker2D = $OutputPoint
@onready var sprite_2d: Sprite2D = $Sprite2D

func _ready() -> void:
	super._ready()

	if source_texture != null:
		sprite_2d.texture = source_texture

func can_interact(inventory_node: Inventory) -> bool:
	if not super.can_interact(inventory_node):
		return false

	if inventory_node == null or output_item == null:
		return false

	return get_output_scene(inventory_node) != null


func _on_interact(inventory_node: Inventory) -> void:
	generate_resource(inventory_node)


func get_output_scene(inventory_node: Inventory) -> PackedScene:
	if output_item.world_scene != null:
		return output_item.world_scene

	return inventory_node.default_item_scene


func generate_resource(inventory_node: Inventory) -> bool:
	if not can_interact(inventory_node):
		return false

	var scene := get_output_scene(inventory_node)
	var spawned := scene.instantiate()

	if not spawned is ItemNode:
		spawned.free()
		push_warning("ResourceSource: Invalid item scene.")
		return false

	var item := spawned as ItemNode
	item.item_resource = output_item
	item.item_instance = ItemInstance.new(output_item)
	item.item_instance.mark_moved()

	var parent := output_parent

	if parent == null:
		parent = get_tree().current_scene

	parent.add_child(item)
	item.global_position = output_point.global_position

	resource_generated.emit(item)

	return true
