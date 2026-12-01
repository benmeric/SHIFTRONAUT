extends Node2D
## Ana oyun yöneticisi.
## Akış: INTRO (astronot yürür) -> BOARDING (asansör, rokete biner) -> READY (SHIFT bekle)
##       -> FLYING (atmosfer, sonra uzay + tehlikeler) -> GAMEOVER (SHIFT ile tekrar)

const WD := preload("res://scripts/world_data.gd")
const Loc := preload("res://scripts/loc.gd")
const FX := preload("res://scripts/fx.gd")
const HazardScript := preload("res://scripts/hazard.gd")
const DebrisScript := preload("res://scripts/debris.gd")

enum State { INTRO, BOARDING, READY, FLYING, GAMEOVER, MENU }

var PAD_Y := -35.0                # rampa yüzeyi = sahnedeki Rocket düğümünün y'si
var ROCKET_X := 640.0              # sahnedeki Rocket düğümünün x'i
var ASTRO_START_X := 142.0        # sahnedeki World/Base/AstroStart
var ELEVATOR_X := 615.0           # sahnedeki World/Base/Elevator
var ELEVATOR_TOP := -212.0        # sahnedeki World/Base/ElevatorTop
const ROCKET_SCREEN_OFFSET := 190.0
const SPAWN_DIST := 960.0         # tehlikelerin roketten yatay doğma uzaklığı
const SAVE_PATH := "user://save.cfg"
const CoinScript := preload("res://scripts/coin.gd")

@onready var bg = $Background/SpaceBackground
@onready var earth = $World/Earth
@onready var elevator = get_node_or_null("World/Base/Elevator")
@onready var astronaut = $World/Astronaut
@onready var rocket = $World/Rocket
@onready var hazards_root: Node2D = $World/Hazards
@onready var fx_root: Node2D = $World/FX
@onready var camera: Camera2D = $Camera2D
@onready var engine_audio = $EngineAudio
@onready var hud = $HUD/HudDraw

var state: int = State.INTRO
var rng := RandomNumberGenerator.new()
var spawn_timer := 1.5
var max_alt := 0.0
var best_alt := 0.0
var zone_index := 0
var shake := 0.0
var need_release := false
var gameover_delay := 0.0
var intro_tween: Tween
var next_body := 0
var total_coins := 0
var run_coins := 0
var coins_root: Node2D
var next_coin_alt := 0.0
var fuel_empty_t := 0.0
var plane_done := false
var skip_menu := false     # testler için: menüyü atla
var menu
var shake_mult := 1.0
var go_hold := 0.0
var go_armed := false
var plane: Node2D = null          # sıradaki gök cismi (geçerken adı yazılır)


func _ready() -> void:
	rng.randomize()
	_ensure_input()
	# Arka plan müziği: tamamen kodla üretilir (dosya yok), "Music" veriyolunda çalar
	add_child(load("res://scripts/music.gd").new())
	# Yerleşimi sahneden oku (editörde sürükleyerek ayarlanabilir)
	PAD_Y = rocket.position.y
	ROCKET_X = rocket.position.x
	var m = get_node_or_null("World/Base/AstroStart")
	if m:
		ASTRO_START_X = m.position.x
	if elevator:
		ELEVATOR_X = elevator.position.x
	m = get_node_or_null("World/Base/ElevatorTop")
	if m:
		ELEVATOR_TOP = m.position.y
	if elevator == null:
		push_warning("Main.tscn'de World/Base yok! Editörde sahneyi diskten yeniden yükle.")
		elevator = Node2D.new()
		elevator.set_script(load("res://scripts/elevator.gd"))
		$World.add_child(elevator)
	_load_save()
	rocket.ground_y = PAD_Y
	rocket.space_alt = WD.SPACE_ALT
	rocket.position = Vector2(ROCKET_X, PAD_Y)
	rocket.hit.connect(_on_rocket_hit)
	rocket.destroyed.connect(_on_rocket_destroyed)
	rocket.staged.connect(_on_rocket_staged)
	rocket.debris_parent = fx_root
	# Bulut katmanı: biri roketin arkasında, biri önünde
	var DeckScript = load("res://scripts/cloud_deck.gd")
	var back_deck = DeckScript.new()
	$World.add_child(back_deck)
	$World.move_child(back_deck, rocket.get_index())
	var front_deck = DeckScript.new()
	front_deck.front = true
	$World.add_child(front_deck)
	hud.set_hp(rocket.hp, rocket.max_hp)
	hud.zone_index = 0
	coins_root = Node2D.new()
	$World.add_child(coins_root)
	$World.move_child(coins_root, hazards_root.get_index())
	_apply_fuel_level()
	hud.best_px = best_alt
	menu = load("res://scripts/menu.gd").new()
	$HUD.add_child(menu)
	menu.visible = false
	menu.play.connect(_menu_play)
	menu.settings_changed.connect(_on_settings_changed)
	menu.reset_save.connect(_on_reset_save)
	menu.moved.connect(func(): engine_audio.coin())
	menu.activated.connect(func(): engine_audio.pop())
	_load_settings()
	if skip_menu:
		_start_intro()
	else:
		_enter_menu()
	_update_camera(0.0)


func _ensure_input() -> void:
	# project.godot'da zaten var; yine de güvence
	if not InputMap.has_action("thrust"):
		InputMap.add_action("thrust")
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_SHIFT
		InputMap.action_add_event("thrust", ev)


# ---------------------------------------------------------------- intro

func _start_intro() -> void:
	state = State.INTRO
	astronaut.visible = true
	astronaut.modulate.a = 1.0
	astronaut.position = Vector2(ASTRO_START_X, 0)
	astronaut.walking = true
	elevator.platform_y = 0.0
	earth.arm_extend = 1.0
	rocket.door_open = true
	hud.show_banner(Loc.t("banner_mission"), Loc.t("banner_mission_sub"))
	intro_tween = create_tween()
	intro_tween.tween_property(astronaut, "position:x", ELEVATOR_X, 3.0)
	intro_tween.tween_callback(_astro_stop)
	intro_tween.tween_interval(0.3)
	intro_tween.tween_property(astronaut, "position:y", ELEVATOR_TOP, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	intro_tween.parallel().tween_property(elevator, "platform_y", ELEVATOR_TOP, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	intro_tween.tween_callback(_astro_walk)
	intro_tween.tween_property(astronaut, "position:x", ROCKET_X + 8.0, 0.8)
	intro_tween.parallel().tween_property(astronaut, "modulate:a", 0.0, 0.5).set_delay(0.3)
	intro_tween.tween_callback(_boarded)


func _astro_stop() -> void:
	astronaut.walking = false
	state = State.BOARDING


func _astro_walk() -> void:
	astronaut.walking = true


func _skip_intro() -> void:
	need_release = true
	_boarded()


func _boarded() -> void:
	if intro_tween and intro_tween.is_valid():
		intro_tween.kill()
	astronaut.visible = false
	astronaut.walking = false
	elevator.platform_y = ELEVATOR_TOP
	rocket.door_open = false
	state = State.READY
	hud.show_prompt(Loc.t("prompt_launch"))


# ---------------------------------------------------------------- döngü

# ---------------------------------------------------------------- SHIFT takibi
# SHIFT'i InputMap yerine doğrudan tuş olaylarından takip ediyoruz:
#  - Tekrar (echo) olayları yok sayılır
#  - Sol ve sağ SHIFT ayrı izlenir
#  - Pencere odağı kaybolursa (örn. Windows "Yapışkan Tuşlar" penceresi açılırsa)
#    bırakma olayı hiç gelmeyebilir -> gazı zorla keseriz, takılı kalmaz.

var shift_down := {}       # konum (sol/sağ) -> basılı mı
var thrust_held := false
var prev_held := false


func _input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or k.echo:
		return
	if k.pressed and (k.keycode == KEY_F11 or k.physical_keycode == KEY_F11):
		_toggle_fullscreen()
		return
	if k.keycode == KEY_SHIFT or k.physical_keycode == KEY_SHIFT:
		shift_down[k.location] = k.pressed
		thrust_held = shift_down.values().has(true)


## F11 veya ayarlar satırıyla tam ekranı aç/kapat ve kaydet
func _toggle_fullscreen() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var go_full := DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if go_full
			else DisplayServer.WINDOW_MODE_WINDOWED)
	menu.settings["fullscreen"] = go_full
	_save()
	var msg := Loc.t("fs_on") if go_full else Loc.t("fs_off")
	if menu.visible:
		menu.flash(msg)
	else:
		hud.toast(msg)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT \
			or what == NOTIFICATION_APPLICATION_PAUSED:
		_release_thrust()


func _release_thrust() -> void:
	shift_down.clear()
	thrust_held = false
	Input.action_release("thrust")


func _process(delta: float) -> void:
	var just_pressed := thrust_held and not prev_held
	prev_held = thrust_held
	var pressed := thrust_held
	if need_release:
		if not pressed:
			need_release = false
		pressed = false

	match state:
		State.INTRO, State.BOARDING:
			if just_pressed:
				_skip_intro()
		State.READY:
			if pressed:
				_launch()
		State.FLYING:
			_update_flying(delta, pressed)
		State.GAMEOVER:
			gameover_delay -= delta
			if gameover_delay <= 0.0:
				if not thrust_held:
					if go_armed and go_hold > 0.0 and go_hold < 0.8:
						_restart()
					go_armed = true
					go_hold = 0.0
				elif go_armed:
					go_hold += delta
					if go_hold >= 0.8:
						go_armed = false
						_restart()
						_enter_menu()
		State.MENU:
			menu.feed(delta, pressed)

	engine_audio.target = 1.0 if (state == State.FLYING and rocket.thrusting) else 0.0
	_update_camera(delta)
	var alt: float = rocket.altitude()
	bg.altitude = alt
	bg.speed = maxf(0.0, -rocket.velocity.y) if state == State.FLYING else 0.0
	hud.altitude_px = alt
	hud.vspeed = -rocket.velocity.y * WD.KM_PER_PX
	# Bulut katmanının içindeyken ekran beyazlaşır
	var deck_alt := PAD_Y - (-1350.0)
	hud.fog = exp(-pow((alt - deck_alt) / 90.0, 2.0)) * 0.75
	# Max-Q: atmosferde hızlanırken titreşim
	if state == State.FLYING and rocket.thrusting and alt > 300.0 and alt < 1900.0:
		shake = maxf(shake, 2.5 * smoothstep(300.0, 900.0, alt) * (1.0 - smoothstep(1500.0, 1900.0, alt)))
	_update_warnings()


func _launch() -> void:
	state = State.FLYING
	hud.show_prompt("")
	create_tween().tween_property(earth, "arm_extend", 0.0, 0.5)
	FX.burst(fx_root, Vector2(ROCKET_X, PAD_Y), Color(1, 1, 1, 0.85), Color(0.75, 0.75, 0.78, 0.0), 70, 420.0, 1.8, 1.6)


func _update_flying(delta: float, pressed: bool) -> void:
	rocket.step(delta, pressed)
	var alt: float = rocket.altitude()
	max_alt = maxf(max_alt, alt)
	_update_zone(alt)
	while next_body < WD.PLANETS.size() and alt >= float(WD.PLANETS[next_body]["alt"]) - 1400.0:
		var lbl: String = Loc.planet_label(String(WD.PLANETS[next_body]["tex"]))
		if lbl != "":
			hud.toast(lbl)
		next_body += 1
	if not plane_done and alt > 120.0:
		_spawn_airplane()
	_check_plane()
	if pressed and alt < 600.0:
		shake = maxf(shake, 4.0 * (1.0 - alt / 600.0))
	if rocket.in_space:
		_spawn_hazards(delta, alt)
		_check_collisions()
		_spawn_coins(alt)
	_check_coins()
	_cleanup_hazards()
	_check_fuel(delta)
	hud.fuel = rocket.fuel
	hud.run_coins = run_coins


func _update_zone(alt: float) -> void:
	var idx := zone_index
	while idx + 1 < WD.ZONES.size() and alt >= float(WD.ZONES[idx + 1]["alt"]):
		idx += 1
	if idx != zone_index:
		zone_index = idx
		hud.show_banner(Loc.zone_name(idx), Loc.zone_sub(idx))
		hud.zone_index = idx


# ---------------------------------------------------------------- tehlikeler

func _spawn_hazards(delta: float, alt: float) -> void:
	spawn_timer -= delta
	if spawn_timer > 0.0:
		return
	var depth := clampf((alt - WD.SPACE_ALT) / 55000.0, 0.0, 1.0)
	var zone: Dictionary = WD.ZONES[zone_index]
	var interval := lerpf(1.3, 0.42, depth)
	if zone.get("belt", false):
		interval *= 0.5
	spawn_timer = interval * rng.randf_range(0.7, 1.3)
	_spawn_one(depth, zone)


func _spawn_one(depth: float, zone: Dictionary) -> void:
	var h = HazardScript.new()
	var from_left := rng.randf() < 0.5
	# Doğma mesafesi kameradan bağımsız: her zaman ~2.3 sn tepki süresi
	var half_w := maxf(640.0 / camera.zoom.x + 90.0, SPAWN_DIST)
	var x := ROCKET_X - half_w if from_left else ROCKET_X + half_w
	var speed := rng.randf_range(330.0, 470.0) * (1.0 + depth * 0.5)
	var junk_ratio: float = zone.get("junk", 0.3)
	var kind: int = HazardScript.Kind.METEOR
	if rng.randf() < junk_ratio:
		kind = HazardScript.Kind.SATELLITE if rng.randf() < 0.3 else HazardScript.Kind.JUNK
	var r := rng.randf_range(18.0, 34.0)
	if kind == HazardScript.Kind.METEOR and rng.randf() < 0.18 + depth * 0.25:
		r *= 1.8      # dev meteor: büyük ama yavaş
		speed *= 0.7

	# Nişan: tehlike rokete ulaştığında roketin nerede olacağını tahmin et.
	#  - "gaz"  : sürekli basılı tutarsan olacağın yer  -> bırakmayı öğretir
	#  - "dur"  : şu an durduğun yer                    -> basmayı öğretir
	#  - rastgele: ortamı doldurur
	var travel_t := half_w / speed
	var vy := 0.0
	var y: float
	var roll := rng.randf()
	if roll < 0.4:
		y = rocket.position.y + rocket.aim_offset() - rocket.SPACE_MAX_UP * travel_t + rng.randf_range(-50.0, 50.0)
	elif roll < 0.7:
		y = rocket.position.y + rocket.aim_offset() + rocket.velocity.y * travel_t * 0.3 + rng.randf_range(-40.0, 40.0)
	else:
		y = rocket.position.y - rng.randf_range(100.0, 900.0)
		vy = rng.randf_range(-25.0, 25.0)
	h.setup(kind, r, Vector2(speed if from_left else -speed, vy), rng)
	h.position = Vector2(x, y)
	hazards_root.add_child(h)


func _check_collisions() -> void:
	if rocket.dead or rocket.invuln > 0.0:
		return
	var circles: Array = rocket.get_collision_circles()
	for h in hazards_root.get_children():
		if h.broken:
			continue
		for c in circles:
			var cp: Vector2 = c[0]
			var cr: float = c[1]
			if h.global_position.distance_to(cp) < cr + h.hit_radius:
				_break_hazard(h)
				rocket.take_hit()
				return


func _break_hazard(h) -> void:
	h.broken = true
	var col: Color = h.base_color
	FX.burst(fx_root, h.global_position, col.lightened(0.3), Color(col.r, col.g, col.b, 0.0), 28, 320.0, 0.9, 0.35)
	if h.kind == HazardScript.Kind.METEOR:
		for i in 4:
			var d = DebrisScript.new()
			d.texture = load(HazardScript.METEOR_SMALL[rng.randi() % HazardScript.METEOR_SMALL.size()])
			d.vel = h.vel * 0.4 + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(80.0, 200.0)
			d.spin = rng.randf_range(-4.0, 4.0)
			d.position = h.global_position
			fx_root.add_child(d)
	h.queue_free()


func _cleanup_hazards() -> void:
	var half_w := maxf(640.0 / camera.zoom.x, SPAWN_DIST)
	for h in hazards_root.get_children():
		var dx: float = (h.position.x - ROCKET_X) * signf(h.vel.x)
		if dx > half_w + 300.0 or h.position.y > rocket.position.y + 900.0:
			h.queue_free()


func _update_warnings() -> void:
	var list: Array = []
	var ct := get_viewport().get_canvas_transform()
	for h in hazards_root.get_children():
		var sp: Vector2 = ct * h.global_position
		if sp.y < 0.0 or sp.y > 720.0:
			continue
		if h.vel.x > 0.0 and sp.x < 0.0 and sp.x > -900.0:
			list.append(Vector3(0.0, sp.y, 1.0 + sp.x / 900.0))
		elif h.vel.x < 0.0 and sp.x > 1280.0 and sp.x < 2180.0:
			list.append(Vector3(1.0, sp.y, 1.0 - (sp.x - 1280.0) / 900.0))
	if plane != null and is_instance_valid(plane) and not plane.crashed:
		var ps: Vector2 = ct * plane.global_position
		if ps.y > 0.0 and ps.y < 720.0:
			if plane.vel.x > 0.0 and ps.x < 0.0:
				list.append(Vector3(0.0, ps.y, 1.0 + ps.x / 900.0))
			elif plane.vel.x < 0.0 and ps.x > 1280.0:
				list.append(Vector3(1.0, ps.y, 1.0 - (ps.x - 1280.0) / 900.0))
	hud.warnings = list


# ---------------------------------------------------------------- olaylar

func _on_rocket_hit(hp: int) -> void:
	shake = 14.0
	engine_audio.hit()
	hud.set_hp(hp, rocket.max_hp)
	FX.burst(fx_root, rocket.global_position + Vector2(0, rocket.aim_offset()), Color(1.0, 0.85, 0.4), Color(1.0, 0.3, 0.1, 0.0), 30, 380.0, 0.6, 0.3)


func _on_rocket_staged(stage: int) -> void:
	engine_audio.pop()
	shake = maxf(shake, 6.0)
	if stage == 1:
		hud.toast(Loc.t("toast_stage1"))
	else:
		hud.toast(Loc.t("toast_stage2"))


func _on_rocket_destroyed() -> void:
	shake = 26.0
	engine_audio.explode()
	var p: Vector2 = rocket.global_position + Vector2(0, rocket.aim_offset())
	FX.burst(fx_root, p, Color(1.0, 0.95, 0.6), Color(1.0, 0.3, 0.05, 0.0), 90, 600.0, 1.2, 0.9)
	FX.burst(fx_root, p, Color(0.5, 0.5, 0.55, 0.9), Color(0.2, 0.2, 0.22, 0.0), 50, 260.0, 2.2, 1.4)
	FX.burst(fx_root, p, Color(0.9, 0.9, 0.95), Color(0.86, 0.2, 0.18, 0.0), 24, 500.0, 1.6, 0.25)
	_eject_astronaut()
	_game_over(Loc.t("over_destroyed"))


func _game_over(title: String) -> void:
	if state == State.GAMEOVER:
		return
	state = State.GAMEOVER
	gameover_delay = 1.2
	go_armed = false
	go_hold = 0.0
	var lvl_before: int = WD.fuel_level(total_coins)[0]
	total_coins += run_coins
	var lvl_after: int = WD.fuel_level(total_coins)[0]
	var new_record := max_alt > best_alt
	if new_record:
		best_alt = max_alt
	_save()
	var extra := Loc.f("extra", [run_coins, total_coins]) + _fuel_text()
	if lvl_after > lvl_before:
		extra = Loc.f("over_fuel_up", [lvl_after, run_coins])
	hud.total_coins = total_coins
	hud.best_px = best_alt
	hud.show_gameover(int(max_alt * WD.KM_PER_PX), int(best_alt * WD.KM_PER_PX), new_record, title, extra)

func _restart() -> void:
	for h in hazards_root.get_children():
		h.queue_free()
	for c in fx_root.get_children():
		c.queue_free()
	for c in coins_root.get_children():
		c.queue_free()
	rocket.reset(Vector2(ROCKET_X, PAD_Y))
	max_alt = 0.0
	plane_done = false
	if plane != null and is_instance_valid(plane):
		plane.queue_free()
	plane = null
	next_body = 0
	zone_index = 0
	spawn_timer = 1.5
	earth.arm_extend = 1.0
	hud.hide_gameover()
	hud.set_hp(rocket.hp, rocket.max_hp)
	hud.zone_index = 0
	_apply_fuel_level()
	hud.toast(_fuel_text())
	state = State.READY
	need_release = true
	hud.show_prompt(Loc.t("prompt_launch"))


# ---------------------------------------------------------------- menü & ayarlar

func _enter_menu() -> void:
	state = State.MENU
	need_release = true
	if intro_tween and intro_tween.is_valid():
		intro_tween.kill()
	astronaut.visible = false
	rocket.door_open = true
	hud.show_prompt("")
	hud.ui_hidden = true
	rocket.show_gauge = false
	_refresh_menu_stats()
	menu.open("main")


func _refresh_menu_stats() -> void:
	var lvl: int = WD.fuel_level(total_coins)[0]
	menu.set_stats(int(best_alt * WD.KM_PER_PX), total_coins, lvl)


func _menu_play() -> void:
	menu.visible = false
	hud.ui_hidden = false
	rocket.show_gauge = true
	need_release = true
	_start_intro()


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		for k in menu.settings.keys():
			menu.settings[k] = cfg.get_value("settings", k, menu.settings[k])
	_apply_settings()


func _apply_settings() -> void:
	var st: Dictionary = menu.settings
	Loc.set_lang(String(st.get("lang", Loc.DEFAULT_LANG)))
	var v: float = st["volume"]
	AudioServer.set_bus_mute(0, v <= 0.001)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(v, 0.001)))
	shake_mult = 1.0 if st["shake"] else 0.0
	hud.show_warnings = st["warnings"]
	var want := DisplayServer.WINDOW_MODE_FULLSCREEN if st["fullscreen"] else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.get_name() != "headless" and DisplayServer.window_get_mode() != want:
		DisplayServer.window_set_mode(want)


func _on_settings_changed() -> void:
	_apply_settings()
	_refresh_menu_stats()
	_save()


func _on_reset_save() -> void:
	best_alt = 0.0
	total_coins = 0
	_save()
	_apply_fuel_level()
	hud.best_px = 0.0
	_refresh_menu_stats()
	menu.flash(Loc.t("menu_reset_done"))


# ---------------------------------------------------------------- uçak & astronot

func _spawn_airplane() -> void:
	plane_done = true
	plane = load("res://scripts/airplane.gd").new()
	var from_left := rng.randf() < 0.5
	var dist := 950.0
	var speed := 420.0
	var travel_t := dist / speed
	# roketin, gaz vermeye devam ederse olacağı yere nişan al
	var y_hit: float = rocket.position.y - 110.0 - 540.0 * travel_t
	plane.position = Vector2(ROCKET_X - dist if from_left else ROCKET_X + dist, y_hit)
	plane.vel = Vector2(speed if from_left else -speed, 0.0)
	var sc := 0.38                                    # roketten küçük (~200 px)
	plane.scale = Vector2(sc if from_left else -sc, sc)
	$World.add_child(plane)   # en sonda -> roketin önünde çizilir


func _check_plane() -> void:
	if plane == null or not is_instance_valid(plane):
		plane = null
		return
	if plane.crashed or rocket.dead or rocket.invuln > 0.0:
		return
	for pc in plane.get_collision_circles():
		var pp: Vector2 = pc[0]
		var pr: float = pc[1]
		for rc in rocket.get_collision_circles():
			var rp: Vector2 = rc[0]
			var rr: float = rc[1]
			if pp.distance_to(rp) < pr + rr:
				plane.crash()
				FX.burst(fx_root, pp, Color(1.0, 0.9, 0.5), Color(1.0, 0.35, 0.1, 0.0), 40, 380.0, 0.9, 0.5)
				FX.burst(fx_root, pp, Color(0.5, 0.5, 0.55, 0.8), Color(0.2, 0.2, 0.22, 0.0), 24, 160.0, 1.8, 1.0)
				rocket.take_hit()
				return


func _eject_astronaut() -> void:
	var a = load("res://scripts/astro_tumble.gd").new()
	var nb: float = (rocket.NOSE_BOTTOM if rocket.stage < 2 else 0.0) - 30.0
	a.position = rocket.to_global(Vector2(0.0, nb))
	a.scale = Vector2(0.45, 0.45)
	a.vel = Vector2(rng.randf_range(-140.0, 140.0), -260.0 + rocket.velocity.y * 0.3)
	a.spin = rng.randf_range(2.0, 4.0) * (1.0 if rng.randf() < 0.5 else -1.0)
	a.grav = 0.0 if rocket.in_space else 300.0
	fx_root.add_child(a)


# ---------------------------------------------------------------- yakıt & coin

func _apply_fuel_level() -> void:
	var info: Array = WD.fuel_level(total_coins)
	rocket.max_fuel = WD.FUEL_BASE + float(info[0]) * WD.FUEL_PER_LEVEL
	rocket.fuel = rocket.max_fuel
	run_coins = 0
	next_coin_alt = WD.SPACE_ALT + 300.0
	fuel_empty_t = 0.0
	hud.run_coins = 0
	hud.total_coins = total_coins
	hud.max_fuel = rocket.max_fuel
	hud.fuel = rocket.fuel


func _fuel_text() -> String:
	var info: Array = WD.fuel_level(total_coins)
	var lvl: int = info[0]
	var txt := Loc.f("fuel_level", [lvl, int(WD.FUEL_BASE + lvl * WD.FUEL_PER_LEVEL)])
	if lvl < WD.FUEL_MAX_LEVEL:
		txt += Loc.f("fuel_next", [int(info[1])])
	return txt


func _spawn_coins(alt: float) -> void:
	if alt < next_coin_alt:
		return
	next_coin_alt = alt + rng.randf_range(600.0, 900.0)
	var base_y: float = rocket.position.y - 1000.0
	if rng.randf() < 0.75:
		# roketin yolu üzerinde dikey coin dizisi
		var n := rng.randi_range(3, 5)
		for i in n:
			var c = CoinScript.new()
			c.position = Vector2(ROCKET_X, base_y - i * 48.0)
			coins_root.add_child(c)
	else:
		# yandan geçen coin (zamanlama ister)
		var from_left := rng.randf() < 0.5
		var half_w := maxf(640.0 / camera.zoom.x + 90.0, SPAWN_DIST)
		var speed := rng.randf_range(260.0, 360.0)
		var travel_t := half_w / speed
		var c = CoinScript.new()
		c.position = Vector2(ROCKET_X - half_w if from_left else ROCKET_X + half_w, rocket.position.y + rocket.aim_offset() - rocket.SPACE_MAX_UP * travel_t * 0.6)
		c.vel = Vector2(speed if from_left else -speed, 0)
		coins_root.add_child(c)


func _check_coins() -> void:
	if rocket.dead:
		return
	var circles: Array = rocket.get_collision_circles()
	for c in coins_root.get_children():
		if c.taken:
			continue
		for cc in circles:
			var cp: Vector2 = cc[0]
			var cr: float = cc[1]
			if c.global_position.distance_to(cp) < cr + c.radius + 6.0:
				c.taken = true
				run_coins += 1
				rocket.fuel = minf(rocket.max_fuel, rocket.fuel + WD.COIN_FUEL)
				engine_audio.coin()
				FX.burst(fx_root, c.global_position, Color(1.0, 0.95, 0.5), Color(1.0, 0.7, 0.1, 0.0), 14, 160.0, 0.45, 0.22)
				c.queue_free()
				break
	for c in coins_root.get_children():
		if c.position.y > rocket.position.y + 900.0 or absf(c.position.x - ROCKET_X) > 1600.0:
			c.queue_free()


func _check_fuel(delta: float) -> void:
	# yakıt bitti ve roket durdu -> oyun biter
	if rocket.fuel > 0.0 or rocket.dead:
		fuel_empty_t = 0.0
		return
	var stopped := absf(rocket.velocity.y) < 20.0
	if stopped:
		fuel_empty_t += delta
	if fuel_empty_t > 1.2:
		_game_over(Loc.t("over_fuel"))


# ---------------------------------------------------------------- kamera

func _update_camera(delta: float) -> void:
	var alt: float = rocket.altitude()
	# Tam roket büyük: biraz uzaklaş. Sadece kapsül kalınca tekrar yaklaş.
	var target_z := 1.0 if rocket.stage >= 2 else lerpf(1.0, 0.8, smoothstep(250.0, 2000.0, alt))
	var z := lerpf(camera.zoom.x, target_z, 1.0 - exp(-2.0 * delta)) if delta > 0.0 else target_z
	camera.zoom = Vector2(z, z)
	camera.position = Vector2(ROCKET_X, rocket.position.y + rocket.cam_bias - ROCKET_SCREEN_OFFSET / z)
	shake = maxf(0.0, shake - 30.0 * delta)
	camera.offset = Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)) * shake * shake_mult


# ---------------------------------------------------------------- kayıt

func _load_save() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		best_alt = cfg.get_value("save", "best_alt", 0.0)
		total_coins = cfg.get_value("save", "total_coins", 0)


func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("save", "best_alt", best_alt)
	cfg.set_value("save", "total_coins", total_coins)
	if menu:
		for k in menu.settings.keys():
			cfg.set_value("settings", k, menu.settings[k])
	cfg.save(SAVE_PATH)
