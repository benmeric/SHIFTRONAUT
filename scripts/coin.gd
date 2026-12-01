extends Node2D
## Toplanabilir coin: dönen altın para. Topla -> yakıt + kalıcı coin.

var vel := Vector2.ZERO
var radius := 14.0
var taken := false
var t := 0.0


func _ready() -> void:
	t = randf() * 3.0


func _process(delta: float) -> void:
	t += delta
	position += vel * delta
	queue_redraw()


func _draw() -> void:
	var sx := absf(cos(t * 3.5)) * 0.85 + 0.15        # dönüyormuş gibi
	draw_circle(Vector2.ZERO, radius * 1.7, Color(1.0, 0.85, 0.3, 0.12))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(sx, 1.0))
	draw_circle(Vector2.ZERO, radius, Color(0.72, 0.45, 0.05))
	draw_circle(Vector2.ZERO, radius * 0.86, Color(1.0, 0.78, 0.18))
	draw_circle(Vector2.ZERO, radius * 0.62, Color(0.95, 0.66, 0.1))
	draw_rect(Rect2(-radius * 0.14, -radius * 0.42, radius * 0.28, radius * 0.84), Color(1.0, 0.9, 0.45))
	draw_arc(Vector2.ZERO, radius * 0.86, PI * 1.1, PI * 1.6, 8, Color(1, 1, 0.85, 0.9), 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
