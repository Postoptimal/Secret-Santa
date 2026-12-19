extends RefCounted
class_name DomesticThoughts

var delay := 3.0
var duration := 4.0

var shown: Dictionary = {}
var resolved_thoughts: Dictionary = {}

var current_id := ""
var elapsed := 0.0


func get_message(
	day: DayManager,
	warmth: WarmthManager,
	delta: float,
	force: bool = false
) -> String:
	if (
		day == null
		or warmth == null
		or day.current_day < 1
		or day.current_day > 12
		or warmth.current_location != WarmthManager.Location.COTTAGE
	):
		interrupt()
		return ""

	var phase := "Night" if day.is_night else "Day"
	var prefix := "Domestic" if day.current_day < 5 else "Loss"
	var id := "%s_%s_%d" % [prefix, phase, day.current_day]

	if current_id != id:
		interrupt()
		current_id = id

	if shown.has(id):
		return ""

	if force:
		elapsed = maxf(elapsed, delay)

	elapsed += delta

	if elapsed < delay:
		return ""

	if elapsed >= delay + duration:
		shown[id] = true
		return ""

	return get_thought_text(id, day, warmth)


func get_thought_text(
	id: String,
	day: DayManager,
	warmth: WarmthManager
) -> String:
	if not resolved_thoughts.has(id):
		resolved_thoughts[id] = resolve_thought(
			id,
			day,
			warmth
		)

	return NovelScript.get_text(resolved_thoughts[id])


func resolve_thought(
	id: String,
	day: DayManager,
	warmth: WarmthManager
) -> String:
	if day.current_day < 6:
		return id

	var sanity_manager := warmth.get_parent().get_node_or_null(
		"SanityManager"
	) as SanityManager

	var sanity := 1.0

	if is_instance_valid(sanity_manager):
		sanity = sanity_manager.get_sanity_ratio()

	var chance := clampf(
		(0.75 - sanity) / 0.50,
		0.0,
		1.0
	)

	if randf() < chance:
		var phase := "Night" if day.is_night else "Day"

		return "Corrupted_%s_%d" % [
			phase,
			day.current_day
		]

	return id if day.current_day <= 8 else ""


func is_comforting_thought() -> bool:
	var id: String = resolved_thoughts.get(
		current_id,
		current_id
	)

	return (
		id.begins_with("Domestic_")
		or id.begins_with("Corrupted_")
	)


func interrupt() -> void:
	if not current_id.is_empty() and elapsed >= delay:
		shown[current_id] = true

	current_id = ""
	elapsed = 0.0
