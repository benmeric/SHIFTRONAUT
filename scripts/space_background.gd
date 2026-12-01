extends Node2D
## Ekran-uzayı arka plan (CanvasLayer içinde, kameradan bağımsız).
## İrtifaya göre: gökyüzü rengi, yıldızlar (paralaks), Samanyolu bandı,
## bulutsular, asteroit kuşağı, gezegenler, kayan yıldızlar ve aşağıda kalan Dünya.

const WD := preload("res://scripts/world_data.gd")
const W := 1280.0
const H := 720.0
const STAR_FACTORS := [0.035, 0.09, 0.2]
const PLANET_PARALLAX := 0.22

var altitude := 0.0
var speed := 0.0          # roketin yükselme hızı (rüzgâr çizgileri için)
var streaks: Array = []
var sheets := {}
var space_tile: Texture2D   # isim -> Texture2D
var t := 0.0
var rng := RandomNumberGenerator.new()

var star_pos := PackedVector2Array()
var star_size := PackedFloat32Array()
var star_layer := PackedInt32Array()
var star_phase := PackedFloat32Array()
var star_col := PackedColorArray()
var milky_pts := PackedVector3Array()
var milky_blobs := PackedVector3Array()
var neb_blobs: Array = []
var sprite_stars: Array = []   # [Vector2 konum, boyut, doku, faz]
var belt_rocks := PackedVector3Array()
var earth_spots: Array = []
var craters := PackedVector3Array()

var streak_t := -1.0
var streak_pos := Vector2.ZERO
var streak_dir := Vector2.ZERO
var next_streak := 4.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	space_tile = load("res://asset/space/deep_space.png")   # gerçek görseller yumuşak ölçeklensin
	for n: String in WD.SHEETS.keys():
		sheets[n] = load("res://asset/planets/%s.png" % n)
	rng.seed = 2026
	for i in 40:
		streaks.append(Vector3(rng.randf() * W, rng.randf() * H, rng.randf_range(0.5, 1.0)))
	for i in 320:
		star_pos.append(Vector2(rng.randf() * W, rng.randf() * H))
		var layer := rng.randi_range(0, 2)
		star_layer.append(layer)
		star_size.append(rng.randf_range(0.6, 1.2) + layer * 0.55)
		star_phase.append(rng.randf() * TAU)
		var tint := rng.randf()
		if tint < 0.7:
			star_col.append(Color(1, 1, 1))
		elif tint < 0.85:
			star_col.append(Color(0.75, 0.85, 1.0))
		else:
			star_col.append(Color(1.0, 0.85, 0.7))
	for i in 900:
		milky_pts.append(Vector3(rng.randf(), rng.randfn(0.0, 1.0) * 65.0, rng.randf_range(0.5, 1.5)))
	for i in 46:
		milky_blobs.append(Vector3(rng.randf(), rng.randfn(0.0, 1.0) * 38.0, rng.randf_range(40.0, 110.0)))
	for i in 34:
		neb_blobs.append([Vector2(rng.randf() * W, rng.randf() * H * 1.6), rng.randf_range(120.0, 320.0), rng.randf()])
	for i in 110:
		belt_rocks.append(Vector3(rng.randf() * W, rng.randf() * H, rng.randf_range(1.5, 4.0)))
	for i in 26:
		var rad := rng.randf_range(0.05, 0.16)
		var dist := rng.randf_range(0.1, 0.97 - rad)
		earth_spots.append([rng.randf() * TAU, dist, rad, rng.randf() < 0.4])
	for i in 7:
		var cr := rng.randf_range(0.07, 0.18)
		var cd := rng.randf_range(0.0, 0.9 - cr)
		var ca := rng.randf() * TAU
		craters.append(Vector3(cos(ca) * cd, sin(ca) * cd, cr))


func _process(delta: float) -> void:
	t += delta
	for i in streaks.size():
		var s3: Vector3 = streaks[i]
		s3.y += speed * 1.6 * s3.z * delta
		if s3.y > H + 80.0:
			s3 = Vector3(rng.randf() * W, -80.0, rng.randf_range(0.5, 1.0))
		streaks[i] = s3
	_update_streak(delta)
	queue_redraw()


# ---------------------------------------------------------------- çizim

func _draw() -> void:
	var space_a := smoothstep(500.0, 2300.0, altitude)
	var top := _sky_color(altitude + 520.0)
	var bottom := _sky_color(altitude - 360.0)
	if space_a > 0.01:
		top = top.lerp(top.darkened(0.55), space_a)
		var hue_shift := Color.from_hsv(fposmod(bottom.h + 0.08, 1.0), clampf(bottom.s * 1.1, 0.0, 1.0), clampf(bottom.v * 1.6, 0.0, 1.0))
		bottom = bottom.lerp(hue_shift, space_a * 0.8)
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(W, 0), Vector2(W, H), Vector2(0, H)]),
		PackedColorArray([top, top, bottom, bottom]))

	if space_a > 0.01:
		# Gerçekçi derin uzay dokusu (yavaşça kayar) + bölge rengi hafifçe üstüne
		var oy := fposmod(altitude * 0.04, 2048.0)
		var ta := Color(1, 1, 1, space_a)
		draw_texture(space_tile, Vector2(0, oy - 2048.0), ta)
		draw_texture(space_tile, Vector2(0, oy), ta)
		var tt := top
		tt.a = 0.3 * space_a
		var bb := bottom
		bb.a = 0.3 * space_a
		draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(W, 0), Vector2(W, H), Vector2(0, H)]),
			PackedColorArray([tt, tt, bb, bb]))
		_draw_stars(space_a * 0.55)
		_draw_belt()
		_draw_planets()
		_draw_streak(space_a)
	_draw_earth_globe()
	_draw_streaks()


## Gerçekçi atmosfer: ufukta pus, yukarı çıktıkça koyulaşan mavi, sonra uzay
func _sky_color(a: float) -> Color:
	var stops := [
		[-400.0, Color(0.80, 0.88, 0.97)],
		[0.0, Color(0.62, 0.79, 0.97)],
		[500.0, Color(0.40, 0.64, 0.95)],
		[1100.0, Color(0.20, 0.42, 0.85)],
		[1600.0, Color(0.08, 0.20, 0.55)],
		[2000.0, Color(0.03, 0.07, 0.25)],
	]
	if a >= 2400.0:
		return _space_tint(a)
	if a >= 2000.0:
		return (stops[5][1] as Color).lerp(_space_tint(a), smoothstep(2000.0, 2400.0, a))
	for k in range(stops.size() - 1):
		var a0: float = stops[k][0]
		var a1: float = stops[k + 1][0]
		if a <= a1:
			return (stops[k][1] as Color).lerp(stops[k + 1][1], clampf((a - a0) / (a1 - a0), 0.0, 1.0))
	return stops[0][1]


func _space_tint(a: float) -> Color:
	var tints: Array = WD.SPACE_TINTS
	if a <= float(tints[0][0]):
		return tints[0][1]
	for i in range(tints.size() - 1):
		var a0: float = tints[i][0]
		var a1: float = tints[i + 1][0]
		if a < a1:
			var c0: Color = tints[i][1]
			var c1: Color = tints[i + 1][1]
			return c0.lerp(c1, smoothstep(a0, a1, a))
	return tints[tints.size() - 1][1]


func _bump(x: float, center: float, width: float) -> float:
	var d := (x - center) / width
	return exp(-d * d)


func _draw_stars(a: float) -> void:
	for i in star_pos.size():
		var layer := star_layer[i]
		var f: float = STAR_FACTORS[layer]
		var p := star_pos[i]
		var y := fposmod(p.y + altitude * f, H)
		var tw := 0.65 + 0.35 * sin(t * (1.5 + layer) + star_phase[i])
		var c := star_col[i]
		c.a = a * tw * (0.5 + 0.25 * layer)
		var sz := star_size[i]
		draw_circle(Vector2(p.x, y), sz * 0.7, c)
		if false:
			var g := c
			g.a *= 0.45
			draw_line(Vector2(p.x - sz * 3.0, y), Vector2(p.x + sz * 3.0, y), g, 1.0)
			draw_line(Vector2(p.x, y - sz * 3.0), Vector2(p.x, y + sz * 3.0), g, 1.0)


func _draw_milky_way(a: float) -> void:
	var cy := fposmod(altitude * 0.08 + 1800.0, 2600.0) - 700.0
	var p0 := Vector2(-150, cy + 380)
	var p1 := Vector2(W + 150, cy - 380)
	var dir := p1 - p0
	var n := Vector2(-dir.y, dir.x).normalized()
	for b: Vector3 in milky_blobs:
		draw_circle(p0 + dir * b.x + n * b.y, b.z, Color(0.55, 0.5, 0.85, 0.04 * a))
	for b: Vector3 in milky_blobs:
		draw_circle(p0 + dir * b.x + n * b.y * 0.5, b.z * 0.45, Color(0.95, 0.85, 0.75, 0.035 * a))
	for m: Vector3 in milky_pts:
		draw_circle(p0 + dir * m.x + n * m.y, m.z, Color(0.95, 0.92, 1.0, 0.5 * a))


func _draw_nebula(a: float) -> void:
	var strength := 0.55 + 0.4 * _bump(altitude, 8500.0, 3500.0) + 0.5 * _bump(altitude, 29000.0, 5000.0) + 0.6 * smoothstep(50000.0, 58000.0, altitude)
	if strength < 0.01:
		return
	var base := _space_tint(altitude).lightened(0.4)
	for b in neb_blobs:
		var bp: Vector2 = b[0]
		var br: float = b[1]
		var bh: float = b[2]
		var pos := Vector2(bp.x, fposmod(bp.y + altitude * 0.02, H * 1.6) - H * 0.3)
		var c := Color.from_hsv(fposmod(base.h + (bh - 0.5) * 0.45, 1.0), 0.7, 0.9, 0.05 * strength * a)
		draw_circle(pos, br, c)
		draw_circle(pos, br * 0.68, c)
		draw_circle(pos, br * 0.38, c)


func _draw_belt() -> void:
	var s := _bump(altitude, 20500.0, 3800.0)
	if s < 0.02:
		return
	for r: Vector3 in belt_rocks:
		var y := fposmod(r.y + altitude * 0.3, H)
		var x := fposmod(r.x + t * 12.0 * r.z, W)
		draw_circle(Vector2(x, y), r.z, Color(0.55, 0.45, 0.38, 0.6 * s))


## Dönen gezegen karesini çiz (size = ekrandaki boyut)
func _draw_anim(name: String, center: Vector2, size: Vector2, fps: float, alpha: float = 1.0) -> void:
	var info: Dictionary = WD.SHEETS[name]
	var cols: int = info["cols"]
	var n: int = info["frames"]
	var fw: float = info["fw"]
	var fh: float = info["fh"]
	var k := int(t * fps) % n
	var src := Rect2(float(k % cols) * fw, float(k / cols) * fh, fw, fh)
	draw_texture_rect_region(sheets[name], Rect2(center - size * 0.5, size), src, Color(1, 1, 1, alpha))


func _draw_planets() -> void:
	for p: Dictionary in WD.PLANETS:
		var palt: float = p["alt"]
		var name: String = p["tex"]
		var info: Dictionary = WD.SHEETS[name]
		var sc: float = p["scale"]
		var size := Vector2(info["fw"], info["fh"]) * sc
		var sy := H * 0.5 + (altitude - palt) * PLANET_PARALLAX
		if sy < -size.y or sy > H + size.y:
			continue
		var px: float = p["x"]
		_draw_anim(name, Vector2(px, sy), size, WD.PLANET_FPS)


## Dünya: önce düz bir ufuk, yükseldikçe kıvrılır ve küçülerek uzaklaşır
func _draw_earth_globe() -> void:
	var vis := smoothstep(500.0, 1400.0, altitude)
	if vis <= 0.01:
		return
	var k := smoothstep(800.0, 9000.0, altitude)
	var R := lerpf(4200.0, 520.0, pow(k, 0.6))                 # yarıçap küçülür -> kıvrım artar
	var top_y := H - lerpf(150.0, 300.0, smoothstep(800.0, 3000.0, altitude))
	top_y += maxf(0.0, altitude - 4500.0) * 0.08               # sonra aşağı kayıp gider
	if top_y > H + 40.0:
		return
	var c := Vector2(W * 0.5, top_y + R)
	# atmosfer kenarı (ince mavi parıltı)
	for i in 8:
		var rr := R + 4.0 + i * 7.0
		draw_arc(c, rr, PI * 1.02, TAU * 0.99, 180, Color(0.45, 0.72, 1.0, (0.16 - i * 0.018) * vis), 9.0)
	_draw_anim("earth", c, Vector2(R, R) * 2.0, 1.2, vis)
	draw_arc(c, R + 1.0, PI * 1.02, TAU * 0.99, 180, Color(0.7, 0.88, 1.0, 0.55 * vis), 2.5)


func _draw_streaks() -> void:
	var atm := 1.0 - smoothstep(1400.0, 2300.0, altitude)
	var a := clampf((speed - 150.0) / 450.0, 0.0, 1.0) * atm * smoothstep(150.0, 500.0, altitude)
	if a <= 0.01:
		return
	for s3: Vector3 in streaks:
		var l := 30.0 + speed * 0.12 * s3.z
		draw_line(Vector2(s3.x, s3.y - l), Vector2(s3.x, s3.y), Color(1, 1, 1, 0.22 * a * s3.z), 1.5)


func _update_streak(delta: float) -> void:
	if altitude < WD.SPACE_ALT:
		return
	if streak_t >= 0.0:
		streak_t += delta
		streak_pos += streak_dir * delta
		if streak_t > 0.9:
			streak_t = -1.0
	else:
		next_streak -= delta
		if next_streak <= 0.0:
			next_streak = rng.randf_range(3.0, 8.0)
			streak_t = 0.0
			streak_pos = Vector2(rng.randf_range(100, W - 100), rng.randf_range(20, H * 0.5))
			var sx := 1.0 if rng.randf() < 0.5 else -1.0
			streak_dir = Vector2(sx * rng.randf_range(500, 800), rng.randf_range(150, 350))


func _draw_streak(a: float) -> void:
	if streak_t < 0.0:
		return
	var fade := sin(streak_t / 0.9 * PI)
	var tail := streak_pos - streak_dir.normalized() * 120.0
	draw_line(tail, streak_pos, Color(1, 1, 1, 0.15 * fade * a), 3.0)
	draw_line(tail.lerp(streak_pos, 0.5), streak_pos, Color(1, 1, 1, 0.7 * fade * a), 1.5)
