extends Node2D
## Ana menü — tek tuş (SHIFT) ile gezinme.
##   Kısa dokun  -> sonraki seçenek
##   Basılı tut  -> seç (çubuk dolunca)
##
## Tüm arayüz koddan çizilir: kayan seçim paneli, ikonlar, istatistik rozetleri,
## yıldız alanı ve SHIFT tuş kapağı.

const Loc := preload("res://scripts/loc.gd")
const FX := preload("res://scripts/fx.gd")

signal play
signal settings_changed
signal reset_save
signal moved
signal activated

const TAP_MAX := 0.35
const HOLD_T := 0.7

const MX := 74.0               # menü sol kenar boşluğu
const PANEL_W := 470.0         # seçim paneli genişliği
const ICON_X := 26.0           # ikon sütunu (MX'e göre)
const LABEL_X := 56.0          # yazı sütunu (MX'e göre)
const LOGO_WIDTH := 340.0
const LOGO_CENTER := Vector2(MX + LOGO_WIDTH * 0.5, 96.0)

# Hakkında ekranındaki bağlantılar
const SITE_URL := "https://rumer.tr/"
const JAM_URL := "https://itch.io/jam/game-off-2026"

var FONT: FontFile = load("res://asset/fonts/PixelifySans.ttf")
var screen := "main"
var sel := 0
var held := false
var hold_t := 0.0
var consumed := false
var t := 0.0

var settings := {"volume": 1.0, "lang": Loc.DEFAULT_LANG, "shake": true, "fullscreen": true, "warnings": true}
var stats := {"best_km": 0, "coins": 0, "tank": 0}
var note := ""                 # kısa bildirim ("Kayıt sıfırlandı" gibi)
var note_t := 0.0

var key_press := 0.0           # logodaki/tuş kapağındaki Shift: 0 = yukarıda, 1 = basılı
var sel_y := 0.0               # seçim panelinin animasyonlu y'si
var fade := 1.0                # ekran geçişi karartması
var desc_a := 1.0              # açıklama yazısının solması

var tex_space: Texture2D = load("res://asset/space/deep_space.png")
var tex_earth: Texture2D = load("res://asset/planets/earth.png")
var tex_moon: Texture2D = load("res://asset/planets/moon.png")
var logo_tex := {}
var stars: Array = []          # Vector4(x, y, boyut, faz)

var panel_box: StyleBoxFlat
var chip_box: StyleBoxFlat
var key_box: StyleBoxFlat
var key_shadow: StyleBoxFlat


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	FONT.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	FONT.hinting = TextServer.HINTING_NONE
	FONT.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	logo_tex["up"] = load("res://asset/logo/logo_key_up.png")
	logo_tex["down"] = load("res://asset/logo/logo_key_down.png")
	_build_stars()
	_build_boxes()
	sel_y = _row_y(0)


func _build_stars() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261201
	for i in 90:
		stars.append(Vector4(rng.randf() * 1280.0, rng.randf() * 720.0,
				rng.randf_range(1.0, 2.6), rng.randf() * TAU))


func _build_boxes() -> void:
	panel_box = StyleBoxFlat.new()
	panel_box.bg_color = Color(0.05, 0.09, 0.17, 0.74)
	panel_box.set_corner_radius_all(12)
	panel_box.set_border_width_all(1)
	panel_box.border_color = Color(0.55, 0.8, 1.0, 0.22)

	chip_box = StyleBoxFlat.new()
	chip_box.bg_color = Color(0.03, 0.06, 0.12, 0.55)
	chip_box.set_corner_radius_all(8)
	chip_box.set_border_width_all(1)
	chip_box.border_color = Color(0.5, 0.75, 0.95, 0.22)

	key_box = StyleBoxFlat.new()
	key_box.bg_color = Color(0.88, 0.9, 0.94, 0.96)
	key_box.set_corner_radius_all(6)
	key_box.set_border_width_all(2)
	key_box.border_color = Color(0.32, 0.37, 0.47, 0.9)

	key_shadow = StyleBoxFlat.new()
	key_shadow.bg_color = Color(0.08, 0.1, 0.16, 0.9)
	key_shadow.set_corner_radius_all(6)


# ---------------------------------------------------------------- yerleşim

func _list_y() -> float:
	match screen:
		"settings":
			return 210.0
		"howto":
			return 440.0
		"about":
			return 410.0
		"confirm":
			return 250.0
	return 276.0


func _item_h() -> float:
	if screen == "main":
		return 58.0
	return 62.0 if screen == "confirm" else 52.0


func _row_y(i: int) -> float:
	return _list_y() + i * _item_h()


# ---------------------------------------------------------------- durum

func set_stats(best_km: int, coins: int, tank_lvl: int) -> void:
	stats = {"best_km": best_km, "coins": coins, "tank": tank_lvl}


## Kısa bildirim göster (menünün altında, kendiliğinden solar)
func flash(text: String) -> void:
	note = text
	note_t = 3.2


func items() -> Array:
	match screen:
		"main":
			var a := [Loc.t("menu_play"), Loc.t("menu_settings"), Loc.t("menu_howto"), Loc.t("menu_about")]
			if not OS.has_feature("web"):
				a.append(Loc.t("menu_quit"))
			return a
		"settings":
			return [
				Loc.f("set_volume", [int(round(float(settings["volume"]) * 100.0))]),
				Loc.f("set_lang", [Loc.lang_label(String(settings["lang"]))]),
				Loc.f("set_shake", [_onoff(settings["shake"])]),
				Loc.f("set_fullscreen", [_onoff(settings["fullscreen"])]),
				Loc.f("set_warnings", [_onoff(settings["warnings"])]),
				Loc.t("set_reset"),
				Loc.t("back"),
			]
		"howto":
			return [Loc.t("back")]
		"about":
			return [Loc.t("about_link_site"), Loc.t("about_link_jam"), Loc.t("back")]
		"confirm":
			return [Loc.t("no"), Loc.t("yes_delete")]
	return []


func _onoff(v: bool) -> String:
	return Loc.onoff(v)


func open(scr: String = "main") -> void:
	screen = scr
	sel = 0
	held = false
	hold_t = 0.0
	consumed = false
	visible = true
	fade = 1.0
	desc_a = 1.0
	note_t = 0.0
	sel_y = _row_y(0)


## Oyun her karede çağırır (pressed = SHIFT basılı mı)
func feed(delta: float, pressed: bool) -> void:
	t += delta
	key_press = move_toward(key_press, 1.0 if pressed else 0.0, delta * 14.0)
	fade = move_toward(fade, 0.0, delta * 3.6)
	note_t = maxf(0.0, note_t - delta)
	desc_a = move_toward(desc_a, 1.0, delta * 5.0)
	sel_y = lerpf(sel_y, _row_y(sel), 1.0 - exp(-16.0 * delta))
	if pressed:
		if not held:
			held = true
			hold_t = 0.0
			consumed = false
		hold_t += delta
		if not consumed and hold_t >= HOLD_T:
			consumed = true
			_activate()
	else:
		if held and not consumed and hold_t < TAP_MAX:
			sel = (sel + 1) % items().size()
			desc_a = 0.0
			moved.emit()
		held = false
		hold_t = 0.0
	queue_redraw()


func _go(scr: String) -> void:
	screen = scr
	sel = 0
	fade = 0.9
	desc_a = 0.0
	sel_y = _row_y(0)


func _activate() -> void:
	activated.emit()
	match screen:
		"main":
			match sel:
				0:
					play.emit()
				1:
					_go("settings")
				2:
					_go("howto")
				3:
					_go("about")
				4:
					get_tree().quit()
		"settings":
			match sel:
				0:
					var v: float = float(settings["volume"]) - 0.25
					settings["volume"] = 1.0 if v < -0.01 else v
				1:
					# dil: TR <-> EN (hemen uygulanır, kayda yazılır)
					settings["lang"] = Loc.next_lang()
					Loc.set_lang(String(settings["lang"]))
				2:
					settings["shake"] = not settings["shake"]
				3:
					settings["fullscreen"] = not settings["fullscreen"]
				4:
					settings["warnings"] = not settings["warnings"]
				5:
					_go("confirm")
				6:
					_go("main")
			if screen == "settings" and sel <= 4:
				settings_changed.emit()
		"howto":
			_go("main")
		"about":
			match sel:
				0:
					OS.shell_open(SITE_URL)
				1:
					OS.shell_open(JAM_URL)
				2:
					_go("main")
		"confirm":
			if sel == 1:
				reset_save.emit()
			_go("settings")


# ---------------------------------------------------------------- yazı & ikon

func _tw(s: String, size: int) -> float:
	return FONT.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


func _txt(p: Vector2, s: String, size: int, col: Color, outline: int = 7, out_a: float = 0.85) -> void:
	if outline > 0:
		draw_string_outline(FONT, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, Color(0, 0, 0, out_a))
	draw_string(FONT, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _icon(kind: String, c: Vector2, col: Color) -> void:
	match kind:
		"play":
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-7.0, -11.0), c + Vector2(11.0, 0.0), c + Vector2(-7.0, 11.0)]), col)
		"settings":
			var knobs: Array[float] = [-6.0, 7.0, -2.0]
			for i in 3:
				var y := c.y - 9.0 + i * 9.0
				draw_line(Vector2(c.x - 12.0, y), Vector2(c.x + 12.0, y), Color(col, 0.45), 2.0)
				draw_circle(Vector2(c.x + knobs[i], y), 3.4, col)
		"info":
			draw_arc(c, 11.0, 0.0, TAU, 28, col, 2.0)
			draw_circle(c + Vector2(0.0, -5.0), 1.7, col)
			draw_line(c + Vector2(0.0, -0.5), c + Vector2(0.0, 6.0), col, 2.4)
		"person":
			draw_arc(c + Vector2(0.0, 10.2), 10.0, PI * 1.12, PI * 1.88, 20, col, 2.4)
			draw_circle(c + Vector2(0.0, -5.0), 4.3, col)
		"globe":
			draw_arc(c, 10.5, 0.0, TAU, 30, col, 2.0)
			draw_line(c + Vector2(-10.4, 0.0), c + Vector2(10.4, 0.0), col, 1.8)
			var mer := PackedVector2Array()
			for k in 25:
				var a := TAU * float(k) / 24.0
				mer.append(c + Vector2(cos(a) * 4.3, sin(a) * 10.4))
			draw_polyline(mer, col, 1.7)
		"trophy":
			draw_polyline(PackedVector2Array([
				c + Vector2(-7.5, -9.0), c + Vector2(7.5, -9.0), c + Vector2(5.4, 1.6),
				c + Vector2(-5.4, 1.6), c + Vector2(-7.5, -9.0)]), col, 2.0)
			draw_arc(c + Vector2(-8.4, -4.8), 3.6, PI * 0.5, PI * 1.5, 12, col, 1.8)
			draw_arc(c + Vector2(8.4, -4.8), 3.6, -PI * 0.5, PI * 0.5, 12, col, 1.8)
			draw_line(c + Vector2(0.0, 1.6), c + Vector2(0.0, 7.6), col, 2.2)
			draw_line(c + Vector2(-5.6, 9.6), c + Vector2(5.6, 9.6), col, 2.2)
		"power":
			draw_arc(c + Vector2(0.0, 2.0), 10.0, -PI * 0.5 + 0.55, PI * 1.5 - 0.55, 26, col, 2.2)
			draw_line(c + Vector2(0.0, -11.0), c + Vector2(0.0, 0.5), col, 2.4)


func _icon_kind(i: int) -> String:
	if screen == "about":
		match i:
			0:
				return "globe"
			1:
				return "trophy"
		return ""
	if screen != "main":
		return ""
	match i:
		0:
			return "play"
		1:
			return "settings"
		2:
			return "info"
		3:
			return "person"
		4:
			return "power"
	return ""


func _chevron(c: Vector2, col: Color) -> void:
	draw_polyline(PackedVector2Array([
		c + Vector2(-3.0, -6.0), c + Vector2(4.0, 0.0), c + Vector2(-3.0, 6.0)]), col, 2.4)


# ---------------------------------------------------------------- çizim

func _draw_logo() -> void:
	if screen != "main":
		return
	var down := key_press > 0.5
	var tex: Texture2D = logo_tex["down" if down else "up"]
	var size := tex.get_size() * (LOGO_WIDTH / tex.get_width())
	var dy := 3.0 if down else sin(t * 1.6) * 2.0
	draw_texture_rect(tex, Rect2((LOGO_CENTER - size * 0.5 + Vector2(0, dy)).round(), size), false)


## Tuşun arkasındaki hafif RGB klavye ışığı
func _draw_key_glow() -> void:
	var soft := FX.soft_texture()
	var hue := fposmod(t * 0.08, 1.0)
	var strength := 0.5 + 0.5 * key_press
	var s := LOGO_WIDTH / 380.0            # ışık logosuyla birlikte küçülür
	for i in 4:
		var c := Color.from_hsv(fposmod(hue + i * 0.25, 1.0), 0.85, 1.0, 0.16 * strength)
		var off := Vector2((i - 1.5) * 105.0 * s, 12.0 * s)
		draw_texture_rect(soft, Rect2(LOGO_CENTER + off - Vector2(120 * s, 90 * s),
				Vector2(240 * s, 180 * s)), false, c)
	var under := Color.from_hsv(hue, 0.6, 1.0, 0.22 * strength)
	draw_texture_rect(soft, Rect2(LOGO_CENTER + Vector2(-200 * s, 40 * s),
			Vector2(400 * s, 44 * s)), false, under)


## Sprite sheet karesini çiz
func _anim(tex: Texture2D, cols: int, frames: int, fw: float, center: Vector2, size: float, fps: float) -> void:
	var k := int(t * fps) % frames
	var src := Rect2(float(k % cols) * fw, float(k / cols) * fw, fw, fw)
	draw_texture_rect_region(tex, Rect2(center - Vector2(size, size) * 0.5, Vector2(size, size)), src)


func _draw_space_bg() -> void:
	# derin uzay (çok yavaş kayar)
	var oy := fposmod(t * 6.0, 2048.0)
	draw_texture(tex_space, Vector2(0, oy - 2048.0))
	draw_texture(tex_space, Vector2(0, oy))
	# yıldızlar (hafif parıldar, yavaşça kayar)
	for s: Vector4 in stars:
		var sy := fposmod(s.y + t * (5.0 + s.z * 4.0), 720.0)
		var a := 0.3 + 0.45 * (0.5 + 0.5 * sin(t * 1.7 + s.w))
		draw_rect(Rect2(Vector2(s.x, sy).round(), Vector2(s.z, s.z)), Color(0.82, 0.9, 1.0, a))
	# Ay (sağ üst, uzakta)
	_anim(tex_moon, 6, 24, 110.0, Vector2(700, 96), 84.0, 2.0)
	# Dünya (sağ alt, büyük, dönen) + atmosfer parıltısı
	var c := Vector2(1000, 940)
	var R := 560.0
	for i in 8:
		draw_circle(c, R + 6.0 + i * 9.0, Color(0.35, 0.65, 1.0, 0.05))
	_anim(tex_earth, 4, 16, 512.0, c, R * 2.0, 1.0)
	draw_arc(c, R + 1.0, 0.0, TAU, 256, Color(0.6, 0.85, 1.0, 0.5), 3.0)
	# okunabilirlik için hafif karartma
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.0, 0.0, 0.03, 0.22))


func _draw_title(title: String, size: int = 50, accent: Color = Color(1.0, 0.86, 0.32, 0.9)) -> void:
	_txt(Vector2(MX, 118.0), title, size, Color(1, 1, 1), 10)
	draw_rect(Rect2(MX + 2.0, 132.0, minf(_tw(title, size), 320.0), 4.0), accent)


func _draw_items() -> void:
	var its := items()
	var ih := _item_h()
	# kayan seçim paneli
	var ph := ih - 12.0
	var pr := Rect2(MX - 18.0, sel_y - ph * 0.5, PANEL_W, ph)
	draw_style_box(panel_box, pr)
	draw_rect(Rect2(pr.position.x, pr.position.y + 7.0, 4.0, pr.size.y - 14.0), Color(1.0, 0.86, 0.32, 0.95))

	for i in its.size():
		var y := _row_y(i)
		var selected := i == sel
		var label: String = its[i]
		var col := Color(1.0, 0.88, 0.35) if selected else Color(0.72, 0.79, 0.9, 0.72)
		var size := 30 if selected else 25
		var xoff := (4.0 + 2.5 * sin(t * 4.0)) if selected else 0.0
		var ic := Vector2(MX + ICON_X + xoff, y)
		var kind := _icon_kind(i)
		if kind != "":
			_icon(kind, ic, col)
		elif selected:
			_chevron(ic, col)
		else:
			draw_circle(ic, 2.0, Color(col, 0.3))
		_txt(Vector2(MX + LABEL_X + xoff, y + size * 0.36), label, size, col, 7)

	# basılı tutma göstergesi (panel tabanında dolar)
	if held and not consumed:
		var fr := clampf(hold_t / HOLD_T, 0.0, 1.0)
		draw_rect(Rect2(pr.position.x + 4.0, pr.end.y - 5.0, (PANEL_W - 8.0) * fr, 3.0),
				Color(1.0, 0.86, 0.32, 0.95))


func _desc_key() -> String:
	if screen != "main":
		return ""
	match sel:
		0:
			return "menu_desc_play"
		1:
			return "menu_desc_settings"
		2:
			return "menu_desc_howto"
		3:
			return "menu_desc_about"
		4:
			return "menu_desc_quit"
	return ""


func _draw_desc() -> void:
	if screen == "main":
		var key := _desc_key()
		if key != "" and desc_a > 0.01:
			var y := _row_y(items().size() - 1) + 64.0
			draw_colored_polygon(PackedVector2Array([
				Vector2(MX + 3.0, y - 16.0), Vector2(MX + 12.0, y - 11.0), Vector2(MX + 3.0, y - 6.0)]),
				Color(1.0, 0.86, 0.32, 0.75 * desc_a))
			_txt(Vector2(MX + 22.0, y), Loc.t(key), 17, Color(0.72, 0.86, 1.0, 0.9 * desc_a), 5, 0.7 * desc_a)
	elif screen == "about":
		var ya := _row_y(items().size() - 1) + 64.0
		_txt(Vector2(MX + 2.0, ya), Loc.t("about_open_hint"), 15, Color(0.62, 0.78, 0.92, 0.8), 4, 0.65)
	# kısa bildirim
	if note_t > 0.0 and note != "":
		var a := minf(1.0, note_t * 1.5)
		var y2 := _row_y(items().size() - 1) + 102.0
		_txt(Vector2(MX + 2.0, y2), note, 18, Color(1.0, 0.85, 0.4, a), 5, 0.8 * a)


func _draw_chips() -> void:
	var kinds := ["star", "coin", "tank"]
	var labels := [Loc.t("stat_best"), Loc.t("stat_coins"), Loc.t("stat_tank")]
	var values := ["%d km" % int(stats["best_km"]), str(int(stats["coins"])), "Lv.%d" % int(stats["tank"])]
	var gap := 8.0
	var total := 0.0
	var widths: Array = []
	for i in labels.size():
		var w := _chip_w(String(labels[i]), String(values[i]))
		widths.append(w)
		total += w
	total += gap * (labels.size() - 1)
	var x := 1206.0 - total
	for i in labels.size():
		var w: float = widths[i]
		_draw_chip(x, 26.0, String(kinds[i]), String(labels[i]), String(values[i]), w)
		x += w + gap


func _chip_w(label: String, value: String) -> float:
	return 10.0 + 17.0 + 6.0 + _tw(label, 15) + 6.0 + _tw(value, 15) + 10.0


func _draw_chip(x: float, y: float, kind: String, label: String, value: String, w: float) -> void:
	draw_style_box(chip_box, Rect2(x, y, w, 30.0))
	_chip_icon(kind, Vector2(x + 17.0, y + 15.0))
	var ty := y + 20.0
	var lx := x + 27.0
	_txt(Vector2(lx, ty), label, 15, Color(0.62, 0.78, 0.92, 0.85), 4)
	_txt(Vector2(lx + _tw(label, 15) + 6.0, ty), value, 15, Color(1, 1, 1, 0.95), 4)


func _chip_icon(kind: String, c: Vector2) -> void:
	match kind:
		"star":
			var pts := PackedVector2Array()
			for i in 10:
				var a := -PI * 0.5 + i * PI / 5.0
				var r := 6.0 if i % 2 == 0 else 2.6
				pts.append(c + Vector2(cos(a), sin(a)) * r)
			draw_colored_polygon(pts, Color(1.0, 0.84, 0.3))
		"coin":
			draw_circle(c, 5.6, Color(0.72, 0.45, 0.05))
			draw_circle(c, 4.4, Color(1.0, 0.78, 0.18))
		"tank":
			draw_rect(Rect2(c + Vector2(-4.5, -6.0), Vector2(9.0, 12.0)), Color(0.55, 0.8, 1.0, 0.9), false, 1.6)
			draw_rect(Rect2(c + Vector2(-3.5, 1.0), Vector2(7.0, 4.0)), Color(0.4, 1.0, 0.6, 0.85))


func _draw_hint() -> void:
	var y := 662.0
	var kw := 76.0
	var kh := 30.0
	var dy := 2.5 * key_press
	draw_style_box(key_shadow, Rect2(MX, y - kh * 0.5 + 4.0, kw, kh))
	draw_style_box(key_box, Rect2(MX, y - kh * 0.5 + dy, kw, kh))
	var ks := "SHIFT"
	_txt(Vector2(MX + (kw - _tw(ks, 15)) * 0.5, y + 5.0 + dy), ks, 15, Color(0.1, 0.12, 0.18), 0)

	var a := 0.7 + 0.3 * sin(t * 3.0)
	var x := MX + kw + 16.0
	_txt(Vector2(x, y + 6.0), Loc.t("hint_tap"), 18, Color(0.78, 0.88, 1.0, a), 5)
	x += _tw(Loc.t("hint_tap"), 18) + 14.0
	draw_circle(Vector2(x + 3.0, y - 1.0), 2.5, Color(0.6, 0.8, 1.0, 0.45))
	x += 18.0
	_txt(Vector2(x, y + 6.0), Loc.t("hint_hold"), 18, Color(0.78, 0.88, 1.0, a), 5)


func _draw_footer() -> void:
	var s := Loc.t("footer")
	_txt(Vector2(1206.0 - _tw(s, 14), 700.0), s, 14, Color(0.85, 0.92, 1.0, 0.42), 4, 0.45)


func _draw() -> void:
	_draw_space_bg()
	match screen:
		"main":
			_draw_key_glow()
			_draw_logo()
			_draw_chips()
			_txt(Vector2(MX + 2.0, 178.0), Loc.t("menu_tagline"), 17, Color(0.62, 0.86, 1.0, 0.9), 5)
			draw_line(Vector2(MX, 208.0), Vector2(MX + PANEL_W - 40.0, 208.0), Color(0.55, 0.8, 1.0, 0.2), 1.0)
		"settings":
			_draw_title(Loc.t("settings_title"))
			_txt(Vector2(MX + 2.0, 164.0), Loc.t("settings_sub"), 15, Color(0.8, 0.86, 0.95, 0.85), 5)
		"howto":
			_draw_title(Loc.t("howto_title"))
			var lines := [
				Loc.t("howto_1"), Loc.t("howto_2"), Loc.t("howto_3"),
				Loc.t("howto_4"), Loc.t("howto_5"), Loc.t("howto_6"),
			]
			for i in lines.size():
				_txt(Vector2(MX + 2.0, 190.0 + i * 36.0), lines[i], 21, Color(0.85, 0.92, 1.0), 6)
		"confirm":
			_draw_title(Loc.t("confirm_title"), 44, Color(1.0, 0.5, 0.4, 0.9))
			_txt(Vector2(MX + 2.0, 172.0), Loc.t("confirm_sub"), 19, Color(0.9, 0.9, 0.9), 6)
		"about":
			_draw_title(Loc.t("about_title"))
			_txt(Vector2(MX + 2.0, 164.0), Loc.t("about_sub"), 15, Color(0.8, 0.86, 0.95, 0.85), 5)
			# künye
			_txt(Vector2(MX + 2.0, 212.0), Loc.t("about_made_by"), 13, Color(0.55, 0.78, 1.0, 0.72), 4, 0.6)
			_txt(Vector2(MX + 2.0, 250.0), Loc.t("about_author"), 30, Color(1, 1, 1), 8)
			_txt(Vector2(MX + 2.0, 281.0), Loc.t("about_studio"), 20, Color(1.0, 0.86, 0.32), 6)
			# kısa tanıtım
			_txt(Vector2(MX + 2.0, 326.0), Loc.t("about_line_1"), 16, Color(0.72, 0.86, 1.0, 0.9), 5)
			_txt(Vector2(MX + 2.0, 350.0), Loc.t("about_line_2"), 16, Color(0.72, 0.86, 1.0, 0.9), 5)
			draw_line(Vector2(MX, 376.0), Vector2(MX + PANEL_W - 40.0, 376.0),
					Color(0.55, 0.8, 1.0, 0.2), 1.0)

	_draw_items()
	_draw_desc()
	_draw_hint()
	_draw_footer()

	if fade > 0.001:
		draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, fade * fade))
