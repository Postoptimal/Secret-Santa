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

@export_group("Fishing")
@export_range(0.0, 1.0, 0.01) var rotten_fish_chance := 0.10
@export_range(0.0, 1.0, 0.01) var rough_rotten_fish_chance := 0.50

static var _active: GameBalance


static func get_active() -> GameBalance:
	if _active == null:
		_active = load(DEFAULT_PATH) as GameBalance

	return _active


static func set_active(balance: GameBalance) -> void:
	_active = balance

# Select once before entering a new game. Retrying retains the active balance.
static func configure_new_game(rough_mode: bool) -> void:
	var normal := load(DEFAULT_PATH) as GameBalance

	if not rough_mode:
		set_active(normal)
		return

	var rough := normal.duplicate(false) as GameBalance
	rough.calendar = normal.calendar.create_rough_variant()
	rough.rotten_fish_chance = normal.rough_rotten_fish_chance

	# The mild daytime warmth period ends one day earlier as well.
	rough.warmth = normal.warmth.duplicate(false) as WarmthConfig
	rough.warmth.early_daytime_warmth_last_day = maxi(
		0,
		normal.warmth.early_daytime_warmth_last_day - rough.calendar.winter_day_offset
	)

	set_active(rough)
