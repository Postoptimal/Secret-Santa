extends Resource
class_name GameBalance

const DEFAULT_PATH: String = "res://Resources/Balance/game_balance.tres"

@export var calendar: CalendarConfig
@export var activities: ActivityConfig
@export var warmth: WarmthConfig
@export var hunger: HungerConfig
@export var sanity: SanityConfig
@export var responsibilities: ResponsibilityConfig
@export var cats: CatConfig

static var _active: GameBalance


static func get_active() -> GameBalance:
	if _active == null:
		_active = load(DEFAULT_PATH) as GameBalance

	return _active


static func set_active(balance: GameBalance) -> void:
	_active = balance
