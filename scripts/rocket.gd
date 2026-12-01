extends Node2D
## Roket: tek tuş (thrust) ile kontrol edilir.
## Atmosferde: bas = yüksel, bırak = yerçekimi çeker.
## Uzayda:     bas = hızlan, bırak = yavaşlayıp dur.
## Kademeler: 0 = tam roket, 1 = yan roketler ayrıldı, 2 = ana kademe ayrıldı (sadece kapsül)
## Orijin: aktif kademenin nozül ağzı (en alt orta nokta).

signal hit(hp: int)
signal destroyed
signal staged(stage: int)

const FX := preload("res://scripts/fx.gd")
const DebrisScript := preload("res://scripts/debris.gd")
const TEX_BOOSTER_L := preload("res://asset/rocket/rocket_booster_left.png")
const TEX_BOOSTER_R := preload("res://asset/rocket/rocket_booster_right.png")
const TEX_CORE := preload("res://asset/rocket/rocket_core.png")
const TEX_NOSE := preload("res://asset/rocket/rocket_nose.png")

# Tüm parça görselleri aynı çerçevede (65x240), sol üst köşenin orijine göre yeri:
const SPRITE_TOPLEFT := Vector2(-32.5, -238.4)
const NOSE_BOTTOM := -165.6          # kapsülün alt kenarı (tam roket orijinine göre)
const BOOSTER_X := [-20.0, 21.0]
const BOOSTER_SEP_ALT := 1100.0      # yan roketler burada ayrılır (atmosfer)
const CORE_SEP_ALT := 3400.0         # ana kademe burada ayrılır (uzay)

const THRUST_ACC := 950.0
const GRAVITY := 430.0
const SPACE_DAMP := 1.8
const MAX_UP := 620.0        # atmosferde azami yükselme hızı
const SPACE_MAX_UP := 360.0  # uzayda azami hız (tehlikelerle kapışabilmek için düşük)
const MAX_FALL := 700.0
const HARD_LANDING := 480.0

var ground_y := -35.0
var space_alt := 2200.0
var velocity := Vector2.ZERO
var thrusting := false
var in_space := false
var dead := false
var door_open := false
var max_hp := 3
var hp := 3
var invuln := 0.0
var t := 0.0
var stage := 0
var cam_bias := 0.0          # kademe ayrılınca kamera yumuşak kaysın diye
var debris_parent: Node = null
var show_gauge := true
var max_fuel := 14.0
var fuel := 14.0

var exhaust: CPUParticles2D
var smoke: CPUParticles2D
var parts := {}              # "booster_l", "booster_r", "core", "nose" -> Sprite2D
var gauge: Node2D            # burundaki "içi görünen" yakıt penceresi (sprite'ların üstünde çizilir)
var glass_box: StyleBoxFlat
var frame_box: StyleBoxFlat


func _ready() -> void:
	parts["booster_l"] = _make_part(TEX_BOOSTER_L)
	parts["booster_r"] = _make_part(TEX_BOOSTER_R)
	parts["core"] = _make_part(TEX_CORE)
	parts["nose"] = _make_part(TEX_NOSE)
	gauge = Node2D.new()
	add_child(gauge)
	gauge.draw.connect(_draw_fuel_window)
	glass_box = StyleBoxFlat.new()
	glass_box.bg_color = Color(0.04, 0.07, 0.12, 0.92)
	glass_box.set_corner_radius_all(6)
	frame_box = StyleBoxFlat.new()
	frame_box.draw_center = false
	frame_box.set_border_width_all(2)
	frame_box.border_color = Color(0.25, 0.27, 0.32)
	frame_box.set_corner_radius_all(6)
	exhaust = _make_exhaust()
	add_child(exhaust)
	smoke = _make_smoke()
	add_child(smoke)


func _make_part(tex: Texture2D) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.offset = SPRITE_TOPLEFT
	add_child(s)
	return s


func altitude() -> float:
	return ground_y - position.y


## Tehlikelerin nişan aldığı nokta (orijine göre y)
func aim_offset() -> float:
	return -36.0 if stage >= 2 else -110.0


func step(delta: float, thrust: bool) -> void:
	if dead:
		return
	if fuel <= 0.0:
		thrust = false
	thrusting = thrust
	if thrust:
		fuel = maxf(0.0, fuel - delta)
	if thrust and not (in_space and velocity.y < -SPACE_MAX_UP):
		velocity.y -= THRUST_ACC * delta
	if in_space:
		if not thrust:
			velocity.y = lerpf(velocity.y, 0.0, 1.0 - exp(-SPACE_DAMP * delta))
	else:
		velocity.y += GRAVITY * delta
	velocity.y = clampf(velocity.y, -MAX_UP, MAX_FALL)
	if in_space and velocity.y < -SPACE_MAX_UP:
		velocity.y = lerpf(velocity.y, -SPACE_MAX_UP, 1.0 - exp(-4.0 * delta))
	position.y += velocity.y * delta

	if position.y >= ground_y:
		position.y = ground_y
		if velocity.y > HARD_LANDING:
			take_hit()
		if velocity.y > 0.0:
			velocity.y = 0.0

	if not in_space and altitude() >= space_alt:
		in_space = true
	if stage == 0 and altitude() >= BOOSTER_SEP_ALT:
		_separate_boosters()
	if stage == 1 and altitude() >= CORE_SEP_ALT:
		_separate_core()


# ---------------------------------------------------------------- kademe ayrılma

func _separate_boosters() -> void:
	stage = 1
	_detach("booster_l", Vector2(BOOSTER_X[0], -85.0), Vector2(-70.0, velocity.y * 0.85), -0.9, GRAVITY)
	_detach("booster_r", Vector2(BOOSTER_X[1], -85.0), Vector2(70.0, velocity.y * 0.85), 0.9, GRAVITY)
	staged.emit(stage)


func _separate_core() -> void:
	stage = 2
	_detach("core", Vector2(0.0, -83.0), Vector2(randf_range(-15.0, 15.0), velocity.y * 0.3 + 70.0), randf_range(-0.5, 0.5), 0.0)
	# Orijini kapsülün altına taşı (görüntü yerinde kalır, irtifa değişmez)
	position.y += NOSE_BOTTOM
	ground_y += NOSE_BOTTOM
	parts["nose"].offset = SPRITE_TOPLEFT - Vector2(0.0, NOSE_BOTTOM)
	cam_bias = -NOSE_BOTTOM
	staged.emit(stage)


func _detach(key: String, center: Vector2, vel: Vector2, spin: float, grav: float) -> void:
	var s: Sprite2D = parts[key]
	s.visible = false
	if debris_parent == null:
		return
	var d = DebrisScript.new()
	d.texture = s.texture
	d.centered = false
	d.offset = SPRITE_TOPLEFT - center
	d.vel = vel
	d.spin = spin
	d.gravity = grav
	debris_parent.add_child(d)
	d.global_position = to_global(center)
	d.global_rotation = global_rotation
	d.global_scale = global_scale
	FX.burst(debris_parent, to_global(center + Vector2(0, 70)), Color(1, 1, 1, 0.9), Color(0.7, 0.7, 0.75, 0.0), 26, 180.0, 1.2, 0.8)


# ---------------------------------------------------------------- hasar

func take_hit() -> void:
	if invuln > 0.0 or dead:
		return
	hp -= 1
	invuln = 1.6
	rotation = randf_range(-0.12, 0.12)
	hit.emit(hp)
	if hp <= 0:
		dead = true
		thrusting = false
		exhaust.emitting = false
		smoke.emitting = false
		_scatter_parts()
		for s: Sprite2D in parts.values():
			s.visible = false
		destroyed.emit()


## Patlama: kalan tüm parçalar ve küçük metal parçaları etrafa saçılır
func _scatter_parts() -> void:
	if debris_parent == null:
		return
	var g := 0.0 if in_space else GRAVITY
	var nb := NOSE_BOTTOM if stage < 2 else 0.0
	var centers := {"booster_l": Vector2(BOOSTER_X[0], -85.0), "booster_r": Vector2(BOOSTER_X[1], -85.0),
		"core": Vector2(0.0, -83.0), "nose": Vector2(0.0, nb - 36.0)}
	for key: String in parts.keys():
		var sp: Sprite2D = parts[key]
		if not sp.visible:
			continue
		var c: Vector2 = centers[key]
		var d = DebrisScript.new()
		d.texture = sp.texture
		d.centered = false
		d.offset = sp.offset - c
		d.vel = velocity * 0.3 + Vector2.from_angle(randf() * TAU) * randf_range(140.0, 320.0)
		d.spin = randf_range(-5.0, 5.0)
		d.gravity = g
		debris_parent.add_child(d)
		d.global_position = to_global(c)
		d.global_rotation = global_rotation
	var junk := ["res://asset/junk/hull_plate.png", "res://asset/junk/bolt_nut.png", "res://asset/junk/truss.png",
		"res://asset/junk/cables.png", "res://asset/junk/solar_panel.png"]
	for i in 10:
		var d = DebrisScript.new()
		d.texture = load(junk[i % junk.size()])
		d.scale = Vector2.ONE * randf_range(0.25, 0.45)
		d.vel = velocity * 0.2 + Vector2.from_angle(randf() * TAU) * randf_range(200.0, 520.0)
		d.spin = randf_range(-9.0, 9.0)
		d.gravity = g
		debris_parent.add_child(d)
		d.global_position = to_global(Vector2(randf_range(-12, 12), (nb - 30.0) if stage >= 2 else randf_range(-200.0, -20.0)))


func reset(pos: Vector2) -> void:
	position = pos
	ground_y = pos.y
	velocity = Vector2.ZERO
	rotation = 0.0
	hp = max_hp
	dead = false
	in_space = false
	invuln = 0.0
	thrusting = false
	door_open = false
	stage = 0
	cam_bias = 0.0
	fuel = max_fuel
	visible = true
	modulate.a = 1.0
	for s: Sprite2D in parts.values():
		s.visible = true
		s.offset = SPRITE_TOPLEFT


## Çarpışma için daireler: [global konum, global yarıçap]
func get_collision_circles() -> Array:
	var local: Array = []
	if stage >= 2:
		local = [[Vector2(0, -12), 12.0], [Vector2(0, -38), 12.0], [Vector2(0, -60), 8.0]]
	else:
		local = [[Vector2(0, -20), 11.0], [Vector2(0, -55), 11.0], [Vector2(0, -90), 11.0], [Vector2(0, -125), 11.0],
			[Vector2(0, -160), 11.0], [Vector2(0, -195), 11.0], [Vector2(0, -222), 8.0]]
		if stage == 0:
			for bx: float in BOOSTER_X:
				for by: float in [-30.0, -80.0, -130.0]:
					local.append([Vector2(bx, by), 9.0])
	var out: Array = []
	var sc := global_scale.x
	for c in local:
		var lp: Vector2 = c[0]
		var lr: float = c[1]
		out.append([to_global(lp), lr * sc])
	return out


# ---------------------------------------------------------------- görüntü

func _process(delta: float) -> void:
	t += delta
	if invuln > 0.0:
		invuln -= delta
	cam_bias = move_toward(cam_bias, 0.0, 140.0 * delta)
	exhaust.emitting = thrusting and not dead
	smoke.emitting = hp < max_hp and not dead
	smoke.position = Vector2(0, -40 if stage >= 2 else -110)
	if not dead:
		var target_rot := sin(t * 31.0) * 0.012 if thrusting else 0.0
		rotation = lerpf(rotation, target_rot, 1.0 - exp(-6.0 * delta))
		modulate.a = 0.35 if (invuln > 0.0 and fmod(t, 0.16) < 0.08) else 1.0
		var lost := float(max_hp - hp)
		var tint := Color(1.0, 1.0 - 0.15 * lost, 1.0 - 0.18 * lost)
		for s: Sprite2D in parts.values():
			s.self_modulate = tint
	gauge.visible = not dead and show_gauge
	gauge.queue_redraw()
	queue_redraw()


func _draw() -> void:
	if dead or not thrusting:
		return
	var f := 1.0 + sin(t * 47.0) * 0.12 + sin(t * 23.0) * 0.1
	if stage >= 2:
		_flame(Vector2(0, -1), 6.0, 24.0 * f)
	else:
		_flame(Vector2(0, -1), 7.0, 40.0 * f)
		if stage == 0:
			for bx: float in BOOSTER_X:
				_flame(Vector2(bx, -4), 5.0, 30.0 * f)


func _flame(p: Vector2, w: float, l: float) -> void:
	draw_colored_polygon(PackedVector2Array([p + Vector2(-w, 0), p + Vector2(w, 0), p + Vector2(0, l)]), Color(1.0, 0.45, 0.1, 0.9))
	draw_colored_polygon(PackedVector2Array([p + Vector2(-w * 0.55, 0), p + Vector2(w * 0.55, 0), p + Vector2(0, l * 0.55)]), Color(1.0, 0.95, 0.6))


func _make_exhaust() -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = FX.soft_texture()
	p.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	p.position = Vector2(0, 2)
	p.amount = 90
	p.lifetime = 0.8
	p.local_coords = false
	p.emitting = false
	p.direction = Vector2(0, 1)
	p.spread = 14.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 220.0
	p.initial_velocity_max = 320.0
	p.damping_min = 80.0
	p.damping_max = 160.0
	p.scale_amount_min = 0.3
	p.scale_amount_max = 0.6
	var curve := Curve.new()
	curve.max_value = 3.0
	curve.add_point(Vector2(0.0, 0.6))
	curve.add_point(Vector2(0.4, 1.4))
	curve.add_point(Vector2(1.0, 2.6))
	p.scale_amount_curve = curve
	var g := FX.make_ramp(Color(1.0, 0.92, 0.55, 1.0), Color(0.55, 0.55, 0.6, 0.0))
	g.add_point(0.2, Color(1.0, 0.5, 0.12, 0.9))
	g.add_point(0.45, Color(0.7, 0.68, 0.68, 0.5))
	p.color_ramp = g
	return p


func _make_smoke() -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = FX.soft_texture()
	p.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	p.position = Vector2(0, -110)
	p.amount = 24
	p.lifetime = 1.2
	p.local_coords = false
	p.emitting = false
	p.direction = Vector2(0, 1)
	p.spread = 60.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 20.0
	p.initial_velocity_max = 60.0
	p.scale_amount_min = 0.4
	p.scale_amount_max = 0.9
	p.color_ramp = FX.make_ramp(Color(0.35, 0.35, 0.38, 0.7), Color(0.2, 0.2, 0.22, 0.0))
	return p


## Burunda içi görünen yakıt deposu: sıvı seviyesi = kalan yakıt
func _draw_fuel_window() -> void:
	var nb := NOSE_BOTTOM if stage < 2 else 0.0     # burnun alt kenarı (yerel y)
	var r := Rect2(-6.0, nb - 52.0, 12.0, 40.0)
	var fr := clampf(fuel / maxf(max_fuel, 0.01), 0.0, 1.0)
	gauge.draw_style_box(glass_box, r)
	# sıvı
	var inner := r.grow(-2.0)
	var col := Color(0.25, 0.95, 0.45).lerp(Color(1.0, 0.85, 0.2), clampf((0.6 - fr) / 0.35, 0.0, 1.0))
	col = col.lerp(Color(1.0, 0.25, 0.2), clampf((0.25 - fr) / 0.2, 0.0, 1.0))
	var level_y := inner.end.y - inner.size.y * fr
	if fr > 0.0:
		var amp := 1.4 if thrusting else 0.7
		var pts := PackedVector2Array()
		var n := 8
		for i in n + 1:
			var x := lerpf(inner.position.x, inner.end.x, float(i) / n)
			pts.append(Vector2(x, clampf(level_y + sin(x * 0.9 + t * 7.0) * amp, inner.position.y, inner.end.y)))
		pts.append(Vector2(inner.end.x, inner.end.y))
		pts.append(Vector2(inner.position.x, inner.end.y))
		gauge.draw_colored_polygon(pts, Color(col.r, col.g, col.b, 0.9))
		# yüzey parıltısı
		gauge.draw_line(Vector2(inner.position.x, level_y), Vector2(inner.end.x, level_y), col.lightened(0.5), 1.0)
		# kabarcıklar (motor çalışırken)
		if thrusting:
			for i in 3:
				var by := fposmod(-t * 18.0 - i * 9.0, maxf(inner.end.y - level_y, 1.0))
				var bp := Vector2(inner.position.x + 2.0 + i * 2.6, inner.end.y - by)
				gauge.draw_circle(bp, 0.9, Color(1, 1, 1, 0.55))
	# ölçek çizgileri
	for k in [0.25, 0.5, 0.75]:
		var ky: float = inner.end.y - inner.size.y * k
		gauge.draw_line(Vector2(inner.end.x - 3.0, ky), Vector2(inner.end.x, ky), Color(1, 1, 1, 0.35), 1.0)
	# cam parlaması
	gauge.draw_line(Vector2(inner.position.x + 1.5, inner.position.y + 3.0), Vector2(inner.position.x + 1.5, inner.end.y - 6.0), Color(1, 1, 1, 0.28), 1.5)
	# çerçeve (az yakıtta kırmızı yanıp söner)
	frame_box.border_color = Color(1.0, 0.25, 0.2) if (fr < 0.2 and fmod(t, 0.4) < 0.2) else Color(0.25, 0.27, 0.32)
	gauge.draw_style_box(frame_box, r)
	# İşaret çizgisi + yüzde
	var p0 := Vector2(r.end.x, r.position.y + r.size.y * 0.4)
	var p1 := p0 + Vector2(22.0, -22.0)
	var p2 := p1 + Vector2(26.0, 0.0)
	var lc := col if fr > 0.0 else Color(1.0, 0.25, 0.2)
	gauge.draw_polyline(PackedVector2Array([p0, p1, p2]), Color(0, 0, 0, 0.6), 3.0)
	gauge.draw_polyline(PackedVector2Array([p0, p1, p2]), lc, 1.5)
	gauge.draw_circle(p0, 2.0, lc)
	var font: Font = load("res://asset/fonts/PixelifySans.ttf")
	var txt := "%d%%" % int(round(fr * 100.0))
	var tp := p2 + Vector2(4.0, 5.0)
	gauge.draw_string_outline(font, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color(0, 0, 0, 0.8))
	gauge.draw_string(font, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, lc.lightened(0.25))
	_draw_health_callout(nb)


## Sol tarafta can işaret çizgisi + kalpler
func _draw_health_callout(nb: float) -> void:
	var hc := Color(1.0, 0.3, 0.35)
	var q0 := Vector2(-8.0, nb - 28.0)
	var q1 := q0 + Vector2(-22.0, -22.0)
	var q2 := q1 + Vector2(-26.0, 0.0)
	gauge.draw_polyline(PackedVector2Array([q0, q1, q2]), Color(0, 0, 0, 0.6), 3.0)
	gauge.draw_polyline(PackedVector2Array([q0, q1, q2]), hc, 1.5)
	gauge.draw_circle(q0, 2.0, hc)
	for i in max_hp:
		var c := q2 + Vector2(-10.0 - (max_hp - 1 - i) * 15.0, 0.0)
		var pts := PackedVector2Array()
		for k in 20:
			var a := TAU * k / 20.0
			pts.append(c + Vector2(16.0 * pow(sin(a), 3.0), -(13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a))) * 0.38)
		var full := i < hp
		var hb := 1.0 + (0.18 * absf(sin(t * 6.0)) if (full and hp == 1) else 0.0)   # son canda atar
		if hb != 1.0:
			for k in pts.size():
				pts[k] = c + (pts[k] - c) * hb
		var outline := pts.duplicate()
		outline.append(pts[0])
		gauge.draw_polyline(outline, Color(0, 0, 0, 0.8), 3.0)
		gauge.draw_colored_polygon(pts, Color(0.95, 0.2, 0.25) if full else Color(0.2, 0.12, 0.14, 0.85))
