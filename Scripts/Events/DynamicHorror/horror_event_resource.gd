extends Resource
class_name HorrorEventResource

enum SanityRequirement {
	MEDIUM,
	LOW,
	CRITICAL
}

enum EventType {
	TEMPORARY,
	PERSISTENT
}

@export_group("Identity")
@export var event_id: StringName
@export var event_name: String
@export var enabled: bool = true

@export_group("Eligibility")
@export_range(1, 12, 1) var minimum_day: int = 5
@export_range(1, 12, 1) var maximum_day: int = 12

@export var required_sanity: SanityRequirement = (
	SanityRequirement.MEDIUM
)

@export_group("Behaviour")
@export var event_type: EventType = EventType.TEMPORARY
@export var repeatable: bool = false
@export var event_scene: PackedScene
