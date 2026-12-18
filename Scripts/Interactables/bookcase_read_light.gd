extends PointLight2D

@export var day_manager: DayManager
@export var candle_radius := 40.0

@onready var storage := get_parent() as Storage


func _ready() -> void:
	enabled = false
	CandleLight.configure(self, color, candle_radius, energy, position)
	if storage == null or day_manager == null:
		push_warning("BookcaseReadLight needs a Storage parent and DayManager.")
		return

	storage.storage_changed.connect(refresh)
	day_manager.day_started.connect(_on_day_started)
	refresh.call_deferred()


func _on_day_started(_day: int) -> void:
	refresh.call_deferred()


func refresh() -> void:
	enabled = false
	if day_manager.is_introduction or not storage.enabled:
		return

	for instance in storage.stored_items:
		if instance.has_unread_prose(day_manager.current_day):
			enabled = true
			return
