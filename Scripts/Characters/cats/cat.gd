extends Animal
class_name Cat


func _init() -> void:
	starvation_days = GameData.CAT_STARVATION_DAYS
	starvation_penalty = GameData.CAT_STARVATION_PENALTY
	petting_duration = GameData.PETTING_ANIMATION_DURATION
	petting_sanity_gain = GameData.PETTING_SANITY_GAIN
