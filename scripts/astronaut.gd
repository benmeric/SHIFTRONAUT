extends Node2D
## Astronot: koddan çizilir. Orijin ayakların altı, sağa bakar.

var walking := false
var phase := 0.0


func _process(delta: float) -> void:
	if walking:
		phase += delta * 9.0
	else:
		phase = lerpf(phase, roundf(phase / PI) * PI, 1.0 - exp(-10.0 * delta))
	queue_redraw()


func _draw() -> void:
	var suit := Color(0.95, 0.95, 0.97)
	var suit_dark := Color(0.78, 0.79, 0.84)
	var boot := Color(0.35, 0.37, 0.42)
	var swing := sin(phase) * 7.0
	var bob := absf(sin(phase)) * 2.0

	# Arka bacak + kol
	draw_line(Vector2(-3, -18 - bob), Vector2(-3 - swing, -2), suit_dark, 7.0)
	draw_rect(Rect2(-3 - swing - 4, -5, 10, 5), boot)
	draw_line(Vector2(0, -36 - bob), Vector2(swing * 0.8 + 1, -22 - bob), suit_dark, 5.0)

	# Sırt çantası
	draw_rect(Rect2(-14, -42 - bob, 8, 20), Color(0.7, 0.71, 0.76))

	# Gövde
	draw_rect(Rect2(-8, -42 - bob, 16, 25), suit)
	draw_rect(Rect2(-2, -36 - bob, 7, 5), Color(0.86, 0.2, 0.18))  # yama

	# Ön bacak + kol
	draw_line(Vector2(3, -18 - bob), Vector2(3 + swing, -2), suit, 7.0)
	draw_rect(Rect2(3 + swing - 4, -5, 10, 5), boot)
	draw_line(Vector2(2, -36 - bob), Vector2(-swing * 0.8 + 3, -22 - bob), suit, 5.0)

	# Kask
	draw_circle(Vector2(1, -51 - bob), 11.0, suit)
	draw_circle(Vector2(5, -51 - bob), 7.0, Color(0.12, 0.3, 0.62))
	draw_circle(Vector2(3, -54 - bob), 2.2, Color(1, 1, 1, 0.75))
