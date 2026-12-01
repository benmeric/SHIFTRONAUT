extends Node2D
## Atmosferdeki bulutlar. (Zemin, binalar, kule ve asansör artık Main.tscn'de ayrı düğümler.)

var arm_extend := 1.0   # eski kod uyumluluğu
var t := 0.0
var clouds: Array = []   # [doku, konum, ölçek, alfa, kayma hızı]
var cumulus: Array = []
var stratus: Array = []

const DECK_Y := -1350.0  # roketin içinden geçtiği kalın bulut katmanı


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	for i in 6:
		cumulus.append(load("res://asset/clouds/cumulus_%d.png" % (i + 1)))
	for i in 2:
		stratus.append(load("res://asset/clouds/stratus_%d.png" % (i + 1)))
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	# alçak kümülüsler (yere yakın, küçük) -> yükseldikçe büyük ve seyrek
	for i in 22:
		var y := -rng.randf_range(260.0, 1250.0)
		if absf(y - DECK_Y) < 160.0:
			continue
		var sc := lerpf(0.55, 1.3, clampf(-y / 1250.0, 0.0, 1.0)) * rng.randf_range(0.8, 1.2)
		clouds.append([cumulus[rng.randi() % 6], Vector2(rng.randf_range(-700, 1900), y), sc, rng.randf_range(0.75, 0.95), rng.randf_range(4.0, 14.0)])


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func _draw() -> void:
	for c in clouds:
		var tex: Texture2D = c[0]
		var pos: Vector2 = c[1]
		var sc: float = c[2]
		var a: float = c[3]
		var drift: float = c[4]
		pos.x = fposmod(pos.x + t * drift + 800.0, 2600.0) - 800.0
		var size := tex.get_size() * sc
		draw_texture_rect(tex, Rect2(pos - size * 0.5, size), false, Color(1, 1, 1, a))
