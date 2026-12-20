extends InteractableArea
class_name RoughRitualAltar

signal ritual_started
signal ritual_completed

const REQUIRED_CATS: Array[StringName] = [&"cat_1", &"cat_2"]
const MUSIC_CUE_FRAME := 7
const PhantomController = preload("res://Scripts/Characters/Fisherman/phantom_branko.gd")

@export_group("Ghost Meow")
@export var ghost_meows: Array[AudioStream] = []
@export var ghost_meow_volume_db := -10.0

@export_group("Red Flash")
@export var flash_colour := Color("#FF1830")
@export var flash_radius := 48.0
@export var flash_energy := 2.0
@export var flash_duration := 0.8
@export var flash_offset := Vector2.ZERO

@export_group("Final Ritual")
@export var ritual_center: Marker2D
@export_range(1.0, 200.0, 1.0) var walk_speed := 35.0
@export_range(1.0, 128.0, 1.0) var rise_height := 40.0
@export_range(0.1, 10.0, 0.1) var rise_duration := 3.0
@export var ritual_glow_radius := 64.0
@export var ritual_glow_energy := 2.0
@export_range(1.0, 10.0, 0.1) var ritual_cue_glow_multiplier := 2.5
@export var ritual_glow_offset := Vector2.ZERO

@export_group("Ascent Phantoms")
@export var phantom_branko: PhantomController
@export_range(1, 12, 1) var ritual_phantom_count := 5
@export_range(16.0, 128.0, 1.0) var ritual_phantom_radius := 44.0

@export_group("Ascent Ghost Sounds")
@export var ascent_birds: Array[AudioStream] = [
	preload("res://Assets/Audio/SFX/Bird 01 TEST.wav"),
	preload("res://Assets/Audio/SFX/Bird 02 TEST.wav")
]
@export var ascent_flute: AudioStream = preload(
	"res://Assets/Audio/OST/Fisherman motif (new).ogg"
)
@export var ascent_meows: Array[AudioStream] = [
	preload("res://Assets/Audio/SFX/cAtSSounds/Cat Meow 01 TEST.wav"),
	preload("res://Assets/Audio/SFX/cAtSSounds/Cat Meow 02 TEST.wav")
]
@export var ascent_birds_volume_db := -14.0
@export var ascent_flute_volume_db := -12.0
@export var ascent_meows_volume_db := -12.0

var deposited_cat_ids: Array[StringName] = []
var completed := false
var ritual_running := false
var available := false
var red_light: PointLight2D
var ghost_audio: AudioStreamPlayer2D
var flash_tween: Tween
var ritual_light: PointLight2D
var play_ritual_music: Callable
var ascent_audio_players: Array[AudioStreamPlayer] = []


func _ready() -> void:
	super._ready()

	red_light = PointLight2D.new()
	CandleLight.configure(red_light, flash_colour, flash_radius, flash_energy, flash_offset)
	red_light.enabled = false
	add_child(red_light)

	ghost_audio = AudioStreamPlayer2D.new()
	ghost_audio.bus = &"Ghost"
	ghost_audio.volume_db = ghost_meow_volume_db
	add_child(ghost_audio)

	set_available(available)


func set_available(value: bool) -> void:
	available = value
	visible = available
	enabled = available and not completed and not ritual_running

	if not available:
		if flash_tween != null:
			flash_tween.kill()
		if is_instance_valid(red_light):
			red_light.enabled = false
		if is_instance_valid(ghost_audio):
			ghost_audio.stop()
		if is_instance_valid(ritual_light):
			ritual_light.enabled = false


func can_interact(inventory_node: Inventory) -> bool:
	if not super.can_interact(inventory_node) or inventory_node == null:
		return false

	if deposited_cat_ids.size() == REQUIRED_CATS.size():
		return inventory_node.is_empty()

	var item := inventory_node.get_top_item()

	if item == null or item.item_id != &"raw_cat":
		return false

	var cat_id := StringName(item.get_meta(&"cat_id", &""))

	return cat_id in REQUIRED_CATS and cat_id not in deposited_cat_ids


func _on_interact(inventory_node: Inventory) -> void:
	if inventory_node.is_empty():
		perform_ritual(inventory_node.get_parent())
		return

	var item := inventory_node.get_top_item()
	deposited_cat_ids.append(StringName(item.get_meta(&"cat_id")))
	inventory_node.take_top_instance()

	var warmth_manager := inventory_node.get_parent().get_node_or_null("WarmthManager") as WarmthManager
	if warmth_manager != null:
		warmth_manager.set_warmth(warmth_manager.get_config().maximum_warmth)

	play_deposit_effects()


func play_deposit_effects() -> void:
	if not ghost_meows.is_empty():
		ghost_audio.stream = ghost_meows.pick_random()
		if ghost_audio.stream != null:
			ghost_audio.play()

	if flash_tween != null:
		flash_tween.kill()

	red_light.enabled = true
	red_light.energy = flash_energy

	flash_tween = create_tween()
	flash_tween.tween_property(red_light, "energy", 0.0, flash_duration)
	flash_tween.tween_callback(func(): red_light.enabled = false)


func perform_ritual(player) -> void:
	var sprite: AnimatedSprite2D = player.animated_sprite_2d

	# Do not lock the player if the new animations have not been set up.
	for animation in [&"death", &"cough"]:
		if not sprite.sprite_frames.has_animation(animation) or sprite.sprite_frames.get_frame_count(animation) == 0:
			push_warning("Ritual altar: missing Sophia animation '%s'." % animation)
			return

	if sprite.sprite_frames.get_frame_count(&"death") <= MUSIC_CUE_FRAME:
		push_warning("Ritual altar: death animation needs at least eight frames.")
		return

	if not player.start_activity(&"walking"):
		return

	ritual_running = true
	enabled = false

	var day_manager: DayManager = player.warmth_manager.day_manager
	if is_instance_valid(day_manager):
		day_manager.pause_timer()

	ritual_started.emit()

	if flash_tween != null:
		flash_tween.kill()
	red_light.enabled = false

	# The light follows the sprite during both the walk and the levitation.
	ritual_light = PointLight2D.new()
	ritual_light.name = "RitualLight"
	CandleLight.configure(
		ritual_light,
		flash_colour,
		ritual_glow_radius,
		ritual_glow_energy,
		ritual_glow_offset
	)
	ritual_light.range_z_max = 2
	sprite.add_child(ritual_light)

	var destination := ritual_center.global_position if is_instance_valid(ritual_center) else global_position
	var displacement: Vector2 = destination - player.global_position

	if not is_zero_approx(displacement.x):
		player.nodes_to_flip.scale.x = signf(displacement.x)

	if displacement.length() > 0.1:
		var walk := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		walk.tween_property(
			player, "global_position", destination,
			displacement.length() / maxf(walk_speed, 1.0)
		)
		await walk.finished

	player.global_position = destination
	player.velocity = Vector2.ZERO

	player.activity_animation = &"death"
	await play_ritual_animation(sprite, &"death")

	# The ascent animation is independent of the death and cough animations.
	# Its length does not control the duration of the levitation.
	if sprite.sprite_frames.has_animation(&"frontsophia") and sprite.sprite_frames.get_frame_count(&"frontsophia") > 0:
		player.activity_animation = &"frontsophia"
		sprite.play(&"frontsophia")
		sprite.set_frame_and_progress(0, 0.0)
	else:
		push_warning("Ritual altar: missing 'frontsophia' animation; holding the death pose.")

	# Reveal the witnesses as Sophia begins to levitate.
	if is_instance_valid(phantom_branko):
		phantom_branko.spawn_ritual_circle(
			destination, ritual_phantom_count, ritual_phantom_radius, rise_duration * 0.5
		)

	# Move the artwork, not the player body or the camera.
	var rise := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	rise.tween_property(
		sprite, "position:y", sprite.position.y - rise_height, rise_duration
	)
	# Stagger the three ghost sounds across the ascent.
	add_ascent_sound(rise, pick_ascent_sound(ascent_birds), ascent_birds_volume_db, 0.0, "AscentBirds")
	add_ascent_sound(rise, ascent_flute, ascent_flute_volume_db, 0.2, "AscentFlute")
	add_ascent_sound(rise, pick_ascent_sound(ascent_meows), ascent_meows_volume_db, 0.5, "AscentMeows")
	await rise.finished
	clear_ascent_sounds()

	if is_instance_valid(phantom_branko):
		phantom_branko.clear_ritual_phantoms()

	player.activity_animation = &"cough"
	await play_ritual_animation(sprite, &"cough")

	# Hold Sophia in the air for the continuation of the ritual.
	completed = true
	ritual_running = false
	ritual_completed.emit()


func pick_ascent_sound(sounds: Array[AudioStream]) -> AudioStream:
	return null if sounds.is_empty() else sounds.pick_random()


func add_ascent_sound(
	rise: Tween,
	stream: AudioStream,
	volume_db: float,
	start_fraction: float,
	audio_name: String
) -> void:
	if stream == null:
		return

	var audio := AudioStreamPlayer.new()
	audio.name = audio_name
	audio.bus = &"Ghost"
	audio.stream = stream
	audio.volume_db = volume_db
	add_child(audio)
	ascent_audio_players.append(audio)

	# Use the same tween as Sophia's ascent so sounds cannot start late.
	rise.parallel().tween_callback(audio.play).set_delay(rise_duration * start_fraction)
	rise.parallel().tween_property(
		audio, "volume_db", -80.0, rise_duration * 0.2
	).set_delay(rise_duration * 0.8)


func clear_ascent_sounds() -> void:
	for audio in ascent_audio_players:
		audio.stop()
		audio.queue_free()

	ascent_audio_players.clear()


func play_ritual_animation(sprite: AnimatedSprite2D, animation: StringName) -> void:
	# A looping animation would never emit animation_finished.
	sprite.sprite_frames.set_animation_loop(animation, false)
	sprite.play(animation)
	sprite.set_frame_and_progress(0, 0.0)

	if animation == &"death":
		# The eighth visible frame is index 7.
		while sprite.frame < MUSIC_CUE_FRAME:
			await sprite.frame_changed

		sprite.pause()
		# Let AnimatedSprite2D finish its current frame-update callback
		# before setting the exact held frame.
		await get_tree().process_frame
		sprite.set_frame_and_progress(MUSIC_CUE_FRAME, 0.0)

		# Intensify the red light on the same frame as the music cue.
		if is_instance_valid(ritual_light):
			ritual_light.energy = ritual_glow_energy * ritual_cue_glow_multiplier

		# Wait for the epilogue manager's asynchronous music fade.
		if play_ritual_music.is_valid():
			await play_ritual_music.call()

		sprite.play(animation)

	await sprite.animation_finished
