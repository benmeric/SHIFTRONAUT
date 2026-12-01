extends SceneTree
# Kullanım: -- <strateji>   hold | stop | random | smart
var game
var frame := 0
var strat := "hold"
var rng := RandomNumberGenerator.new()
var toggle_t := 0.0
var pressing := false
func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: strat = args[0]
	rng.seed = 5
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
func _process(delta):
	frame += 1
	if frame == 5: _press(true)
	elif frame == 8: _press(false)
	elif frame > 12:
		var in_space: bool = game.rocket.in_space
		match strat:
			"hold": _press(true)
			"stop": _press(not in_space)
			"smart": _press(_smart_choice() or not in_space)
			"random":
				toggle_t -= delta
				if toggle_t <= 0: toggle_t = rng.randf_range(0.2, 1.2); _press(rng.randf() < 0.6 or not in_space)
	if game.state == 4:
		print(strat, ": GAMEOVER t=%.1fs max_km=%d" % [frame/60.0, int(game.max_alt*0.1)])
		return true
	if frame > 60*240:
		print(strat, ": survived 240s, alt km=", int(game.max_alt*0.1))
		return true
	return false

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
func _smart_choice() -> bool:
	return _danger(true) <= _danger(false)
