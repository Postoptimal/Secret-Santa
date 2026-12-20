extends RefCounted
class_name ResponsibilityFeedback

const NEGLIGENCE_THRESHOLDS := [0.75, 0.50, 0.30, 0.20, 0.10]
const MAX_NEGLIGENCE_ENDING := 8

const SOURCE_FEEDBACK := {
	&"fishing_rod": "Diligence_Fishing",
	&"axe": "Diligence_Woodcutting"
}

var day: DayManager
var responsibility_note: ResponsibilityNote
var feedback_duration := 3.0
var negligence_duration := 3.5
var feedback_remaining := 0.0
var completed_responsibilities: Dictionary = {}
var feedback_ids := PackedStringArray()
var pending_negligence := PackedStringArray()
var negligence_queue := PackedStringArray()


func setup(day_manager: DayManager, note: ResponsibilityNote, nodes: Array[Node]) -> void:
	day = day_manager
	responsibility_note = note
	if not is_instance_valid(responsibility_note):
		return
	for node in nodes:
		if node is ResourceSource:
			node.resource_generated.connect(_on_resource_generated.bind(node))

	var manager := responsibility_note.responsibility_manager
	if manager == null:
		return

	manager.day_manager.day_started.connect(_reset_responsibility_feedback)
	manager.responsibilities_evaluated.connect(_on_responsibilities_evaluated)

	var events: Array[Signal] = [
		manager.typewriter.writing_performed,
		manager.hunger_manager.player_ate,
		manager.hearth.hearth_lit
	]
	for cat in manager.cats:
		events.append(cat.cat_ate)
		events.append(cat.cat_petted)
	if manager.fisherman_head != null:
		events.append(manager.fisherman_head.head_petted)
	for event in events:
		event.connect(_on_responsibility_changed)


func _reset_responsibility_feedback(_day: int) -> void:
	completed_responsibilities.clear()
	feedback_ids.clear()
	negligence_queue = pending_negligence.duplicate()
	pending_negligence.clear()
	feedback_remaining = negligence_duration if not negligence_queue.is_empty() else 0.0


func note_diligence(text_id: String, repeatable: bool = false) -> void:
	if not repeatable and completed_responsibilities.has(text_id):
		return
	completed_responsibilities[text_id] = true
	if text_id not in feedback_ids:
		feedback_ids.append(text_id)
	if negligence_queue.is_empty():
		feedback_remaining = feedback_duration


func _on_responsibility_changed(_day: int = -1) -> void:
	if day.is_introduction or day.is_epilogue or not responsibility_note.has_been_read:
		return
	var checklist := responsibility_note.responsibility_manager.get_applicable_checklist()
	var tasks := {
		"Diligence_Writing": checklist.get("writing", false),
		"Diligence_Meals": checklist.get("eating", false),
		"Diligence_Heating": checklist.get("heating", false),
		"Diligence_Feeding_Cats": group_completed(checklist, "feeding_"),
		"Diligence_Comforting_Cats": group_completed(checklist, "petting_cat_"),
		"Diligence_Branko": checklist.get("petting_branko", false)
	}
	for text_id in tasks:
		if tasks[text_id]:
			note_diligence(text_id)


func group_completed(checklist: Dictionary, prefix: String) -> bool:
	var found := false
	for task in checklist:
		if String(task).begins_with(prefix):
			if not checklist[task]:
				return false
			found = true
	return found


func get_feedback_message() -> String:
	var thoughts := PackedStringArray()
	for text_id in feedback_ids:
		thoughts.append(NovelScript.get_text(text_id))
	var shortcut := ""
	if GameData.tutorials_enabled:
		shortcut = NovelScript.get_text("Feedback_Check_Responsibilities") % InputSettings.get_tutorial_binding_text("open_tasks")
	return PlayerMessageDisplay.combine_hints([" ".join(thoughts), shortcut])


func has_negligence() -> bool:
	return not negligence_queue.is_empty()


func has_diligence() -> bool:
	return feedback_remaining > 0.0


func get_message() -> String:
	return negligence_queue[0] if has_negligence() else get_feedback_message()


# Only advance once the display has finished fading in.
func advance(delta: float) -> void:
	feedback_remaining = maxf(0.0, feedback_remaining - delta)
	if feedback_remaining > 0.0:
		return
	if not has_negligence():
		feedback_ids.clear()
		return
	negligence_queue.remove_at(0)
	if not negligence_queue.is_empty():
		feedback_remaining = negligence_duration
	elif not feedback_ids.is_empty():
		feedback_remaining = feedback_duration


func _on_responsibilities_evaluated(_day: int, _penalty: float, penalties: Dictionary) -> void:
	pending_negligence.clear()
	var neglected_ids := PackedStringArray()
	for task in penalties:
		var id := String(task)
		if id.begins_with("feeding_"):
			id = "feeding_cats"
		elif id.begins_with("petting_") and id != "petting_branko":
			id = "petting_cats"
		var text_id := "Negligence_Action_" + id
		if text_id not in neglected_ids and not NovelScript.get_text(text_id).is_empty():
			neglected_ids.append(text_id)

	var starting_severity := get_negligence_severity()
	var template := NovelScript.get_text("Feedback_Negligence_Template")
	for i in range(neglected_ids.size()):
		var severity := mini(starting_severity + i, MAX_NEGLIGENCE_ENDING)
		pending_negligence.append(template % [
			NovelScript.get_text(neglected_ids[i]),
			NovelScript.get_text("Negligence_Ending_%d" % severity)
		])


func get_negligence_severity() -> int:
	var sanity_manager := responsibility_note.responsibility_manager.sanity_manager
	if not is_instance_valid(sanity_manager):
		return 0
	var ratio := sanity_manager.get_sanity_ratio()
	var severity := 0
	for threshold in NEGLIGENCE_THRESHOLDS:
		if ratio < threshold:
			severity += 1
	return severity


func _on_resource_generated(_item: ItemNode, source: ResourceSource) -> void:
	if is_instance_valid(responsibility_note) and responsibility_note.has_been_read and SOURCE_FEEDBACK.has(source.required_item_id):
		note_diligence(SOURCE_FEEDBACK[source.required_item_id], true)
