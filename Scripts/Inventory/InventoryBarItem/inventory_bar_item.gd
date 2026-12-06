extends TextureRect
class_name InventoryBarItem

@onready var amount_label: Label = $AmountLabel

func setup_item(item_texture: Texture2D, amount: int) -> void:
	texture = item_texture
	amount_label.text = str(amount) if amount > 1 else ""


func clear_item() -> void:
	texture = null
	amount_label.text = ""
