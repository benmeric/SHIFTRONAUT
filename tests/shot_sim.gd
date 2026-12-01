extends SceneTree
# Belirli karelerde ekran görüntüsü alır. Akıllı bot gibi oynar.
var game
var frame := 0
var pressing := false
var shots := {90: "01_walk", 230: "02_tower", 300: "03_elevator", 372: "04_board", 430: "05_ready", 470: "06_liftoff", 578: "07_booster_sep", 600: "08_after", 790: "09_core_sep", 830: "10_capsule", 1400: "11_space", 2600: "12_deep"}
func _initialize():
	game = load("res://scenes/Main.tscn").instantiate()
	game.skip_menu = true
	root.add_child(game)
func _press(p):
	if p != pressing:
		var ev := InputEventKey.new()
		ev.keycode = KEY_SHIFT
		ev.physical_keycode = KEY_SHIFT
		ev.pressed = p
		Input.parse_input_event(ev)
	pressing = p
func _danger(hold: bool) -> float:
	var r = game.rocket
	var vy: float = r.velocity.y
	var y: float = r.position.y
	var dt := 1.0 / 40.0
	var worst := 0.0
	var offs: Array = []
	for c in r.get_collision_circles(): offs.append([c[0] - r.global_position, c[1]])
	for i in 100:
		if hold: vy = maxf(vy - 950.0 * dt, -360.0)
		else: vy = lerpf(vy, 0.0, 1.0 - exp(-1.8 * dt))
		y += vy * dt
		var tt := (i + 1) * dt
		for h in game.hazards_root.get_children():
			var hp: Vector2 = h.position + h.vel * tt
			for o in offs:
				var op: Vector2 = o[0]
				var orad: float = o[1]
				if hp.distance_to(Vector2(640, y) + op) < orad + h.hit_radius + 10.0:
					worst = maxf(worst, 1.0 / (1.0 + tt))
	return worst
func _process(delta):
	frame += 1
	if frame > 440:
		if game.rocket.in_space: _press(_danger(true) <= _danger(false))
		else: _press(true)
	if shots.has(frame):
		var img := root.get_texture().get_image()
		img.save_png("user://%s.png" % shots[frame])
	if frame > 2600: return true
	return false
