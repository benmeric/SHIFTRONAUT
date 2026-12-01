extends AudioStreamPlayer
## Prosedürel ses: motor gürültüsü + çarpma/patlama sesleri. Ses dosyası gerekmez.
## Jam'de gerçek ses efektleri eklenince bu dosya değiştirilebilir.

const RATE := 22050.0

var target := 0.0     # 0..1 motor sesi hedefi
var level := 0.0
var burst := 0.0
var burst_decay := 3.0
var brown := 0.0
var crackle := 0.0
var phase := 0.0
var coin_t := 1.0
var coin_phase := 0.0
var playback: AudioStreamGeneratorPlayback
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = RATE
	gen.buffer_length = 0.15
	stream = gen
	volume_db = -4.0
	play()
	playback = get_stream_playback() as AudioStreamGeneratorPlayback


func hit() -> void:
	burst = 1.0
	burst_decay = 3.0


func pop() -> void:
	burst = maxf(burst, 0.45)
	burst_decay = 4.0


func coin() -> void:
	coin_t = 0.0


func explode() -> void:
	burst = 1.6
	burst_decay = 1.0


func _process(_delta: float) -> void:
	if playback == null:
		return
	var frames := playback.get_frames_available()
	for i in frames:
		level += (target - level) * 0.0009
		if burst > 0.0:
			burst = maxf(0.0, burst - burst_decay / RATE)
		var w := rng.randf() * 2.0 - 1.0
		brown = (brown + 0.02 * w) / 1.02
		crackle += (w - crackle) * 0.3
		phase += TAU * (46.0 + level * 12.0) / RATE
		if phase > TAU:
			phase -= TAU
		var s := (brown * 3.2 + sin(phase) * 0.12) * level * 0.7
		s += (crackle * 0.45 + brown * 3.0) * burst * 0.8
		if coin_t < 0.18:
			coin_t += 1.0 / RATE
			coin_phase += TAU * (1320.0 if coin_t < 0.06 else 1980.0) / RATE
			s += sin(coin_phase) * 0.22 * (1.0 - coin_t / 0.18)
		s = clampf(s, -1.0, 1.0)
		playback.push_frame(Vector2(s, s))
