extends TextureRect
class_name InventoryBarItem

@onready var amount_label: Label = $AmountLabel

func setup_item(item_texture: Texture2D, amount: int, item: ItemResource = null) -> void:
	texture = item_texture
	ReadableItemTint.apply_to(self, item)
	amount_label.text = str(amount) if amount > 1 else ""


func clear_item() -> void:
	texture = null
	ReadableItemTint.apply_to(self, null)
	amount_label.text = ""
