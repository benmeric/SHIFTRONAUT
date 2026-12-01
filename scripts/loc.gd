extends RefCounted
## Basit yerelleştirme (TR / EN).
## Varsayılan dil İNGİLİZCE'dir; ayarlardan değiştirilir ve kayda yazılır.
##
## Kullanım:
##   Loc.t("menu_play")            -> düz metin
##   Loc.f("hud_alt", [km])        -> biçimli metin ("ALTITUDE  12 km")

const DEFAULT_LANG := "en"
const LANGS := ["en", "tr"]

static var lang: String = "en"


static func set_lang(code: String) -> void:
	lang = code if LANGS.has(code) else DEFAULT_LANG


static func is_default() -> bool:
	return lang == DEFAULT_LANG


static func next_lang() -> String:
	return "tr" if lang == "en" else "en"


static func t(key: String) -> String:
	var table: Dictionary = STRINGS.get(lang, STRINGS[DEFAULT_LANG])
	if table.has(key):
		return String(table[key])
	return String(STRINGS[DEFAULT_LANG].get(key, key))


static func f(key: String, args: Array = []) -> String:
	var s := t(key)
	if args.is_empty():
		return s
	return s % args


static func onoff(v: bool) -> String:
	return t("on") if v else t("off")


## Ayar ekranında gösterilecek dil adı (o dilin kendi adıyla)
static func lang_label(code: String = "") -> String:
	var c := code if code != "" else lang
	return t("lang_name_en") if c == "en" else t("lang_name_tr")


# ---------------------------------------------------------------- bölgeler

static func zone_name(index: int) -> String:
	return _from_table(ZONE_NAMES, index)


static func zone_sub(index: int) -> String:
	return _from_table(ZONE_SUBS, index)


static func _from_table(table: Dictionary, index: int) -> String:
	var list: Array = table.get(lang, table[DEFAULT_LANG])
	if index < 0 or index >= list.size():
		return ""
	return String(list[index])


## Gezegen/uydu etiketi (world_data'daki "label" alanının yerini alır)
static func planet_label(tex: String) -> String:
	var table: Dictionary = PLANET_LABELS.get(lang, PLANET_LABELS[DEFAULT_LANG])
	return String(table.get(tex, ""))


# ---------------------------------------------------------------- metinler

const STRINGS := {
	"en": {
		# menü
		"menu_play": "PLAY",
		"menu_settings": "SETTINGS",
		"menu_howto": "HOW TO PLAY",
		"menu_about": "ABOUT",
		"menu_quit": "QUIT",
		"menu_tagline": "One-Key Rocket  •  GAME OFF 2026: SHIFT",
		"menu_desc_play": "Launch the rocket. One key, one chance.",
		"menu_desc_settings": "Sound, language, screen and saved progress",
		"menu_desc_howto": "How the SHIFT key works, in six lines",
		"menu_desc_about": "Who made this, and why",
		"menu_desc_quit": "Leave the launch pad",
		"menu_reset_done": "Save reset",
		"stat_best": "BEST",
		"stat_coins": "COINS",
		"stat_tank": "TANK",
		"footer": "RMR STUDIO  •  v1.0  •  GAME OFF 2026",
		# ayarlar
		"settings_title": "SETTINGS",
		"settings_sub": "Changes are saved automatically  •  F11 toggles fullscreen",
		"set_volume": "VOLUME: %d%%",
		"set_lang": "LANGUAGE: %s",
		"set_shake": "SCREEN SHAKE: %s",
		"set_fullscreen": "FULLSCREEN: %s",
		"set_warnings": "WARNING ARROWS: %s",
		"set_reset": "RESET SAVE",
		"back": "BACK",
		"on": "ON",
		"off": "OFF",
		"lang_name_en": "ENGLISH",
		"lang_name_tr": "TURKISH",
		# nasıl oynanır
		"howto_title": "HOW TO PLAY",
		"howto_1": "The whole game is played with a single key: SHIFT",
		"howto_2": "In the atmosphere: press = climb, release = gravity pulls you down",
		"howto_3": "In space: press = accelerate, release = slow down and stop",
		"howto_4": "Dodge meteors, space junk and the airplane",
		"howto_5": "Collect coins: they give fuel, stack them: your tank grows",
		"howto_6": "Run out of fuel or get hit 3 times and the run is over",
		"hint_tap": "TAP: NEXT",
		"hint_hold": "HOLD: SELECT",
		"fs_on": "FULLSCREEN ON  •  F11 to toggle",
		"fs_off": "FULLSCREEN OFF  •  F11 to toggle",
		# hakkında
		"about_title": "ABOUT",
		"about_sub": "A one-key rocket game for Game Off 2026 — theme: SHIFT",
		"about_made_by": "MADE BY",
		"about_author": "Meriç Yüzaklı",
		"about_studio": "RMR Studio",
		"about_line_1": "Hold SHIFT to climb, release to fall. That's the whole game.",
		"about_line_2": "Solo build — from the launch pad to interstellar space.",
		"about_link_site": "RUMER.TR",
		"about_link_jam": "GAME OFF 2026",
		"about_open_hint": "Hold SHIFT to open in your browser",
		# onay
		"confirm_title": "Delete all progress?",
		"confirm_sub": "(best score, coins and fuel tank level)",
		"no": "NO",
		"yes_delete": "YES, DELETE",
		# oyun içi
		"banner_mission": "MISSION: THE STARS",
		"banner_mission_sub": "The astronaut is boarding...   (SHIFT: skip)",
		"prompt_launch": "HOLD SHIFT  -  IGNITE THE ENGINE",
		"toast_stage1": "Side boosters separated!",
		"toast_stage2": "Main stage separated! Capsule away",
		"over_destroyed": "ROCKET DESTROYED!",
		"over_fuel": "OUT OF FUEL!",
		"over_fuel_up": "FUEL TANK UPGRADED! Lv.%d  •  +%d coins",
		"extra": "+%d coins  (Total %d)   •   ",
		"fuel_level": "Fuel tank Lv.%d (%d s)",
		"fuel_next": "  •  %d coins to next level",
		# HUD
		"hud_alt": "ALTITUDE  %d km",
		"hud_zone": "Zone: %s",
		"hud_next": "Next: %s  (%d km)",
		"hud_coins": "%d  (Total %d)",
		"hud_tape": "ALTITUDE (km)",
		"hud_record": "BEST",
		"gameover_new_record": "   •   NEW RECORD!",
		"gameover_record": "   •   Best: %d km",
		"gameover_sub": "Altitude reached: %d km%s",
		"gameover_hint": "Tap SHIFT: try again     •     hold: main menu",
	},
	"tr": {
		# menü
		"menu_play": "OYNA",
		"menu_settings": "AYARLAR",
		"menu_howto": "NASIL OYNANIR",
		"menu_about": "HAKKINDA",
		"menu_quit": "ÇIKIŞ",
		"menu_tagline": "Tek Tuş Roket  •  GAME OFF 2026: SHIFT",
		"menu_desc_play": "Roketi fırlat. Tek tuş, tek şans.",
		"menu_desc_settings": "Ses, dil, ekran ve kayıtlı ilerleme",
		"menu_desc_howto": "SHIFT tuşunun nasıl çalıştığı, altı satırda",
		"menu_desc_about": "Bunu kim yaptı, neden yaptı",
		"menu_desc_quit": "Fırlatma rampasından ayrıl",
		"menu_reset_done": "Kayıt sıfırlandı",
		"stat_best": "REKOR",
		"stat_coins": "COIN",
		"stat_tank": "DEPO",
		"footer": "RMR STUDIO  •  v1.0  •  GAME OFF 2026",
		# ayarlar
		"settings_title": "AYARLAR",
		"settings_sub": "Değişiklikler otomatik kaydedilir  •  F11: tam ekran",
		"set_volume": "SES: %d%%",
		"set_lang": "DİL: %s",
		"set_shake": "EKRAN SARSINTISI: %s",
		"set_fullscreen": "TAM EKRAN: %s",
		"set_warnings": "UYARI OKLARI: %s",
		"set_reset": "KAYDI SIFIRLA",
		"back": "GERİ",
		"on": "AÇIK",
		"off": "KAPALI",
		"lang_name_en": "İNGİLİZCE",
		"lang_name_tr": "TÜRKÇE",
		# nasıl oynanır
		"howto_title": "NASIL OYNANIR",
		"howto_1": "Oyunun tamamı tek tuşla oynanır: SHIFT",
		"howto_2": "Atmosferde: bas = yüksel, bırak = yerçekimi seni çeker",
		"howto_3": "Uzayda: bas = ilerle, bırak = yavaşla ve dur",
		"howto_4": "Meteorlardan, uzay çöplerinden ve uçaktan kaç",
		"howto_5": "Coin topla: yakıt kazanırsın, biriktir: yakıt deposu büyür",
		"howto_6": "Yakıt biterse ya da 3 kez çarparsan oyun biter",
		"hint_tap": "DOKUN: SONRAKİ",
		"hint_hold": "BASILI TUT: SEÇ",
		"fs_on": "TAM EKRAN AÇIK  •  Kapatmak için F11",
		"fs_off": "TAM EKRAN KAPALI  •  Açmak için F11",
		# hakkında
		"about_title": "HAKKINDA",
		"about_sub": "Game Off 2026 için tek tuşlu roket oyunu — tema: SHIFT",
		"about_made_by": "YAPAN",
		"about_author": "Meriç Yüzaklı",
		"about_studio": "RMR Studio",
		"about_line_1": "Yükselmek için SHIFT'e bas, düşmek için bırak. Oyunun tamamı bu.",
		"about_line_2": "Tek başıma yaptım — rampadan yıldızlararası uzaya.",
		"about_link_site": "RUMER.TR",
		"about_link_jam": "GAME OFF 2026",
		"about_open_hint": "Açmak için SHIFT'i basılı tut",
		# onay
		"confirm_title": "Tüm kayıt silinsin mi?",
		"confirm_sub": "(rekor, coinler ve yakıt deposu seviyesi)",
		"no": "HAYIR",
		"yes_delete": "EVET, SİL",
		# oyun içi
		"banner_mission": "GÖREV: YILDIZLAR",
		"banner_mission_sub": "Astronot rokete biniyor...   (SHIFT: atla)",
		"prompt_launch": "SHIFT'e BASILI TUT  -  MOTORU ATEŞLE",
		"toast_stage1": "Yan roketler ayrıldı!",
		"toast_stage2": "Ana kademe ayrıldı! Kapsül yolda",
		"over_destroyed": "ROKET PARÇALANDI!",
		"over_fuel": "YAKIT BİTTİ!",
		"over_fuel_up": "YAKIT DEPOSU YÜKSELDİ! Sv.%d  •  +%d coin",
		"extra": "+%d coin  (Toplam %d)   •   ",
		"fuel_level": "Yakıt deposu Sv.%d (%d sn)",
		"fuel_next": "  •  Sonraki seviyeye %d coin",
		# HUD
		"hud_alt": "İRTİFA  %d km",
		"hud_zone": "Bölge: %s",
		"hud_next": "Sıradaki: %s  (%d km)",
		"hud_coins": "%d  (Toplam %d)",
		"hud_tape": "İRTİFA (km)",
		"hud_record": "REKOR",
		"gameover_new_record": "   •   YENİ REKOR!",
		"gameover_record": "   •   Rekor: %d km",
		"gameover_sub": "Ulaşılan irtifa: %d km%s",
		"gameover_hint": "SHIFT'e dokun: tekrar dene     •     basılı tut: ana menü",
	},
}

# Bölgeler: world_data.ZONES ile aynı sırada
const ZONE_NAMES := {
	"en": [
		"Earth", "Atmosphere", "Low Earth Orbit", "The Moon", "Mars", "Asteroid Belt",
		"Jupiter", "Saturn", "Uranus", "Neptune", "Pluto and the Kuiper Belt", "Interstellar Space",
	],
	"tr": [
		"Dünya", "Atmosfer", "Alçak Dünya Yörüngesi", "Ay", "Mars", "Asteroit Kuşağı",
		"Jüpiter", "Satürn", "Uranüs", "Neptün", "Plüton ve Kuiper Kuşağı", "Yıldızlararası Uzay",
	],
}

const ZONE_SUBS := {
	"en": [
		"",
		"Press: climb   •   Release: gravity pulls you back",
		"You're in space! Release = stop, press = go. Watch the space junk!",
		"Earth's only natural satellite",
		"The Red Planet",
		"Rock shower! Time your shifts well",
		"The giant of the solar system and its moons",
		"Lord of the rings",
		"The ice giant that lies on its side",
		"Where the winds blow the fastest",
		"The icy edge of the solar system",
		"Into the unknown from here...",
	],
	"tr": [
		"",
		"Bas: yüksel   •   Bırak: yerçekimi seni geri çeker",
		"Uzaydasın! Bırak = dur, bas = ilerle. Uzay çöplerine dikkat!",
		"Dünya'nın tek doğal uydusu",
		"Kızıl gezegen",
		"Kaya yağmuru! Zamanlamanı iyi ayarla",
		"Güneş sisteminin devi ve uyduları",
		"Halkaların efendisi",
		"Yan yatmış buz devi",
		"Rüzgârların en hızlı estiği yer",
		"Güneş sisteminin buzlu sınırı",
		"Artık bilinmeyene doğru...",
	],
}

# Gezegen/uydudan geçerken çıkan kısa yazı (world_data.PLANETS "tex" -> etiket)
const PLANET_LABELS := {
	"en": {
		"phobos": "Phobos — moon of Mars",
		"ceres": "Ceres — dwarf planet",
		"vesta": "Vesta — giant asteroid",
		"io": "Io — volcanic moon",
		"europa": "Europa — ocean under the ice",
		"ganymede": "Ganymede — the largest moon",
		"callisto": "Callisto — cratered moon",
		"enceladus": "Enceladus — ice geysers",
		"rhea": "Rhea — moon of Saturn",
		"titan": "Titan — moon with a thick atmosphere",
		"iapetus": "Iapetus — the two-toned moon",
		"miranda": "Miranda — moon of Uranus",
		"triton": "Triton — moon of Neptune",
		"charon": "Charon — moon of Pluto",
	},
	"tr": {
		"phobos": "Phobos — Mars'ın uydusu",
		"ceres": "Ceres — cüce gezegen",
		"vesta": "Vesta — dev asteroit",
		"io": "Io — volkanik uydu",
		"europa": "Europa — buzun altında okyanus",
		"ganymede": "Ganymede — en büyük uydu",
		"callisto": "Callisto — kraterli uydu",
		"enceladus": "Enceladus — buz gayzerleri",
		"rhea": "Rhea — Satürn'ün uydusu",
		"titan": "Titan — kalın atmosferli uydu",
		"iapetus": "Iapetus — iki renkli uydu",
		"miranda": "Miranda — Uranüs'ün uydusu",
		"triton": "Triton — Neptün'ün uydusu",
		"charon": "Charon — Plüton'un uydusu",
	},
}
