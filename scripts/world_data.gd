extends RefCounted
## Oyunun tüm "harita" verisi: bölgeler, gezegenler, uzay renkleri.
## İrtifa birimi piksel (dünya koordinatı). Ekranda km olarak gösterilir.

const SPACE_ALT := 2200.0     # Bu irtifadan sonra uzaydayız (yerçekimi biter, tehlikeler başlar)
const KM_PER_PX := 0.1        # HUD'da gösterilen km çarpanı

# Yakıt & coin ekonomisi
const FUEL_BASE := 14.0       # seviye 0 yakıt deposu (saniye itiş)
const FUEL_PER_LEVEL := 4.0   # her depo seviyesi +sn
const FUEL_MAX_LEVEL := 15
const COIN_FUEL := 0.35       # her coin anında +sn yakıt
const LEVEL_COST_BASE := 25   # ilk seviye için gereken coin
const LEVEL_COST_STEP := 15   # her seviyede maliyet artışı


## Toplam coin -> [depo seviyesi, sonraki seviyeye kalan coin, sonraki seviyenin toplam maliyeti]
static func fuel_level(total_coins: int) -> Array:
	var lvl := 0
	var left := total_coins
	var need := LEVEL_COST_BASE
	while left >= need and lvl < FUEL_MAX_LEVEL:
		left -= need
		lvl += 1
		need += LEVEL_COST_STEP
	return [lvl, need - left, need]

# junk = uzay çöpü oranı (geri kalanı meteor), belt = asteroit kuşağı (daha sık tehlike)
const ZONES := [
	{"alt": 0.0, "name": "Dünya", "sub": "", "junk": 0.0},
	{"alt": 700.0, "name": "Atmosfer", "sub": "Bas: yüksel   •   Bırak: yerçekimi seni geri çeker", "junk": 0.0},
	{"alt": 2200.0, "name": "Alçak Dünya Yörüngesi", "sub": "Uzaydasın! Bırak = dur, bas = ilerle. Uzay çöplerine dikkat!", "junk": 0.75},
	{"alt": 5000.0, "name": "Ay", "sub": "Dünya'nın tek doğal uydusu", "junk": 0.4},
	{"alt": 10500.0, "name": "Mars", "sub": "Kızıl gezegen", "junk": 0.25},
	{"alt": 18000.0, "name": "Asteroit Kuşağı", "sub": "Kaya yağmuru! Zamanlamanı iyi ayarla", "junk": 0.05, "belt": true},
	{"alt": 26500.0, "name": "Jüpiter", "sub": "Güneş sisteminin devi ve uyduları", "junk": 0.15},
	{"alt": 46000.0, "name": "Satürn", "sub": "Halkaların efendisi", "junk": 0.15},
	{"alt": 65500.0, "name": "Uranüs", "sub": "Yan yatmış buz devi", "junk": 0.1},
	{"alt": 74500.0, "name": "Neptün", "sub": "Rüzgârların en hızlı estiği yer", "junk": 0.1},
	{"alt": 83500.0, "name": "Plüton ve Kuiper Kuşağı", "sub": "Güneş sisteminin buzlu sınırı", "junk": 0.1},
	{"alt": 92000.0, "name": "Yıldızlararası Uzay", "sub": "Artık bilinmeyene doğru...", "junk": 0.1},
]

# Gerçek sırayla gök cisimleri (asset/planets: tools/render_planets.py ile gerçek dokulardan render edildi)
# alt = ekran ortasına geldiği irtifa, scale = boyut, label = geçerken çıkan kısa yazı
const PLANETS := [
	{"alt": 6500.0, "x": 1010.0, "tex": "moon", "scale": 1.0, "label": ""},
	{"alt": 12000.0, "x": 260.0, "tex": "mars", "scale": 1.0, "label": ""},
	{"alt": 15500.0, "x": 990.0, "tex": "phobos", "scale": 1.0, "label": "Phobos — Mars'ın uydusu"},
	{"alt": 20000.0, "x": 290.0, "tex": "ceres", "scale": 1.0, "label": "Ceres — cüce gezegen"},
	{"alt": 23500.0, "x": 1000.0, "tex": "vesta", "scale": 1.0, "label": "Vesta — dev asteroit"},
	{"alt": 28500.0, "x": 1000.0, "tex": "jupiter", "scale": 1.0, "label": ""},
	{"alt": 32500.0, "x": 280.0, "tex": "io", "scale": 1.0, "label": "Io — volkanik uydu"},
	{"alt": 36000.0, "x": 1010.0, "tex": "europa", "scale": 1.0, "label": "Europa — buzun altında okyanus"},
	{"alt": 39500.0, "x": 270.0, "tex": "ganymede", "scale": 1.0, "label": "Ganymede — en büyük uydu"},
	{"alt": 43000.0, "x": 1000.0, "tex": "callisto", "scale": 1.0, "label": "Callisto — kraterli uydu"},
	{"alt": 48000.0, "x": 320.0, "tex": "saturn", "scale": 1.0, "label": ""},
	{"alt": 52000.0, "x": 1010.0, "tex": "enceladus", "scale": 1.0, "label": "Enceladus — buz gayzerleri"},
	{"alt": 55500.0, "x": 280.0, "tex": "rhea", "scale": 1.0, "label": "Rhea — Satürn'ün uydusu"},
	{"alt": 59000.0, "x": 1000.0, "tex": "titan", "scale": 1.0, "label": "Titan — kalın atmosferli uydu"},
	{"alt": 62500.0, "x": 270.0, "tex": "iapetus", "scale": 1.0, "label": "Iapetus — iki renkli uydu"},
	{"alt": 67500.0, "x": 1000.0, "tex": "uranus", "scale": 0.8, "label": ""},
	{"alt": 71500.0, "x": 280.0, "tex": "miranda", "scale": 1.0, "label": "Miranda — Uranüs'ün uydusu"},
	{"alt": 76500.0, "x": 1000.0, "tex": "neptune", "scale": 1.0, "label": ""},
	{"alt": 80500.0, "x": 280.0, "tex": "triton", "scale": 1.0, "label": "Triton — Neptün'ün uydusu"},
	{"alt": 85500.0, "x": 1010.0, "tex": "pluto", "scale": 1.0, "label": ""},
	{"alt": 89000.0, "x": 290.0, "tex": "charon", "scale": 1.0, "label": "Charon — Plüton'un uydusu"},
]

# Dönme animasyonu sprite sheet bilgisi (render_planets.py çıktısı)
const SHEETS := {
	"moon": {"cols": 6, "frames": 24, "fw": 110, "fh": 110},
	"mars": {"cols": 6, "frames": 24, "fw": 140, "fh": 140},
	"jupiter": {"cols": 6, "frames": 24, "fw": 300, "fh": 300},
	"saturn": {"cols": 6, "frames": 24, "fw": 440, "fh": 192},
	"uranus": {"cols": 6, "frames": 24, "fw": 286, "fh": 306},
	"neptune": {"cols": 6, "frames": 24, "fw": 150, "fh": 150},
	"pluto": {"cols": 6, "frames": 24, "fw": 60, "fh": 60},
	"earth": {"cols": 4, "frames": 16, "fw": 512, "fh": 512},
	"phobos": {"cols": 6, "frames": 24, "fw": 50, "fh": 50},
	"ceres": {"cols": 6, "frames": 24, "fw": 70, "fh": 70},
	"vesta": {"cols": 6, "frames": 24, "fw": 60, "fh": 60},
	"io": {"cols": 6, "frames": 24, "fw": 90, "fh": 90},
	"europa": {"cols": 6, "frames": 24, "fw": 85, "fh": 85},
	"ganymede": {"cols": 6, "frames": 24, "fw": 110, "fh": 110},
	"callisto": {"cols": 6, "frames": 24, "fw": 100, "fh": 100},
	"enceladus": {"cols": 6, "frames": 24, "fw": 60, "fh": 60},
	"rhea": {"cols": 6, "frames": 24, "fw": 75, "fh": 75},
	"titan": {"cols": 6, "frames": 24, "fw": 110, "fh": 110},
	"iapetus": {"cols": 6, "frames": 24, "fw": 75, "fh": 75},
	"miranda": {"cols": 6, "frames": 24, "fw": 55, "fh": 55},
	"triton": {"cols": 6, "frames": 24, "fw": 85, "fh": 85},
	"charon": {"cols": 6, "frames": 24, "fw": 55, "fh": 55},
}
const PLANET_FPS := 3.0   # dönme hızı (kare/sn)

# Uzayın rengi irtifaya göre değişir
const SPACE_TINTS := [
	[2200.0, Color(0.04, 0.05, 0.16)],
	[10500.0, Color(0.12, 0.04, 0.08)],
	[18000.0, Color(0.09, 0.06, 0.05)],
	[26500.0, Color(0.12, 0.07, 0.04)],
	[46000.0, Color(0.10, 0.08, 0.05)],
	[65500.0, Color(0.03, 0.09, 0.12)],
	[74500.0, Color(0.02, 0.05, 0.18)],
	[83500.0, Color(0.06, 0.05, 0.10)],
	[92000.0, Color(0.10, 0.03, 0.15)],
]
