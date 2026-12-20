extends Node2D

const RitualAltar = preload("res://Scripts/Interactables/rough_ritual_altar.gd")

@export_group("References")
@export var day_manager: DayManager
@export var sanity_manager: SanityManager
@export var rock_layer: TileMapLayer
@export var ritual_altar: RitualAltar

@export_group("Standing Stones")
@export var landmark_source_id := 2
@export var first_day := 5
@export_range(0.0, 100.0, 1.0) var maximum_interaction_sanity := 25.0
@export var rough_stone_atlas: Texture2D
@export var interaction_offset := Vector2(0, 34)
@export var interaction_radius := 20.0

@export_group("Activation")
@export_range(0.0, 1.0, 0.05) var warmth_restore_fraction := 0.25
@export var ignite_sfx: AudioStream = preload("res://Assets/Audio/SFX/Fire Ignite TEST.wav")
@export var ignite_volume_db := -2.0

@export_group("Red Backlight")
@export var glow_colour := Color("#FF1830")
@export var glow_radius := 48.0
@export var glow_energy := 1.2
@export var glow_offset := Vector2(0, -16)
@export var glow_max_z := 2

var normal_tileset: TileSet
var rough_tileset: TileSet
var stone_textures: Dictionary[Vector2i, ImageTexture] = {}
var stone_cells: Dictionary[InteractableArea, Vector2i] = {}
var stone_lights: Dictionary[InteractableArea, PointLight2D] = {}
var activated: Array[InteractableArea] = []


func _ready() -> void:
	y_sort_enabled = true

	if not is_instance_valid(day_manager) or not is_instance_valid(rock_layer):
		return

	# Rough Mode is the calendar variant with an earlier winter.
	if day_manager.get_calendar().winter_day_offset <= 0:
		return

	normal_tileset = rock_layer.tile_set
	if normal_tileset == null or not normal_tileset.has_source(landmark_source_id):
		return

	prepare_rough_tileset()
	if rough_tileset == null:
		return

	for cell in rock_layer.get_used_cells():
		if rock_layer.get_cell_source_id(cell) == landmark_source_id:
			create_stone_interaction(cell)

	rock_layer.changed.connect(_on_rock_layer_changed, CONNECT_DEFERRED)
	day_manager.day_started.connect(_on_day_started)
	day_manager.night_started.connect(update_interactions)
	day_manager.daylight_started.connect(update_interactions)

	if is_instance_valid(sanity_manager):
		sanity_manager.sanity_changed.connect(_on_sanity_changed)
	else:
		push_warning("Standing stones: SanityManager not assigned.")

	_on_day_started(day_manager.current_day)


func prepare_rough_tileset() -> void:
	var source := normal_tileset.get_source(landmark_source_id) as TileSetAtlasSource
	if source == null or source.texture == null:
		return

	# Keep the original cells and collision, but draw the artwork as sprites.
	var rough_source := source.duplicate(false) as TileSetAtlasSource

	if rough_stone_atlas != null:
		if rough_stone_atlas.get_size() == source.texture.get_size():
			rough_source.texture = rough_stone_atlas
		else:
			push_warning("Standing stones: alternate atlas must match the original atlas dimensions.")

	var atlas_image := rough_source.texture.get_image()
	for i in range(rough_source.get_tiles_count()):
		var coords := rough_source.get_tile_id(i)
		rough_source.get_tile_data(coords, 0).modulate.a = 0.0
		stone_textures[coords] = ImageTexture.create_from_image(
			atlas_image.get_region(rough_source.get_tile_texture_region(coords))
		)

	rough_tileset = normal_tileset.duplicate(false) as TileSet
	rough_tileset.remove_source(landmark_source_id)
	rough_tileset.add_source(rough_source, landmark_source_id)


func create_stone_interaction(cell: Vector2i) -> void:
	var area := InteractableArea.new()
	area.name = "Stone_%d_%d" % [cell.x, cell.y]
	area.enabled = false
	area.monitoring = false
	add_child(area)

	area.global_position = rock_layer.to_global(
		rock_layer.map_to_local(cell) + interaction_offset
	)

	var visual := Sprite2D.new()
	visual.name = "StoneSprite"
	visual.hide()
	area.add_child(visual)
	area.outline_nodes = [visual]
	stone_cells[area] = cell

	var collision := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = interaction_radius
	collision.shape = circle
	area.add_child(collision)

	var light := PointLight2D.new()
	light.name = "RedBacklight"
	CandleLight.configure(light, glow_colour, glow_radius, glow_energy, glow_offset)
	light.range_z_max = glow_max_z
	light.enabled = false
	area.add_child(light)

	var audio := AudioStreamPlayer2D.new()
	audio.name = "IgniteSound"
	audio.stream = ignite_sfx
	audio.bus = &"SFX"
	audio.volume_db = ignite_volume_db
	area.add_child(audio)

	stone_lights[area] = light
	area.interacted.connect(_on_stone_interacted.bind(area))


func _on_day_started(day: int) -> void:
	var available := day >= first_day and day <= day_manager.get_calendar().get_final_day()

	if rough_tileset != null:
		var desired_tileset := rough_tileset if available else normal_tileset
		if rock_layer.tile_set != desired_tileset:
			rock_layer.tile_set = desired_tileset

	refresh_stone_visuals(available)

	for area in stone_lights:
		stone_lights[area].enabled = available and area in activated

	update_interactions()
	update_ritual_altar()


func _on_rock_layer_changed() -> void:
	if rock_layer.tile_set == rough_tileset:
		refresh_stone_visuals(true)


func refresh_stone_visuals(available: bool) -> void:
	var source := rough_tileset.get_source(landmark_source_id) as TileSetAtlasSource

	for area in stone_cells:
		var visual := area.outline_nodes[0] as Sprite2D
		visual.visible = available

		if not available:
			continue

		var cell := stone_cells[area]
		var coords := rock_layer.get_cell_atlas_coords(cell)
		var data := source.get_tile_data(coords, rock_layer.get_cell_alternative_tile(cell))

		# A standalone texture avoids the tile atlas padding and UV issue.
		visual.texture = stone_textures[coords]
		visual.position = -interaction_offset - Vector2(data.texture_origin)
		visual.z_index = rock_layer.z_index + data.z_index


func _on_sanity_changed(_old_value: float, _new_value: float) -> void:
	update_interactions()


func update_interactions() -> void:
	var day := day_manager.current_day
	var available := (
		day >= first_day
		and day <= day_manager.get_calendar().get_final_day()
		and day_manager.is_night
		and is_instance_valid(sanity_manager)
		and sanity_manager.get_sanity() <= maximum_interaction_sanity
	)

	for area in stone_lights:
		area.enabled = available and area not in activated


func _on_stone_interacted(inventory_node: Inventory, area: InteractableArea) -> void:
	activated.append(area)
	stone_lights[area].enabled = true
	area.enabled = false

	var audio := area.get_node("IgniteSound") as AudioStreamPlayer2D
	if audio.stream != null:
		audio.play()

	if inventory_node != null:
		var warmth_manager := inventory_node.get_parent().get_node_or_null("WarmthManager") as WarmthManager
		if warmth_manager != null:
			warmth_manager.change_warmth(
				warmth_manager.get_config().maximum_warmth * warmth_restore_fraction
			)

	update_ritual_altar()


func update_ritual_altar() -> void:
	if not is_instance_valid(ritual_altar):
		return

	var day := day_manager.current_day
	ritual_altar.set_available(
		day >= first_day
		and day <= day_manager.get_calendar().get_final_day()
		and not stone_lights.is_empty()
		and activated.size() == stone_lights.size()
	)
