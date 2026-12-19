extends RefCounted
class_name DomesticThoughts

var delay := 3.0
var duration := 4.0

var shown: Dictionary = {}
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
		or day.current_day > 8
		or warmth.current_location != WarmthManager.Location.COTTAGE
	):
		interrupt()
		return ""

	var phase := "Night" if day.is_night else "Day"
	var prefix := "Loss" if day.current_day >= 5 else "Domestic"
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

	return NovelScript.get_text(id)


func interrupt() -> void:
	if not current_id.is_empty() and elapsed >= delay:
		shown[current_id] = true

	current_id = ""
	elapsed = 0.0
