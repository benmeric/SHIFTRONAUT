extends Node2D
## Arayüz: irtifa, bölge, can (kalpler), uyarı okları, başlık/ipucu yazıları, oyun sonu.

const WD := preload("res://scripts/world_data.gd")
const Loc := preload("res://scripts/loc.gd")
var FONT: FontFile = load("res://asset/fonts/PixelifySans.ttf")

var hp := 3
var max_hp := 3
var altitude_px := 0.0
var zone_index := 0        # WD.ZONES indeksi; adı Loc'tan çevrilir
var warnings: Array = []    # Vector3(taraf 0=sol 1=sağ, ekran y, yakınlık 0..1)
var t := 0.0
var flash := 0.0
var fog := 0.0
var fuel := 1.0
var max_fuel := 1.0
var run_coins := 0
var total_coins := 0
var coin_label: Label
var fuel_label: Label
var over_extra: Label
var best_px := 0.0
var ui_hidden := false       # menüdeyken oyun arayüzü gizli
var show_warnings := true
var vspeed := 0.0   # km/s (yukarı +)
var tape_box: StyleBoxFlat
# Sağdaki irtifa haritası
const MAP_X := 1236.0
const MAP_TOP := 135.0
const MAP_BOTTOM := 690.0
const MAP_MAX_ALT := 92000.0
const MAP_ICON := 16.0   # haritada tüm gezegenler aynı boyutta (gezegen çapı, px)
# kare içindeki gezegen çapı (halkalı gezegenlerde kare daha büyük)
const MAIN_BODIES := {"earth": 512.0, "moon": 110.0, "mars": 140.0, "jupiter": 300.0, "saturn": 190.0, "uranus": 140.0, "neptune": 150.0, "pluto": 60.0}
var map_tex := {}
var rocket_icon: Texture2D
var game_over := false
var heart_poly := PackedVector2Array()

var alt_label: Label
var zone_label: Label
var next_label: Label
var banner_title: Label
var banner_sub: Label
var prompt_label: Label
var over_title: Label
var over_sub: Label
var over_hint: Label
var banner_tween: Tween
var toast_label: Label
var toast_tween: Tween


func _ready() -> void:
	FONT.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	FONT.hinting = TextServer.HINTING_NONE
	FONT.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	for n: String in WD.SHEETS.keys():
		map_tex[n] = load("res://asset/planets/%s.png" % n)
	rocket_icon = load("res://asset/rocket/rocket_full.png")
	for i in 32:
		var a := TAU * i / 32.0
		var x := 16.0 * pow(sin(a), 3.0)
		var y := -(13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a))
		heart_poly.append(Vector2(x, y) * 0.9)

	alt_label = _label(34, Vector2(28, 14), Vector2(700, 46), HORIZONTAL_ALIGNMENT_LEFT)
	alt_label.visible = false
	zone_label = _label(20, Vector2(30, 14), Vector2(700, 30), HORIZONTAL_ALIGNMENT_LEFT)
	next_label = _label(17, Vector2(30, 42), Vector2(700, 26), HORIZONTAL_ALIGNMENT_LEFT)
	tape_box = StyleBoxFlat.new()
	tape_box.bg_color = Color(0.02, 0.04, 0.08, 0.55)
	tape_box.set_corner_radius_all(6)
	tape_box.set_border_width_all(2)
	tape_box.border_color = Color(0.5, 0.75, 0.9, 0.5)
	next_label.modulate = Color(0.8, 0.85, 1.0)
	banner_title = _label(52, Vector2(0, 150), Vector2(1280, 70), HORIZONTAL_ALIGNMENT_CENTER)
	banner_sub = _label(24, Vector2(0, 222), Vector2(1280, 40), HORIZONTAL_ALIGNMENT_CENTER)
	banner_title.modulate.a = 0.0
	banner_sub.modulate.a = 0.0
	toast_label = _label(26, Vector2(0, 290), Vector2(1280, 40), HORIZONTAL_ALIGNMENT_CENTER)
	toast_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	toast_label.modulate.a = 0.0
	prompt_label = _label(30, Vector2(0, 610), Vector2(1280, 50), HORIZONTAL_ALIGNMENT_CENTER)
	over_title = _label(64, Vector2(0, 225), Vector2(1280, 84), HORIZONTAL_ALIGNMENT_CENTER)
	over_title.add_theme_color_override("font_color", Color(1.0, 0.45, 0.32))
	over_sub = _label(28, Vector2(0, 320), Vector2(1280, 44), HORIZONTAL_ALIGNMENT_CENTER)
	over_extra = _label(24, Vector2(0, 368), Vector2(1280, 40), HORIZONTAL_ALIGNMENT_CENTER)
	over_extra.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	over_hint = _label(26, Vector2(0, 425), Vector2(1280, 40), HORIZONTAL_ALIGNMENT_CENTER)
	fuel_label = _label(16, Vector2(490, 4), Vector2(300, 22), HORIZONTAL_ALIGNMENT_CENTER)
	coin_label = _label(22, Vector2(980, 64), Vector2(270, 32), HORIZONTAL_ALIGNMENT_RIGHT)
	coin_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	hide_gameover()


func _label(size: int, pos: Vector2, box: Vector2, align: HorizontalAlignment) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = box
	l.horizontal_alignment = align
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 8)
	add_child(l)
	return l


func set_hp(value: int, maximum: int) -> void:
	if value < hp:
		flash = 1.0
	hp = value
	max_hp = maximum


func show_banner(title: String, sub: String) -> void:
	banner_title.text = title
	banner_sub.text = sub
	if banner_tween and banner_tween.is_valid():
		banner_tween.kill()
	banner_title.modulate.a = 0.0
	banner_sub.modulate.a = 0.0
	banner_tween = create_tween()
	banner_tween.tween_property(banner_title, "modulate:a", 1.0, 0.4)
	banner_tween.parallel().tween_property(banner_sub, "modulate:a", 1.0, 0.4)
	banner_tween.tween_interval(2.8)
	banner_tween.tween_property(banner_title, "modulate:a", 0.0, 0.7)
	banner_tween.parallel().tween_property(banner_sub, "modulate:a", 0.0, 0.7)


func toast(text: String) -> void:
	toast_label.text = text
	if toast_tween and toast_tween.is_valid():
		toast_tween.kill()
	toast_label.modulate.a = 1.0
	toast_tween = create_tween()
	toast_tween.tween_interval(1.4)
	toast_tween.tween_property(toast_label, "modulate:a", 0.0, 0.6)


func show_prompt(text: String) -> void:
	prompt_label.text = text


func show_gameover(alt_km: int, best_km: int, new_record: bool, title: String = "", extra: String = "") -> void:
	game_over = true
	if banner_tween and banner_tween.is_valid():
		banner_tween.kill()
	banner_title.modulate.a = 0.0
	banner_sub.modulate.a = 0.0
	toast_label.modulate.a = 0.0
	over_title.text = title if title != "" else Loc.t("over_destroyed")
	over_extra.text = extra
	over_extra.visible = true
	var rec := Loc.t("gameover_new_record") if new_record else Loc.f("gameover_record", [best_km])
	over_sub.text = Loc.f("gameover_sub", [alt_km, rec])
	over_hint.text = Loc.t("gameover_hint")
	over_title.visible = true
	over_sub.visible = true
	over_hint.visible = true
	show_prompt("")


func hide_gameover() -> void:
	game_over = false
	over_title.visible = false
	over_sub.visible = false
	over_hint.visible = false
	if over_extra:
		over_extra.visible = false


func _process(delta: float) -> void:
	t += delta
	flash = maxf(0.0, flash - delta * 2.5)
	var km := int(altitude_px * WD.KM_PER_PX)
	alt_label.text = Loc.f("hud_alt", [km])
	zone_label.text = Loc.f("hud_zone", [Loc.zone_name(zone_index)])
	next_label.text = ""
	for i in WD.ZONES.size():
		var z: Dictionary = WD.ZONES[i]
		var za: float = z["alt"]
		if za > altitude_px:
			next_label.text = Loc.f("hud_next", [Loc.zone_name(i), int((za - altitude_px) * WD.KM_PER_PX)])
			break
	prompt_label.modulate.a = 0.6 + 0.4 * sin(t * 4.0)
	for l in [zone_label, next_label, coin_label, prompt_label]:
		l.visible = not ui_hidden
	fuel_label.visible = false
	coin_label.text = Loc.f("hud_coins", [run_coins, total_coins])
	over_hint.modulate.a = 0.6 + 0.4 * sin(t * 4.0)
	queue_redraw()


func _draw() -> void:
	if fog > 0.01:
		draw_rect(Rect2(0, 0, 1280, 720), Color(0.93, 0.95, 0.98, fog))
	if flash > 0.0:
		draw_rect(Rect2(0, 0, 1280, 720), Color(1.0, 0.1, 0.05, 0.3 * flash))
	if game_over:
		draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.5))
	if ui_hidden:
		return

	# Coin simgesi
	draw_circle(Vector2(1262, 80), 9, Color(0.72, 0.45, 0.05))
	draw_circle(Vector2(1262, 80), 7.5, Color(1.0, 0.78, 0.18))

	_draw_altitude_map()
	_draw_alt_tape()

	# Uyarı okları (ekrana girmek üzere olan tehlikeler)
	for w: Vector3 in (warnings if show_warnings else []):
		var y := clampf(w.y, 130.0, 700.0)
		var near := clampf(w.z, 0.0, 1.0)
		var blink := 0.55 + 0.45 * sin(t * 14.0)
		var col := Color(1.0, 0.55 + 0.3 * (1.0 - near), 0.1, (0.3 + 0.7 * near) * blink)
		var tri: PackedVector2Array
		if w.x < 0.5:
			tri = PackedVector2Array([Vector2(10, y - 14), Vector2(34, y), Vector2(10, y + 14)])
		else:
			tri = PackedVector2Array([Vector2(1270, y - 14), Vector2(1270, y + 14), Vector2(1246, y)])
		draw_colored_polygon(tri, col)


## Gezegen gövdesi MAP_ICON boyutunda görünsün diye kare yüksekliği
func _icon_h(name: String) -> float:
	var fh: float = WD.SHEETS[name]["fh"]
	var diam: float = MAIN_BODIES[name]
	return MAP_ICON * fh / diam


func _map_y(alt: float) -> float:
	return lerpf(MAP_BOTTOM, MAP_TOP, clampf(alt / MAP_MAX_ALT, 0.0, 1.0))


func _icon(name: String, center: Vector2, h: float, alpha: float) -> void:
	var info: Dictionary = WD.SHEETS[name]
	var fw: float = info["fw"]
	var fh: float = info["fh"]
	var size := Vector2(h * fw / fh, h)
	draw_texture_rect_region(map_tex[name], Rect2(center - size * 0.5, size), Rect2(0, 0, fw, fh), Color(1, 1, 1, alpha))


## Sağda dikey yolculuk çizgisi: gezegenler + roketin konumu + rekor
func _draw_altitude_map() -> void:
	var x := MAP_X
	var y_now := _map_y(altitude_px)
	# arka çizgi + gidilen kısım
	draw_line(Vector2(x, MAP_TOP), Vector2(x, MAP_BOTTOM), Color(0, 0, 0, 0.55), 6.0)
	draw_line(Vector2(x, MAP_TOP), Vector2(x, MAP_BOTTOM), Color(1, 1, 1, 0.25), 2.0)
	draw_line(Vector2(x, y_now), Vector2(x, MAP_BOTTOM), Color(0.35, 0.85, 1.0, 0.9), 3.0)
	# uydular: küçük noktalar
	for p: Dictionary in WD.PLANETS:
		var name: String = p["tex"]
		var palt: float = p["alt"]
		if not MAIN_BODIES.has(name):
			var passed := altitude_px >= palt
			draw_circle(Vector2(x, _map_y(palt)), 2.5, Color(0.85, 0.85, 0.9, 0.5 if passed else 0.9))
	# ana gezegenler: ikonlar
	_icon("earth", Vector2(x, MAP_BOTTOM + 4.0), _icon_h("earth"), 1.0)
	for p: Dictionary in WD.PLANETS:
		var name: String = p["tex"]
		if MAIN_BODIES.has(name):
			var palt: float = p["alt"]
			var passed := altitude_px >= palt
			_icon(name, Vector2(x, _map_y(palt)), _icon_h(name), 0.55 if passed else 1.0)
	# rekor işareti
	if best_px > 10.0:
		var yb := _map_y(best_px)
		draw_line(Vector2(x - 12, yb), Vector2(x + 12, yb), Color(1.0, 0.8, 0.2, 0.9), 2.0)
		draw_string(FONT, Vector2(x - 58, yb + 4), Loc.t("hud_record"), HORIZONTAL_ALIGNMENT_RIGHT, 40, 11, Color(1.0, 0.8, 0.2))
	# roket ikonu (çizginin solunda, bulunduğu irtifada)
	var rh := 30.0
	var rs := Vector2(rh * rocket_icon.get_width() / rocket_icon.get_height(), rh)
	var rp := Vector2(x - 20.0, y_now)
	draw_line(Vector2(rp.x + 5, y_now), Vector2(x - 3, y_now), Color(0.35, 0.85, 1.0, 0.9), 2.0)
	draw_texture_rect(rocket_icon, Rect2(rp - rs * 0.5, rs), false)


## Uçaklardaki gibi kayan irtifa şeridi (sol taraf)
func _draw_alt_tape() -> void:
	var x0 := 44.0
	var w := 96.0
	var top := 130.0
	var bot := 690.0
	var cy := (top + bot) * 0.5
	var km := altitude_px * WD.KM_PER_PX
	var ppk := 4.0                      # 1 km = 4 piksel (10 km = 40 px)
	draw_style_box(tape_box, Rect2(x0, top, w, bot - top))
	draw_string(FONT, Vector2(x0, top - 8), Loc.t("hud_tape"), HORIZONTAL_ALIGNMENT_CENTER, w, 14, Color(0.7, 0.9, 1.0))
	var cyan := Color(0.45, 0.9, 1.0)
	# çizgiler
	var k0 := int(floor((km - (bot - cy) / ppk) / 10.0)) * 10
	var k1 := int(ceil((km + (cy - top) / ppk) / 10.0)) * 10
	var k := maxi(k0, 0)
	while k <= k1:
		var y := cy - (float(k) - km) * ppk
		if y > top + 6.0 and y < bot - 6.0:
			var edge := clampf(minf(y - top, bot - y) / 60.0, 0.0, 1.0)   # uçlarda soluklaş
			var major := k % 50 == 0
			var len := 20.0 if major else 9.0
			draw_line(Vector2(x0 + w - len - 4.0, y), Vector2(x0 + w - 4.0, y), Color(1, 1, 1, 0.8 * edge), 2.0 if major else 1.0)
			if major:
				draw_string(FONT, Vector2(x0 + 6.0, y + 6.0), str(k), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(1, 1, 1, 0.9 * edge))
		k += 10
	# bölge işaretleri (Atmosfer, Ay, Mars...)
	for i in WD.ZONES.size():
		var z: Dictionary = WD.ZONES[i]
		var zk: float = float(z["alt"]) * WD.KM_PER_PX
		var zy := cy - (zk - km) * ppk
		if zk > 0.0 and zy > top + 8.0 and zy < bot - 8.0:
			draw_line(Vector2(x0 + 2.0, zy), Vector2(x0 + w - 2.0, zy), Color(1.0, 0.8, 0.3, 0.55), 1.0)
			draw_string(FONT, Vector2(x0 + w + 6.0, zy + 5.0), Loc.zone_name(i).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.82, 0.35, 0.85))
	# rekor işareti
	var bk := best_px * WD.KM_PER_PX
	var by := cy - (bk - km) * ppk
	if bk > 1.0 and by > top + 6.0 and by < bot - 6.0:
		draw_colored_polygon(PackedVector2Array([Vector2(x0 + 2, by - 6), Vector2(x0 + 12, by), Vector2(x0 + 2, by + 6)]), Color(1.0, 0.8, 0.2))
	# o anki değer kutusu (ok şeklinde)
	var box := PackedVector2Array([Vector2(x0 - 6, cy - 19), Vector2(x0 + w - 6, cy - 19), Vector2(x0 + w + 8, cy), Vector2(x0 + w - 6, cy + 19), Vector2(x0 - 6, cy + 19)])
	draw_colored_polygon(box, Color(0.0, 0.02, 0.05, 0.95))
	var outline := box.duplicate()
	outline.append(box[0])
	draw_polyline(outline, cyan, 2.0)
	draw_string(FONT, Vector2(x0 - 2, cy + 9), "%d" % int(km), HORIZONTAL_ALIGNMENT_RIGHT, w - 10.0, 26, cyan.lightened(0.3))
	# dikey hız çubuğu (sağda, ortadan yukarı/aşağı)
	var vx := x0 + w + 2.0
	var vmax := 70.0
	var vh := clampf(vspeed / 62.0, -1.0, 1.0) * vmax
	draw_rect(Rect2(vx - 4.0, cy - vmax, 4.0, vmax * 2.0), Color(1, 1, 1, 0.12))
	var vc := Color(0.4, 1.0, 0.5) if vspeed >= 0.0 else Color(1.0, 0.45, 0.35)
	if absf(vh) > 0.5:
		draw_rect(Rect2(vx - 4.0, minf(cy, cy - vh), 4.0, absf(vh)), vc)
	draw_string(FONT, Vector2(x0, cy + 40), "%+.0f km/s" % vspeed, HORIZONTAL_ALIGNMENT_CENTER, w, 14, vc)
