extends Node2D
## Roketin içinden geçtiği kalın bulut katmanı. Oyun iki tane oluşturur:
## biri roketin arkasında, biri önünde (içinden geçme hissi için).

const DECK_Y := -1350.0
var front := false
var t := 0.0
var tex: Array = []


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	tex = [load("res://asset/clouds/stratus_1.png"), load("res://asset/clouds/stratus_2.png")]


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func _draw() -> void:
	var layers := [[1, 1.7, 50.0, 0.75, 9.0]] if front else [[0, 1.6, -40.0, 0.95, 5.0], [1, 1.4, -110.0, 0.7, 3.0]]
	for L in layers:
		var tx: Texture2D = tex[L[0]]
		var sc: float = L[1]
		var w := tx.get_width() * sc
		var h := tx.get_height() * sc
		var speed: float = L[4]
		var x := -1400.0 + fposmod(t * speed, w) - w
		while x < 2700.0:
			draw_texture_rect(tx, Rect2(x, DECK_Y - h * 0.5 + float(L[2]), w, h), false, Color(1, 1, 1, L[3]))
			x += w - 2.0
