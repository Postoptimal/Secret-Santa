
extends Node

@export_group("References")
@export var cold_breath: ColdBreath
@export var sprite: AnimatedSprite2D

@export_group("Shivering")
@export var shiver_strength: float = 0.9
@export var shiver_frequency: float = 7.0
@export var shiver_duration: float = 0.6
@export var minimum_interval: float = 3.0
@export var maximum_interval: float = 6.0

var shiver_delay: float = 0.0
var shiver_time: float = 0.0
var shivering: bool = false


func _process(delta: float) -> void:
	if not is_instance_valid(cold_breath):
		return

	if not cold_breath.is_exposed_to_cold():
		shivering = false
		shiver_time = 0.0
		shiver_delay = 0.0
		set_shiver_offset(0.0)
		return

	if shivering:
		shiver_time += delta

		if shiver_time >= shiver_duration:
			shivering = false
			set_shiver_offset(0.0)

			shiver_delay = randf_range(
				minimum_interval,
				maximum_interval
			)

			return

		var envelope := sin(
			PI * shiver_time / shiver_duration
		)

		var offset := sin(
			shiver_time * TAU * shiver_frequency
		) * shiver_strength * envelope

		set_shiver_offset(offset)
		return

	shiver_delay -= delta

	if shiver_delay <= 0.0:
		shivering = true
		shiver_time = 0.0


func set_shiver_offset(offset: float) -> void:
	if not is_instance_valid(sprite):
		return

	var shader_material := sprite.material as ShaderMaterial

	if shader_material == null:
		return

	shader_material.set_shader_parameter(
		"cold_shiver_offset",
		offset
	)
