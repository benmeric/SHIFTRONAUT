extends Sprite2D
## Roketten kopan parça: döner, düşer, sonra kaybolur.

var vel := Vector2.ZERO
var spin := 0.0
var gravity := 0.0
var life := 0.0


func _process(delta: float) -> void:
	life += delta
	vel.y += gravity * delta
	position += vel * delta
	rotation += spin * delta
	if life > 3.0:
		modulate.a = maxf(0.0, 1.0 - (life - 3.0) / 1.5)
	if life > 4.5:
		queue_free()
