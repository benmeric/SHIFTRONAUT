extends RefCounted
## Parçacık efektleri için yardımcılar (asset gerektirmez).

static var _soft_tex: Texture2D = null


static func soft_texture() -> Texture2D:
	if _soft_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.width = 32
		tex.height = 32
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		_soft_tex = tex
	return _soft_tex


static func make_ramp(a: Color, b: Color) -> Gradient:
	var g := Gradient.new()
	g.set_color(0, a)
	g.set_color(1, b)
	return g


## Tek seferlik patlama/kıvılcım. Bitince kendini siler.
static func burst(parent: Node, pos: Vector2, col_a: Color, col_b: Color, amount: int, speed: float, life: float = 0.9, size: float = 0.5) -> void:
	var p := CPUParticles2D.new()
	p.texture = soft_texture()
	p.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	p.amount = amount
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.92
	p.spread = 180.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = speed * 0.25
	p.initial_velocity_max = speed
	p.damping_min = speed * 0.4
	p.damping_max = speed * 0.9
	p.scale_amount_min = size * 0.6
	p.scale_amount_max = size * 1.4
	p.color_ramp = make_ramp(col_a, col_b)
	p.local_coords = false
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)
