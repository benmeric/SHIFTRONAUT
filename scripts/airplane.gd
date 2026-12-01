extends Node2D
## Kalkışta roketin önünden geçen büyük yolcu uçağı (koddan çizilir).

var vel := Vector2.ZERO
var t := 0.0
var crashed := false
var spin := 0.0


## Çarpışma daireleri (gövde boyunca): [global konum, yarıçap]
func get_collision_circles() -> Array:
	var out: Array = []
	var sc := absf(global_scale.y)
	for x in [-220.0, -120.0, -20.0, 80.0, 180.0, 240.0]:
		out.append([to_global(Vector2(x, 2.0)), 30.0 * sc])
	out.append([to_global(Vector2(-60.0, 40.0)), 26.0 * sc])   # kanat/motor
	return out


## Roketle çarpışınca: döne döne düşer
func crash() -> void:
	crashed = true
	spin = 1.6 * signf(vel.x)
	vel = Vector2(vel.x * 0.4, -60.0)


func _process(delta: float) -> void:
	t += delta
	if crashed:
		vel.y += 420.0 * delta
		rotation += spin * delta
	position += vel * delta
	if t > 14.0:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var white := Color(0.96, 0.97, 0.98)
	var belly := Color(0.8, 0.83, 0.87)
	var gray := Color(0.62, 0.65, 0.7)
	var dark := Color(0.18, 0.2, 0.25)
	var blue := Color(0.12, 0.32, 0.72)
	var red := Color(0.86, 0.2, 0.18)
	# kondensasyon izi
	for e in [Vector2(-10, 44), Vector2(30, 44)]:
		draw_colored_polygon(PackedVector2Array([e + Vector2(0, -3), e + Vector2(-900, -10), e + Vector2(-900, 14), e + Vector2(0, 5)]), Color(1, 1, 1, 0.18))
	# arka yatay stabilizör (uzak taraf)
	draw_colored_polygon(PackedVector2Array([Vector2(-200, -12), Vector2(-262, -26), Vector2(-268, -18), Vector2(-212, -2)]), gray.darkened(0.2))
	# gövde
	var body := PackedVector2Array()
	body.append(Vector2(-262, -22))
	body.append(Vector2(190, -30))
	for i in 9:
		var a := -PI / 2.0 + PI * i / 8.0
		body.append(Vector2(200 + cos(a) * 62.0, sin(a) * 30.0))
	body.append(Vector2(190, 30))
	body.append(Vector2(-150, 30))
	body.append(Vector2(-262, -4))
	draw_colored_polygon(body, white)
	draw_colored_polygon(PackedVector2Array([Vector2(-150, 30), Vector2(190, 30), Vector2(240, 18), Vector2(-120, 12), Vector2(-240, -2), Vector2(-262, -4)]), belly)
	# şerit
	draw_colored_polygon(PackedVector2Array([Vector2(-250, 2), Vector2(235, 6), Vector2(240, 11), Vector2(-245, 8)]), blue)
	draw_colored_polygon(PackedVector2Array([Vector2(-245, 9), Vector2(240, 12), Vector2(238, 15), Vector2(-240, 13)]), red)
	# dikey kuyruk
	draw_colored_polygon(PackedVector2Array([Vector2(-195, -26), Vector2(-262, -132), Vector2(-226, -132), Vector2(-140, -28)]), blue)
	draw_colored_polygon(PackedVector2Array([Vector2(-240, -96), Vector2(-226, -132), Vector2(-212, -132), Vector2(-222, -100)]), red)
	# pencereler
	var x := -150.0
	while x < 175.0:
		draw_rect(Rect2(x, -12, 7, 8), dark)
		x += 15.0
	# kokpit camı
	draw_colored_polygon(PackedVector2Array([Vector2(214, -16), Vector2(238, -14), Vector2(248, -6), Vector2(218, -6)]), dark)
	# kapılar
	for dx in [-170.0, 150.0]:
		draw_rect(Rect2(dx, -20, 14, 34), Color(0.75, 0.78, 0.82), false, 1.5)
	# kanat (yakın taraf) + motor
	draw_colored_polygon(PackedVector2Array([Vector2(40, 16), Vector2(-40, 16), Vector2(-120, 64), Vector2(-80, 66)]), gray)
	draw_rect(Rect2(-30, 34, 80, 24), Color(0.85, 0.87, 0.9))
	draw_circle(Vector2(50, 46), 12.0, Color(0.85, 0.87, 0.9))
	draw_circle(Vector2(52, 46), 8.0, dark)
	draw_rect(Rect2(-30, 52, 80, 6), gray)
	# yanıp sönen ışık
	if fmod(t, 0.8) < 0.15:
		draw_circle(Vector2(-262, -132), 5.0, Color(1, 0.2, 0.2))
		draw_circle(Vector2(-262, -132), 12.0, Color(1, 0.2, 0.2, 0.3))
