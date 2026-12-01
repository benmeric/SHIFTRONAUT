extends Node2D
## Asansör: kablolar + sarı platform. Düğümün x konumu sahneden ayarlanır.
## platform_y: platformun dünya y'si (oyun kodu tween ile oynatır).

@export var cable_top := -290.0      ## kabloların üst ucu (dünya y)
@export var width := 30.0
var platform_y := 0.0


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var py := platform_y - global_position.y
	var top := cable_top - global_position.y
	var hw := width * 0.5
	draw_line(Vector2(-hw + 4, py - 4), Vector2(-hw + 4, top), Color(0.12, 0.12, 0.14), 1.0)
	draw_line(Vector2(hw - 4, py - 4), Vector2(hw - 4, top), Color(0.12, 0.12, 0.14), 1.0)
	draw_rect(Rect2(-hw, py - 4, width, 4), Color(0.95, 0.75, 0.15))
