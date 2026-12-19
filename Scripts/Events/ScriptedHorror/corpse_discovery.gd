extends ScriptedHorrorEvent

@export var discovery_day: int = 10

@export_group("Gameplay references")
@export var fisherman_corpse: FishermanCorpse

var event_available: bool = false
var corpse_discovered: bool = false


func _ready() -> void:
	super._ready()

	fisherman_corpse.interacted.connect(
		_on_corpse_discovered
	)


func _on_day_changed(day: int) -> void:
	var available := day >= discovery_day

	fisherman_corpse.visible = available

	fisherman_corpse.enabled = (
		available and not corpse_discovered
	)

	if available and not event_available:
		print("[HORROR] Corpse discovery available.")

	event_available = available


func _on_corpse_discovered(
	_inventory_node: Inventory
) -> void:
	if not event_available or corpse_discovered:
		return

	corpse_discovered = true
	fisherman_corpse.enabled = false

	finish_discovery(&"fisherman_corpse_discovered", &"corpse_discovery")
