
extends State


func enter() -> void:
	var sprite: AnimatedSprite2D = context.animated_sprite_2d
	var animation: StringName = context.activity_animation

	if sprite.sprite_frames.has_animation(animation):
		sprite.play(animation)

	elif sprite.sprite_frames.has_animation(&"interact"):
		sprite.play(&"interact")

	else:
		sprite.play(&"idle")
