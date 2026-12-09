extends Resource
class_name DayConfig

@export var duration: float = 60.0
@export_enum("Keep current:-1", "No snow:0", "Half snow:1", "Full snow:2") var snow_amount: int = -1

@export_group("Progression")
@export var snowfall: bool = false
@export var heating_required: bool = false
@export var horror_active: bool = false
@export var lake_frozen: bool = false
@export var isolated: bool = false
