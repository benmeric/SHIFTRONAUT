extends Node2D

const FX := preload("res://scripts/fx.gd")
## Tehlike: meteor, uzay çöpü veya hurda uydu. Yatay olarak ekranı geçer.

enum Kind { METEOR, JUNK, SATELLITE }

const METEOR_LARGE := ["res://asset/meteor/meteor_large_1.png", "res://asset/meteor/meteor_large_2.png", "res://asset/meteor/meteor_large_3.png"]
const METEOR_MEDIUM := ["res://asset/meteor/meteor_medium_1.png", "res://asset/meteor/meteor_medium_2.png", "res://asset/meteor/meteor_medium_3.png", "res://asset/meteor/meteor_medium_4.png"]
const METEOR_HUGE := "res://asset/meteor/meteor_huge.png"
const METEOR_SMALL := ["res://asset/meteor/meteor_small_1.png", "res://asset/meteor/meteor_small_2.png", "res://asset/meteor/meteor_small_3.png", "res://asset/meteor/meteor_small_4.png", "res://asset/meteor/meteor_small_5.png", "res://asset/meteor/meteor_small_6.png"]
const JUNK_TEX := ["res://asset/junk/fuel_tank.png", "res://asset/junk/gold_foil.png", "res://asset/junk/bolt_nut.png", "res://asset/junk/truss.png", "res://asset/junk/nozzle.png", "res://asset/junk/wrench.png", "res://asset/junk/cables.png", "res://asset/junk/hull_plate.png"]
const SAT_TEX := ["res://asset/junk/satellite.png", "res://asset/junk/solar_panel.png", "res://asset/junk/cubesat.png", "res://asset/junk/radar_dish.png"]

var tex: Texture2D
var tex_scale := 1.0

var kind: int = Kind.METEOR
var variant := 0
var vel := Vector2.ZERO
var radius := 24.0
var hit_radius := 20.0
var rot_speed := 0.0
var shape := PackedVector2Array()
var craters: Array = []
var base_color := Color(0.5, 0.42, 0.36)
var hot := false
var broken := false
var t := 0.0
var spin := 0.0   # görsel dönüş (düğüm dönmez ki ateş izi doğru yöne aksın)


func setup(k: int, r: float, v: Vector2, rng: RandomNumberGenerator) -> void:
	kind = k
	radius = r
	vel = v
	rot_speed = rng.randf_range(-2.2, 2.2)
	spin = rng.randf() * TAU
	t = rng.randf() * 10.0
	match kind:
		Kind.METEOR:
			hit_radius = r * 0.82
			var n := 11
			for i in n:
				var a := TAU * i / n
				shape.append(Vector2(cos(a), sin(a)) * r * rng.randf_range(0.74, 1.08))
			base_color = Color(0.42, 0.36, 0.31).lerp(Color(0.62, 0.56, 0.5), rng.randf())
			for i in 3:
				var cp := Vector2(rng.randf_range(-0.38, 0.38), rng.randf_range(-0.38, 0.38)) * r
				craters.append([cp, r * rng.randf_range(0.1, 0.22)])
			hot = rng.randf() < 0.35
		Kind.JUNK:
			hit_radius = r * 0.85
			variant = rng.randi_range(0, 1)
			base_color = Color(0.62, 0.64, 0.68).lerp(Color(0.8, 0.8, 0.82), rng.randf())
			shape = PackedVector2Array([
				Vector2(-r * 0.95, -r * rng.randf_range(0.35, 0.6)),
				Vector2(r * rng.randf_range(0.6, 0.95), -r * 0.55),
				Vector2(r * 0.9, r * rng.randf_range(0.3, 0.6)),
				Vector2(-r * rng.randf_range(0.5, 0.9), r * 0.5),
			])
			rot_speed *= 1.5
		Kind.SATELLITE:
			hit_radius = r * 0.9
			rot_speed *= 0.4
			base_color = Color(0.9, 0.72, 0.3)
	var path: String
	match kind:
		Kind.METEOR:
			if r > 45.0:
				path = METEOR_HUGE
			elif r > 26.0:
				path = METEOR_LARGE[rng.randi() % METEOR_LARGE.size()]
			else:
				path = METEOR_MEDIUM[rng.randi() % METEOR_MEDIUM.size()]
		Kind.JUNK:
			path = JUNK_TEX[rng.randi() % JUNK_TEX.size()]
		_:
			path = SAT_TEX[rng.randi() % SAT_TEX.size()]
	tex = load(path)
	if kind == Kind.METEOR:
		add_child(_make_trail())
	tex_scale = (r * 2.3) / maxf(tex.get_width(), tex.get_height())


func _process(delta: float) -> void:
	t += delta
	position += vel * delta
	spin += rot_speed * delta
	queue_redraw()


func _draw() -> void:
	match kind:
		Kind.METEOR:
			_draw_meteor()
		Kind.JUNK:
			_draw_junk()
		Kind.SATELLITE:
			_draw_satellite()


func _draw_meteor() -> void:
	if hot:
		var g := radius * 3.4
		draw_texture_rect(FX.soft_texture(), Rect2(-g * 0.5, -g * 0.5, g, g), false, Color(1.0, 0.55, 0.2, 0.45))
	_draw_tex(Color(1.0, 0.85, 0.75) if hot else Color.WHITE)


## Gerçekçi ateş/toz izi: dünyada kalan parçacıklar
func _make_trail() -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = FX.soft_texture()
	p.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	p.local_coords = false
	p.amount = 70 if hot else 26
	p.lifetime = 0.75 if hot else 1.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radius * 0.45
	p.direction = -vel.normalized()
	p.spread = 10.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 10.0
	p.initial_velocity_max = 50.0
	p.scale_amount_min = radius * 0.03
	p.scale_amount_max = radius * 0.055
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(1.0, 0.15))
	p.scale_amount_curve = curve
	var g := Gradient.new()
	if hot:
		g.set_color(0, Color(1.0, 0.97, 0.8, 0.95))
		g.set_color(1, Color(0.35, 0.08, 0.05, 0.0))
		g.add_point(0.18, Color(1.0, 0.75, 0.3, 0.85))
		g.add_point(0.5, Color(0.95, 0.35, 0.08, 0.5))
	else:
		g.set_color(0, Color(0.75, 0.72, 0.7, 0.28))
		g.set_color(1, Color(0.45, 0.45, 0.5, 0.0))
	p.color_ramp = g
	p.emitting = true
	return p


func _draw_tex(tint: Color) -> void:
	var sz := tex.get_size()
	draw_set_transform(Vector2.ZERO, spin, Vector2(tex_scale, tex_scale))
	draw_texture(tex, -sz * 0.5, tint)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_junk() -> void:
	_draw_tex(Color.WHITE)


func _draw_satellite() -> void:
	_draw_tex(Color.WHITE)
	if fmod(t, 1.0) < 0.5:
		draw_circle(Vector2(radius * 0.3, radius * 0.25), 2.5, Color(1.0, 0.2, 0.2))
