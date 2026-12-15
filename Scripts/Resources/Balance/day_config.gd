extends Resource
class_name DayConfig

enum FishermanActivity { ABSENT, WELCOME, FISHING, SITTING }

@export var duration: float = 60.0
@export_enum("Keep current:-1", "No snow:0", "Half snow:1", "Full snow:2") var snow_amount: int = -1


@export_range(0.0, 100.0, 1.0) var minimum_sanity: float = 0.0
@export_range(0.0, 120.0, 1.0) var opening_night_duration: float = 0.0

@export_group("Progression")
@export var snowfall: bool = false
@export var heating_required: bool = false
@export var horror_active: bool = false
@export var lake_frozen: bool = false
@export var isolated: bool = false

@export_group("Fisherman")
@export var fisherman_opening_night: FishermanActivity = FishermanActivity.ABSENT
@export var fisherman_daytime: FishermanActivity = FishermanActivity.ABSENT
@export var fisherman_night: FishermanActivity = FishermanActivity.ABSENT
