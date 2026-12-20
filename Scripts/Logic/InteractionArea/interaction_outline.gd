extends Node
class_name InteractionOutline

const OUTLINE_SHADER = preload("res://Shaders/OutlineShaders/interaction_outline.gdshader")

@export var outline_colour: Color = Color(1.0, 1.0, 1.0, 0.9)
@export var diagonal_outline: bool = false

@onready var interaction_area: InteractionArea = $"../NodesToRotate/InteractionArea"
@onready var reaction_indicator = $"../ReactionIndicator"

var current_target: Area2D
var outlined_visuals: Array[Dictionary] = []
var outlined_layers: Array[OutlineTileMapLayer] = []
var tile_materials: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _exit_tree() -> void:
	clear_outline()


func _process(_delta: float) -> void:
	var target: Area2D = null

	if can_show_outline():
		target = interaction_area.get_interaction_target()

	if not is_instance_valid(target):
		if is_instance_valid(current_target) or not outlined_visuals.is_empty() or not outlined_layers.is_empty():
			clear_outline()
		return

	if not is_instance_valid(current_target) or target != current_target:
		clear_outline()
		apply_outline(target)

	update_visual_regions()


func can_show_outline() -> bool:
	if not is_instance_valid(interaction_area):
		return false

	if is_instance_valid(reaction_indicator):
		return reaction_indicator.can_show_reaction()

	return not get_tree().paused


func apply_outline(target: Area2D) -> void:
	current_target = target

	for visual in get_outline_visuals(target):
		outline_visual(visual)

	if target is InteractableArea:
		var layer: TileMapLayer = target.outline_tile_layer

		if layer != null and not target.outline_tile_cells.is_empty():
			outline_tiles(layer, target.outline_tile_cells)


func clear_outline() -> void:
	for entry in outlined_visuals:
		if not is_instance_valid(entry["visual"]):
			continue

		var visual: CanvasItem = entry["visual"]
		if visual is AnimatedSprite2D:
			if visual.frame_changed.is_connected(update_visual_regions):
				visual.frame_changed.disconnect(update_visual_regions)

			if visual.animation_changed.is_connected(update_visual_regions):
				visual.animation_changed.disconnect(update_visual_regions)
		var material: ShaderMaterial = entry["material"]

		if entry["owned"]:
			if visual.material == material:
				visual.material = null
		else:
			material.set_shader_parameter("outline_enabled", false)

	for layer in outlined_layers:
		if is_instance_valid(layer):
			layer.clear_cell_outlines()

	outlined_visuals.clear()
	outlined_layers.clear()
	current_target = null


func get_outline_visuals(target: Area2D) -> Array[CanvasItem]:
	var visuals: Array[CanvasItem] = []

	if target is InteractableArea and not target.outline_nodes.is_empty():
		for node in target.outline_nodes:
			if is_outline_visual(node):
				visuals.append(node)

		return visuals

	visuals = get_visual_children(target)

	if visuals.is_empty():
		var parent := target.get_parent()

		if parent is CharacterBody2D or parent is ItemNode:
			visuals = get_visual_children(parent)

	return visuals


func get_visual_children(node: Node) -> Array[CanvasItem]:
	var visuals: Array[CanvasItem] = []

	for child in node.get_children():
		if is_outline_visual(child):
			visuals.append(child)

	return visuals


func is_outline_visual(node: Node) -> bool:
	if node is Sprite2D:
		return node.texture != null

	if node is AnimatedSprite2D:
		return node.sprite_frames != null and node.sprite_frames.has_animation(node.animation)

	return false


func outline_visual(visual: CanvasItem) -> void:
	var material: ShaderMaterial
	var owned := false

	if visual.material == null:
		material = ShaderMaterial.new()
		material.shader = OUTLINE_SHADER
		visual.material = material
		owned = true
	elif visual.material is ShaderMaterial and has_outline_uniform(visual.material):
		material = visual.material
	else:
		return

	material.set_shader_parameter("outline_enabled", true)
	material.set_shader_parameter("outline_colour", outline_colour)
	material.set_shader_parameter("outline_diagonal", diagonal_outline)
	material.set_shader_parameter("outline_fill_edges", true)
	var region := get_visual_region(visual)
	material.set_shader_parameter("outline_region", region)

	outlined_visuals.append({
		"visual": visual,
		"material": material,
		"owned": owned,
		"region": region
	})
	
	if visual is AnimatedSprite2D:
		visual.frame_changed.connect(update_visual_regions)
		visual.animation_changed.connect(update_visual_regions)


func update_visual_regions() -> void:
	for entry in outlined_visuals:
		if not is_instance_valid(entry["visual"]):
			continue

		var region := get_visual_region(entry["visual"])

		if region != entry["region"]:
			entry["material"].set_shader_parameter("outline_region", region)
			entry["region"] = region


func has_outline_uniform(material: ShaderMaterial) -> bool:
	if material.shader == null:
		return false

	for uniform in material.shader.get_shader_uniform_list():
		if uniform["name"] == "outline_enabled":
			return true

	return false


func get_visual_region(visual: CanvasItem) -> Vector4:
	var texture: Texture2D
	var region := Rect2()

	if visual is Sprite2D:
		var sprite := visual as Sprite2D
		texture = sprite.texture

		if texture == null:
			return Vector4.ZERO

		region = Rect2(Vector2.ZERO, texture.get_size())

		if sprite.region_enabled:
			region = sprite.region_rect

		var frame_size := region.size / Vector2(sprite.hframes, sprite.vframes)
		region = Rect2(region.position + frame_size * Vector2(sprite.frame_coords), frame_size)

	elif visual is AnimatedSprite2D:
		var animated := visual as AnimatedSprite2D

		if animated.sprite_frames == null or not animated.sprite_frames.has_animation(animated.animation):
			return Vector4.ZERO

		if animated.sprite_frames.get_frame_count(animated.animation) == 0:
			return Vector4.ZERO

		texture = animated.sprite_frames.get_frame_texture(animated.animation, animated.frame)

		if texture == null:
			return Vector4.ZERO

		region = Rect2(Vector2.ZERO, texture.get_size())

	if texture is AtlasTexture:
		region.position += (texture as AtlasTexture).region.position

	return Vector4(region.position.x, region.position.y, region.size.x, region.size.y)


func outline_tiles(tile_layer: TileMapLayer, cells: Array[Vector2i]) -> void:
	var layer := tile_layer as OutlineTileMapLayer

	if layer == null:
		push_warning("InteractionOutline: %s needs the OutlineTileMapLayer script to show outlines." % tile_layer.name)
		return

	var materials: Dictionary = {}

	for cell in cells:
		var material := get_tile_material(layer, cell)

		if material != null:
			materials[cell] = material

	if materials.is_empty():
		return

	layer.set_cell_outlines(materials)
	outlined_layers.append(layer)


func get_tile_material(layer: TileMapLayer, cell: Vector2i) -> ShaderMaterial:
	var source_id := layer.get_cell_source_id(cell)

	if source_id < 0 or layer.tile_set == null:
		return null

	var source := layer.tile_set.get_source(source_id) as TileSetAtlasSource

	if source == null:
		return null

	var atlas := layer.get_cell_atlas_coords(cell)

	if not source.has_tile(atlas):
		return null

	# The rendered atlas may have runtime padding around its tiles.
	var region := source.get_runtime_tile_texture_region(atlas, 0)
	var key := "%d:%s:%s" % [source.get_instance_id(), region, outline_colour]

	if tile_materials.has(key):
		return tile_materials[key]

	var material := ShaderMaterial.new()
	material.shader = OUTLINE_SHADER
	material.set_shader_parameter("outline_enabled", true)
	material.set_shader_parameter("outline_colour", outline_colour)
	material.set_shader_parameter("outline_diagonal", diagonal_outline)
	material.set_shader_parameter("outline_fill_edges", false)
	material.set_shader_parameter("outline_region", Vector4(region.position.x, region.position.y, region.size.x, region.size.y))
	tile_materials[key] = material

	return material
