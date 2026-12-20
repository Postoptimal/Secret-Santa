
## DEBUG CONTROLLER - KEYBOARD SHORTCUTS
##
## DAY SELECTION
## 1-9       : Jump directly to days 1-9
## 0         : Jump to day 10
## Minus     : Jump to day 11
## Equals    : Jump to day 12
##
## TIME AND PROGRESSION
## U         : Display time and day-night status
## Shift + U : Deduct configured writing time
## P         : Toggle daily timer pause
## N         : Skip to next day without evaluation
## Shift + N : Trigger exhaustion and daily evaluation
##
## WARMTH
## G         : Display warmth
## Shift + G : Set warmth to 50
## Ctrl + G  : Restore maximum warmth
## O         : Apply overnight warmth penalty
##
## SANITY
## J         : Display sanity
## Shift + J : Reduce sanity by 25
## Ctrl + J  : Increase sanity by 25
##
## HUNGER
## I         : Display Sophia's hunger
## Shift + I : Feed Sophia
##
## HEARTH
## H         : Toggle hearth without consuming firewood
##
## CATS
## C         : Display both cats' status
## K         : Feed Cat1
## L         : Feed Cat2
## Shift + K : Pet Cat1
## Shift + L : Pet Cat2
##
## RESPONSIBILITIES
## R         : Display checklist and potential penalties
## Y         : Complete writing without consuming time
## M         : Move all unsecured items inside
## V         : Complete a perfect day and advance
##
## HORROR
## B                : Display eligible dynamic horror events
## Shift + B        : Preview random horror selection
## Ctrl + B         : Spawn Taube
## Ctrl + Shift + B : Display horror event history
## Z                : Force spawn ritual altar (Rough Mode)
#
#extends Node
#class_name DebugController
#
#@export var enabled: bool = true
#@export var end_of_day_manager: EndOfDayManager
#@export var dynamic_horror_manager: DynamicHorrorManager
#@export var ritual_altar: RoughRitualAltar
#
#@onready var day: DayManager = end_of_day_manager.day_manager
#@onready var responsibilities: ResponsibilityManager = end_of_day_manager.responsibility_manager
#@onready var warmth: WarmthManager = end_of_day_manager.warmth_manager
#@onready var hunger: HungerManager = end_of_day_manager.hunger_manager
#@onready var death: DeathManager = end_of_day_manager.death_manager
#
#@onready var sanity: SanityManager = responsibilities.sanity_manager
#@onready var hearth: Hearth = responsibilities.hearth
#
#
#func _ready() -> void:
#	set_process_unhandled_key_input(
#		enabled and OS.is_debug_build()
#	)
#
#
#func _unhandled_key_input(event: InputEvent) -> void:
#	if not enabled or not OS.is_debug_build():
#		return
#
#	if not event is InputEventKey:
#		return
#
#	if not event.pressed or event.echo:
#		return
#
#	if death.is_dead or end_of_day_manager.game_completed:
#		return
#
#	if end_of_day_manager.evaluation_running:
#		return
#
#	if event.keycode >= KEY_1 and event.keycode <= KEY_9:
#		jump_to_day(int(event.keycode) - int(KEY_1) + 1)
#		return
#
#	match event.keycode:
#
#		KEY_0:
#			jump_to_day(10)
#
#		KEY_MINUS:
#			jump_to_day(11)
#
#		KEY_EQUAL:
#			jump_to_day(12)
#
#		KEY_U:
#			if event.shift_pressed:
#				day.deduct_time(
#					GameBalance.get_active().activities.writing_time_deduction
#				)
#
#			print_time()
#
#		KEY_P:
#			toggle_timer()
#
#		KEY_N:
#			if event.shift_pressed:
#				day.deduct_time(day.remaining_time)
#			else:
#				jump_to_day(day.current_day + 1)
#
#		KEY_G:
#			if event.ctrl_pressed:
#				warmth.set_warmth(
#					GameBalance.get_active().warmth.maximum_warmth
#				)
#			elif event.shift_pressed:
#				warmth.set_warmth(50.0)
#
#			print_warmth()
#
#		KEY_O:
#			warmth.apply_sleeping_penalty()
#			print_warmth()
#
#		KEY_J:
#			if event.ctrl_pressed:
#				sanity.change_sanity(25.0)
#			elif event.shift_pressed:
#				sanity.change_sanity(-25.0)
#
#			print_sanity()
#
#		KEY_I:
#			if event.shift_pressed:
#				hunger.register_meal()
#
#			print_hunger()
#
#		KEY_H:
#			toggle_hearth()
#
#		KEY_C:
#			print_cats()
#
#		KEY_K:
#			complete_cat_responsibility(
#				&"cat_1", event.shift_pressed
#			)
#
#		KEY_L:
#			complete_cat_responsibility(
#				&"cat_2", event.shift_pressed
#			)
#
#		KEY_R:
#			print_responsibilities()
#
#		KEY_Y:
#			complete_writing()
#
#		KEY_M:
#			secure_items()
#
#		KEY_V:
#			complete_perfect_day()
#
#		KEY_Z:
#			force_spawn_altar()
#
#		KEY_B:
#			if dynamic_horror_manager != null:
#				if event.ctrl_pressed and event.shift_pressed:
#					dynamic_horror_manager.print_event_history()
#				elif event.ctrl_pressed:
#					dynamic_horror_manager.debug_spawn_taube()
#				elif event.shift_pressed:
#					dynamic_horror_manager.preview_random_selection()
#				else:
#					dynamic_horror_manager.print_eligible_events()
#
#
#func print_time() -> void:
#	print(
#		"Day: ", day.current_day,
#		" | Remaining: ", day.remaining_time,
#		" | Nighttime: ", day.is_night,
#		" | Timer running: ", day.timer_running
#	)
#
#
#func toggle_timer() -> void:
#	if day.timer_running:
#		day.pause_timer()
#		print("Timer paused.")
#	else:
#		day.resume_timer()
#		print("Timer running: ", day.timer_running)
#
#
#func jump_to_day(target_day: int) -> void:
#	if is_player_busy():
#		print("Cannot jump during an activity.")
#		return
#
#	if target_day <= day.current_day:
#		print("Restart the game to test an earlier day.")
#		return
#
#	if target_day > day.get_calendar().get_final_day():
#		print("Use sleeping or exhaustion to finish the final day.")
#		return
#
#	day.start_day(target_day)
#
#	print_time()
#
#
#func print_warmth() -> void:
#	print(
#		"Warmth: ", warmth.get_warmth(),
#		" | Rate: ", warmth.get_warmth_rate(),
#		" | Location: ",
#		WarmthManager.Location.keys()[warmth.current_location],
#		" | Hearth lit: ", warmth.hearth_lit
#	)
#
#
#func print_sanity() -> void:
#	print(
#		"Sanity: ", sanity.get_sanity(),
#		" | Level: ",
#		SanityManager.SanityLevel.keys()[sanity.get_sanity_level()],
#		" | Ratio: ", sanity.get_sanity_ratio()
#	)
#
#
#func print_hunger() -> void:
#	print(
#		"Hunger: ", hunger.get_hunger(),
#		" | Eaten today: ", hunger.has_eaten_today(),
#		" | Starving: ", hunger.is_starving()
#	)
#
#
#func toggle_hearth() -> void:
#	if hearth.is_lit():
#		hearth.extinguish()
#	else:
#		hearth.ignite()
#
#	print("Hearth lit: ", hearth.is_lit())
#
#
#func print_cats() -> void:
#	for cat in responsibilities.cats:
#		print(
#			cat.cat_id,
#			" | Hunger: ", cat.get_hunger(),
#			" | Eaten today: ", cat.has_eaten_today(),
#			" | Petted today: ", cat.has_been_petted_today(),
#			" | Alive: ", cat.is_alive,
#			" | Missing: ", cat.is_missing
#		)
#
#
#func complete_cat_responsibility(
#	cat_id: StringName,
#	petting: bool
#) -> void:
#	for cat in responsibilities.cats:
#		if cat.cat_id != cat_id:
#			continue
#
#		if not cat.is_available():
#			print(cat_id, " is unavailable.")
#			return
#
#		if petting:
#			cat.register_petting()
#		else:
#			cat.register_meal()
#			print(cat_id, " has eaten.")
#
#		return
#
#
#func print_responsibilities() -> void:
#	responsibilities.print_daily_checklist()
#
#	print(
#		"Potential sanity penalty: ",
#		responsibilities.get_total_negligence_penalty()
#	)
#
#
#func complete_writing() -> void:
#	responsibilities.typewriter.last_written_day = day.current_day
#
#	print("Writing responsibility completed.")
#
#
#func secure_items() -> bool:
#	var unsafe_items := responsibilities.get_unsafe_items()
#
#	if unsafe_items.is_empty():
#		print("All items already secured.")
#		return true
#
#	var safe_position := responsibilities.bed.global_position
#
#	if not responsibilities.is_safe_position(safe_position):
#		push_warning(
#			"DebugController: Bed is outside safe item zones."
#		)
#		return false
#
#	for node in get_tree().get_nodes_in_group(&"world_items"):
#		var item := node as ItemNode
#
#		if item == null or item.is_queued_for_deletion():
#			continue
#
#		if item.item_instance in unsafe_items:
#			item.global_position = safe_position
#
#	var inventory := responsibilities.player_inventory
#
#	if inventory != null:
#		var held_instance := inventory.get_top_instance()
#
#		if held_instance in unsafe_items:
#			inventory.drop_top_item(safe_position)
#
#	print(
#		"Unsecured items remaining: ",
#		responsibilities.get_unsafe_items().size()
#	)
#
#	return responsibilities.has_secured_all_items()
#
#
#func complete_perfect_day() -> void:
#	if is_player_busy():
#		print("Cannot complete day during an activity.")
#		return
#
#	if not secure_items():
#		return
#
#	complete_writing()
#	hunger.register_meal()
#
#	for cat in responsibilities.cats:
#		if not cat.is_available():
#			continue
#
#		cat.register_meal()
#		cat.last_petted_day = day.current_day
#
#	if responsibilities.is_head_petting_required():
#		responsibilities.fisherman_head.last_petted_day = day.current_day
#
#	if warmth.is_heating_required():
#		hearth.ignite()
#
#	responsibilities.last_slept_day = day.current_day
#
#	print("Perfect day completed: ", day.current_day)
#
#	end_of_day_manager.request_end_of_day(day.current_day)
#
#
#func is_player_busy() -> bool:
#	return warmth.get_parent().get("activity_active") == true
#
#
#func force_spawn_altar() -> void:
#	if day.get_calendar().winter_day_offset <= 0:
#		print("Force spawn altar: Rough Mode required.")
#		return
#
#	if not day.is_regular_day:
#		print("Force spawn altar: Start a regular day first.")
#		return
#
#	if not is_instance_valid(ritual_altar):
#		push_warning("DebugController: RitualAltar not assigned.")
#		return
#
#	ritual_altar.set_available(true)
#	print("[DEBUG] Ritual altar revealed.")
