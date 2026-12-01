extends AudioStreamPlayer
## "Drift" — oyunun arka plan müziği. Tamamen kodla üretilir, ses dosyası yoktur.
##
## A minör, 68 BPM, dört akorluk kusursuz döngü: Am7 → Fmaj7 → Cmaj7 → G6
##
## Katmanlar:
##   • Pad   : 4 nota x 2 detune üçgen osilatör, yavaş kabarma + alçak geçiren süzgeç
##   • Bas   : temiz sinüs kök + bir oktav altında sub (derinlik)
##   • Arpej : seyrek, kristal tınlı sinüs pluck'ları (sol/sağ ping-pong)
##   • Uzam  : "Music" veriyoluna eklenen motor reverb'ü kuyruğu taşır
##
## Ses bir kez üretilip AudioStreamWAV olarak çalınır: çalma sırasında CPU maliyeti yok.

const RATE := 11025            # düşük örnekleme = yumuşak, lo-fi doku (motor yeniden örnekler)
const BPM := 68.0
const BEAT := 60.0 / BPM
const BAR := BEAT * 4.0
const LOOP_T := BAR * 4.0

# Akorlar: [kök, beşli, üçlü, yedinci] (MIDI)
const CHORDS := [
	[45, 52, 60, 67],          # Am7
	[41, 48, 57, 64],          # Fmaj7
	[48, 55, 64, 71],          # Cmaj7
	[43, 50, 59, 64],          # G6
]
const PANS := [-0.55, 0.45, -0.25, 0.35]     # pad notalarının stereo yeri
const ARP := [0, 2, 1, 3, 2, 1, 3, 0]        # sekizlik nota deseni (akor içi indeks)

const PAD_GAIN := 0.11
const BASS_GAIN := 0.15
const SUB_GAIN := 0.05
const ARP_GAIN := 0.09
const MUSIC_DB := -9.0

var frames := int(round(LOOP_T * RATE))
var _web_wait := false          # tarayıcı ilk kullanıcı girdisine kadar sesi engeller


func _ready() -> void:
	_ensure_bus()
	stream = _render()
	bus = "Music"
	volume_db = MUSIC_DB
	if OS.has_feature("web"):
		# Tarayıcılar kullanıcı etkileşimi olmadan ses başlatmaz: ilk tuşa/ BM tıklamasına kadar bekle.
		_web_wait = true
	else:
		play()


func _input(event: InputEvent) -> void:
	if not _web_wait:
		return
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch:
		_web_wait = false
		play()   # doğrudan girdi olayının içinde çağır: WebAudio bağlamı burada açılır


## Müzik için reverb'lü ayrı bir veriyolu (yoksa oluşturur)
func _ensure_bus() -> void:
	if AudioServer.get_bus_index("Music") != -1:
		return
	var idx := AudioServer.bus_count
	AudioServer.add_bus(idx)
	AudioServer.set_bus_name(idx, "Music")
	AudioServer.set_bus_send(idx, "Master")
	var rv := AudioEffectReverb.new()
	rv.room_size = 0.92
	rv.damping = 0.38
	rv.spread = 1.0
	rv.hipass = 0.15
	rv.predelay_msec = 45.0
	rv.dry = 0.78
	rv.wet = 0.38
	AudioServer.add_bus_effect(idx, rv)


static func _midi(m: float) -> float:
	return 440.0 * pow(2.0, (m - 69.0) / 12.0)


## 0 → atk sırasında yüksel, hold boyunca 1, sonra rel içinde 0'a in (smoothstep)
static func _env(bt: float, atk: float, hold: float, rel: float) -> float:
	if bt < atk:
		var x := bt / atk
		return x * x * (3.0 - 2.0 * x)
	if bt < atk + hold:
		return 1.0
	var y := (bt - atk - hold) / rel
	if y >= 1.0:
		return 0.0
	return 1.0 - y * y * (3.0 - 2.0 * y)


func _render() -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(frames * 4)

	# Pad: 4 nota x 2 osilatör fazı (döngü boyunca sürekli → tık yok)
	var pa0 := 0.0
	var pa1 := 0.0
	var pb0 := 0.0
	var pb1 := 0.0
	var pc0 := 0.0
	var pc1 := 0.0
	var pd0 := 0.0
	var pd1 := 0.0
	var pbas := 0.0
	var psub := 0.0
	var parp := 0.0
	var lp_l := 0.0
	var lp_r := 0.0
	var arp_env := 0.0
	var arp_f := 0.0
	var ag_l := 0.6
	var ag_r := 0.6
	var last_step := -1
	var a := 0.4                  # süzgeç katsayısı (kontrol hızında güncellenir)
	var bar := -1
	var idx := 0

	var f0 := 0.0
	var f1 := 0.0
	var f2 := 0.0
	var f3 := 0.0
	var d0 := 0.0
	var d1 := 0.0
	var d2 := 0.0
	var d3 := 0.0
	var bass_f := 0.0
	var sub_f := 0.0
	var arp_notes: Array[float] = [0.0, 0.0, 0.0, 0.0]

	var g_l: Array[float] = [0.0, 0.0, 0.0, 0.0]
	var g_r: Array[float] = [0.0, 0.0, 0.0, 0.0]
	for i in 4:
		var p := float(PANS[i])
		g_l[i] = sqrt(0.5 * (1.0 - p))
		g_r[i] = sqrt(0.5 * (1.0 + p))

	var eighth := BEAT * 0.5
	for i in frames:
		var t := float(i) / RATE
		var bi := mini(int(t / BAR), 3)
		if bi != bar:
			bar = bi
			var ch: Array = CHORDS[bi]
			var h0 := _midi(float(ch[0]))
			var h1 := _midi(float(ch[1]))
			var h2 := _midi(float(ch[2]))
			var h3 := _midi(float(ch[3]))
			f0 = h0 * 0.9948 / RATE
			d0 = h0 * 1.0052 / RATE
			f1 = h1 * 0.9948 / RATE
			d1 = h1 * 1.0052 / RATE
			f2 = h2 * 0.9948 / RATE
			d2 = h2 * 1.0052 / RATE
			f3 = h3 * 0.9948 / RATE
			d3 = h3 * 1.0052 / RATE
			bass_f = h0 / RATE
			sub_f = h0 * 0.5 / RATE
			for k in 4:
				arp_notes[k] = _midi(float(ch[k]) + 12.0) / RATE
		var bt := t - float(bar) * BAR

		# ---------------------------------------------------------- pad
		var pe := _env(bt, 1.0, 1.15, BAR - 2.15)
		pa0 += f0
		if pa0 >= 1.0:
			pa0 -= 1.0
		pa1 += d0
		if pa1 >= 1.0:
			pa1 -= 1.0
		var s0 := (absf(pa0 - 0.5) * 4.0 - 1.0) + (absf(pa1 - 0.5) * 4.0 - 1.0)
		pb0 += f1
		if pb0 >= 1.0:
			pb0 -= 1.0
		pb1 += d1
		if pb1 >= 1.0:
			pb1 -= 1.0
		var s1 := (absf(pb0 - 0.5) * 4.0 - 1.0) + (absf(pb1 - 0.5) * 4.0 - 1.0)
		pc0 += f2
		if pc0 >= 1.0:
			pc0 -= 1.0
		pc1 += d2
		if pc1 >= 1.0:
			pc1 -= 1.0
		var s2 := (absf(pc0 - 0.5) * 4.0 - 1.0) + (absf(pc1 - 0.5) * 4.0 - 1.0)
		pd0 += f3
		if pd0 >= 1.0:
			pd0 -= 1.0
		pd1 += d3
		if pd1 >= 1.0:
			pd1 -= 1.0
		var s3 := (absf(pd0 - 0.5) * 4.0 - 1.0) + (absf(pd1 - 0.5) * 4.0 - 1.0)

		var pl := (s0 * g_l[0] + s1 * g_l[1] + s2 * g_l[2] + s3 * g_l[3]) * PAD_GAIN * pe
		var pr := (s0 * g_r[0] + s1 * g_r[1] + s2 * g_r[2] + s3 * g_r[3]) * PAD_GAIN * pe

		# yavaşça açılıp kapanan alçak geçiren (pad'e hareket verir)
		if i % 128 == 0:
			var fc := 900.0 + 600.0 * (0.5 + 0.5 * sin(TAU * t / 9.0))
			a = 1.0 - exp(-TAU * fc / RATE)
		lp_l += (pl - lp_l) * a
		lp_r += (pr - lp_r) * a

		# ---------------------------------------------------------- bas + sub
		var be := _env(bt, 0.12, 1.5, BAR - 1.62)
		pbas += bass_f
		if pbas >= 1.0:
			pbas -= 1.0
		psub += sub_f
		if psub >= 1.0:
			psub -= 1.0
		var bass := (sin(pbas * TAU) * BASS_GAIN + sin(psub * TAU) * SUB_GAIN) * be

		# ---------------------------------------------------------- arpej
		# ilk barda susar: döngü her başladığında nefes alma boşluğu bırakır
		var arp := 0.0
		if bar >= 1:
			var step := mini(int(bt / eighth), 7)
			if step != last_step:
				last_step = step
				parp = 0.0
				arp_env = 1.0
				arp_f = arp_notes[ARP[step]]
				var pn := -0.35 if (step % 2) == 0 else 0.35
				ag_l = sqrt(0.5 * (1.0 - pn))
				ag_r = sqrt(0.5 * (1.0 + pn))
			parp += arp_f
			if parp >= 1.0:
				parp -= 1.0
			arp_env *= 0.99982
			arp = sin(parp * TAU) * arp_env * arp_env * ARP_GAIN

		# ---------------------------------------------------------- karışım
		var mw := 1.0
		if bt < 0.012:
			mw = bt * 83.3           # döngü dikişi: sıfırdan başla
		elif bt > BAR - 0.08:
			mw = (BAR - bt) * 12.5   # ve sıfıra in
		var l := clampf((lp_l + bass + arp * ag_l) * mw * 0.85, -1.0, 1.0)
		var r := clampf((lp_r + bass + arp * ag_r) * mw * 0.85, -1.0, 1.0)
		data.encode_s16(idx, int(l * 32000.0))
		data.encode_s16(idx + 2, int(r * 32000.0))
		idx += 4

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = true
	wav.data = data
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = frames
	return wav
