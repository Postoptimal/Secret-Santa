extends Resource
class_name ItemResource

enum Category {
	OTHER,
	FOOD,
	RESOURCE,
	TOOL,
	KEY,
	NARRATIVE
}

@export_group("General")
@export var item_id: StringName
@export var name: String
@export var category: Category = Category.OTHER
@export var texture: Texture2D
@export_range(1, 2, 1) var slots_taken: int = 1
@export var world_scene: PackedScene

@export_group("Food properties")
@export var edible_by_sophia: bool = false
@export var edible_by_cats: bool = false
@export var can_be_cooked: bool = false
@export var cooked_result: ItemResource
@export var sanity_on_eating: int = 0
@export var sanity_on_feeding_cat: int = 0
