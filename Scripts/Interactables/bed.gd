extends InteractableArea
class_name Bed

signal player_slept(day: int)

@export var day_manager: DayManager

@onready var sleep_confirmation: ConfirmationDialog = $SleepConfirmation

var confirmation_open: bool = false
var timer_was_running: bool = false


func _ready() -> void:
	super._ready()
	sleep_confirmation.get_label().horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	sleep_confirmation.process_mode = Node.PROCESS_MODE_ALWAYS

	sleep_confirmation.title = "Retire for the night?"
	sleep_confirmation.dialog_text = "Are you sure you wish to end the day?"

	sleep_confirmation.ok_button_text = "Go to bed"
	sleep_confirmation.cancel_button_text = "Not yet"
	sleep_confirmation.dialog_autowrap = true

	sleep_confirmation.confirmed.connect(_on_sleep_confirmed)
	sleep_confirmation.canceled.connect(_on_sleep_cancelled)

	sleep_confirmation.hide()


func can_interact(inventory_node: Inventory) -> bool:
	if not super.can_interact(inventory_node):
		return false

	if day_manager == null:
		return false

	if confirmation_open or get_tree().paused:
		return false

	return (
		day_manager.timer_running
		or day_manager.is_introduction
	)


func _on_interact(_inventory_node: Inventory) -> void:
	if confirmation_open:
		return

	confirmation_open = true
	timer_was_running = day_manager.timer_running

	day_manager.pause_timer()

	get_tree().paused = true

	sleep_confirmation.popup_centered(Vector2i(300, 120))

	sleep_confirmation.get_cancel_button().grab_focus()


func _on_sleep_confirmed() -> void:
	finish_confirmation(true)


func _on_sleep_cancelled() -> void:
	finish_confirmation(false)


func finish_confirmation(confirmed: bool) -> void:
	if not confirmation_open:
		return

	confirmation_open = false
	sleep_confirmation.hide()

	if not confirmed and timer_was_running:
		day_manager.resume_timer()

	get_tree().paused = false

	if confirmed:
		player_slept.emit(day_manager.current_day)


func _exit_tree() -> void:
	if confirmation_open:
		get_tree().paused = false
