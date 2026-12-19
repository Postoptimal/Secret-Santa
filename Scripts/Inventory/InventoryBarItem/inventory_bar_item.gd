extends TextureRect
class_name InventoryBarItem


func setup_item(
	item_texture: Texture2D,
	_amount: int,
	item: ItemResource = null
) -> void:
	texture = item_texture
	ReadableItemTint.apply_to(self, item)


func clear_item() -> void:
	texture = null
	ReadableItemTint.apply_to(self, null)
