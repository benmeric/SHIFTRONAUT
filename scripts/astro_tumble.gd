extends "res://scripts/astronaut.gd"
## Roket patlayınca fırlayan, takla atan astronot.

var vel := Vector2.ZERO
var spin := 0.0
var grav := 0.0
var life := 0.0


func _ready() -> void:
	walking = true   # kollar/bacaklar çırpınsın


func _process(delta: float) -> void:
	super(delta)
	life += delta
	vel.y += grav * delta
	position += vel * delta
	rotation += spin * delta
	if life > 12.0:
		queue_free()
