# SHIFTRONAUT — GitHub Game Off 2026 (tema: SHIFT)

*Tek Tuş Roket*

Bir astronot, bir roket, tek bir tuş. **SHIFT** ile gaz ver, bırakınca gaz kes. Meteorlara ve uzay çöplerine çarpmadan olabildiğince yükseğe çık.

- Motor: **Godot 4.5** (GL Compatibility, web export'a uygun)
- Çözünürlük: 1280×720
- Asset yok: tüm grafikler koddan çizilir (`_draw()`), sesler prosedürel üretilir

## Oynanış

| Aşama | Ne oluyor |
|---|---|
| Intro | Astronot hangardan çıkar, kuleye yürür, asansörle rokete biner (SHIFT ile atlanabilir) |
| Kalkış | SHIFT basılı = motor çalışır. Atmosferde bırakınca yerçekimi geri çeker (sert iniş = hasar) |
| Uzay (2200 px / 220 km sonrası) | Bas = ilerle, bırak = yavaşlayıp dur. Tehlikeler sağdan/soldan geçer |
| Hasar | 3 can. Çarpınca kısa süre dokunulmazlık, roket duman çıkarır |
| Oyun sonu | SHIFT ile tekrar dene, rekor `user://best.dat` dosyasına kaydedilir |

Bazı tehlikeler **"gazı hiç bırakmazsan olacağın yere"**, bazıları **"durursan olacağın yere"** nişan alır. Bu yüzden ne sürekli basmak ne de durmak işe yarar, zamanlama gerekir. Ekran kenarındaki turuncu oklar gelen tehlikeyi gösterir.

### Bölgeler (arka plan sürekli değişir)
Dünya → Atmosfer → Alçak Dünya Yörüngesi (uzay çöpü, uydular) → Ay Yolu → Mars → Asteroit Kuşağı (sık kaya) → Jüpiter → Satürn → Neptün → Samanyolu Kıyısı → sonsuz rastgele gezegenler

## Dosya yapısı

```
scenes/Main.tscn            Tek sahne: Background / World / Camera / HUD
scripts/game.gd             Durum makinesi, tehlike üretimi, çarpışma, kamera, kayıt
scripts/rocket.gd           Roket fiziği + çizimi + egzoz/duman parçacıkları
scripts/astronaut.gd        Yürüyen astronot çizimi
scripts/earth.gd            Zemin, dağlar, hangar, rampa, kule, asansör, bulutlar
scripts/space_background.gd Gökyüzü rengi, yıldızlar, Samanyolu, bulutsu, gezegenler, Dünya küresi
scripts/hazard.gd           Meteor / uzay çöpü / uydu
scripts/hud.gd              İrtifa, kalpler, uyarı okları, başlıklar, oyun sonu
scripts/menu.gd             Ana menü + ayarlar + hakkında (kayan panel, rozetler, geçiş animasyonu)
scripts/engine_audio.gd     Prosedürel motor ve patlama sesi
scripts/music.gd            Kodla üretilen arka plan müziği ("Drift", Am, 68 BPM, döngü)
scripts/world_data.gd       Bölgeler, gezegenler, uzay renkleri (denge ayarları buradan)
scripts/loc.gd              Yerelleştirme: TR/EN metin tabloları (varsayılan: İngilizce)
scripts/fx.gd               Parçacık yardımcıları
tests/                      Headless test botları (aşağıya bak)
```

## Ayar noktaları
- Roket hissi: `rocket.gd` → `THRUST_ACC`, `GRAVITY`, `SPACE_DAMP`, `SPACE_MAX_UP`
- Zorluk: `game.gd` → `_spawn_hazards` (aralık), `_spawn_one` (hız, boyut, nişan oranları)
- Harita: `world_data.gd` → `ZONES`, `PLANETS`, `SPACE_TINTS`
- Dil: `loc.gd` → `STRINGS`, `ZONE_NAMES`, `ZONE_SUBS`, `PLANET_LABELS`
- Müzik: `music.gd` → `BPM`, `CHORDS`, `PAD_GAIN` / `BASS_GAIN` / `ARP_GAIN`, `MUSIC_DB`
- Hakkında bağlantıları: `menu.gd` → `SITE_URL`, `JAM_URL`

## Müzik
Arka plan müziği de tamamen kodla üretilir (`music.gd`), ses dosyası yoktur.
A minör, 68 BPM, dört akorluk döngü: **Am7 → Fmaj7 → Cmaj7 → G6** (14.1 sn).

- **Pad**: nota başına iki detune üçgen osilatör + yavaşça açılıp kapanan alçak geçiren
- **Bas**: temiz sinüs kök ve bir oktav altında sub → derinlik
- **Arpej**: sekizlik kristal pluck'lar, sol/sağ ping-pong; ilk barda susar (nefes)
- **Uzam**: ses "Music" veriyolunda çalar; oraya eklenen `AudioEffectReverb` mekânı verir

Ses bir kez üretilip `AudioStreamWAV` olarak döndürülür, çalma sırasında CPU maliyeti yoktur.
Ses seviyesi ayarlardaki SES kaydırıcısına bağlıdır (Master üzerinden).

## Dil (TR / EN)
Oyun **varsayılan olarak İngilizce** açılır. AYARLAR → `DİL / LANGUAGE` satırında SHIFT'e
basılı tutarak Türkçe ↔ İngilizce geçiş yapılır; seçim `user://save.cfg` içine yazılır.
Menü, HUD, bölge/gezegen adları ve oyun sonu yazıları anında çevrilir.

## Tam ekran
Oyun **varsayılan olarak tam ekran** açılır: `project.godot` → `window/size/mode=3` ve
`menu.gd` → `settings["fullscreen"] = true`. Oyunun her yerinde **F11** açıp kapatır;
AYARLAR → `TAM EKRAN / FULLSCREEN` satırı aynı işi yapar. Seçim `user://save.cfg` içine
yazılır ve değişiklikte kısa bir bildirim gösterilir.

> Godot editöründe **Embedded Game Window** açıksa editör içindeki oyun görünümü tam ekrana
> geçemez. F5 ile oyunu ayrı pencerede açın ya da dışa aktarılmış sürümü çalıştırın.

## Hakkında (ABOUT / HAKKINDA)
Ana menüdeki **ABOUT** satırı künye ekranını açar: oyunu yapan **Meriç Yüzaklı / RMR Studio**,
jam (**Game Off 2026**, tema: SHIFT) ve kısa oyun tanımı yer alır. Ekrandaki iki satır
SHIFT'e basılı tutularak tarayıcıda açılır:

- `RUMER.TR` → https://rumer.tr/
- `GAME OFF 2026` → https://itch.io/jam/game-off-2026

Metinler `loc.gd` içindeki `about_*` anahtarlarında; adresler `menu.gd` başındaki
`SITE_URL` / `JAM_URL` sabitlerinde durur. Web (HTML5) sürümünde de aynı satırlar çalışır.

## Testler
```
godot --headless --fixed-fps 60 -s tests/test_sim.gd -- hold     # hep bas
godot --headless --fixed-fps 60 -s tests/test_sim.gd -- stop     # uzayda hiç basma
godot --headless --fixed-fps 60 -s tests/test_sim.gd -- random
godot --headless --fixed-fps 60 -s tests/test_sim.gd -- smart    # önden bakan bot
```
Şu anki denge: hold ≈17 sn, stop ≈17 sn, random ≈26 sn içinde ölüyor. Smart bot 4 dakika hayatta kalıyor.

## Yayınlama (itch.io)
1. `export_presets.cfg` içindeki **Web** preset'iyle HTML5 derlemesi al:
   ```
   godot --headless --path . --export-release "Web" ../build/web/index.html
   ```
2. `build/web/` içeriğini zip'le (**index.html zip'in kökünde olmalı**): `build/SHIFTRONAUT-web.zip`.
3. itch.io → *Dashboard → New project*: başlık `SHIFTRONAUT`, kapak `build/cover.png`,
   kısa açıklama ve etiketler (`godot`, `game-jam`, `single-button`, `space`).
4. Zip'i yükle ve **"This file will be played in the browser"** seçeneğini işaretle,
   oyun boyutunu **1280×720** yap. Sayfayı *public* olarak kaydet.
5. Jam sayfasından (*Submit your game*) projeyi **Game Off 2026**'ya gönder.
   Son tarih: **1 Aralık 2026 13:37 PST = 2 Aralık 00:37 Türkiye saati**.
6. Public GitHub deposu: https://github.com/new → ad **`SHIFTRONAUT`**, README ekleme.
   Remote zaten ayarlı (`origin = https://github.com/benmeric/SHIFTRONAUT.git`):
   ```
   git branch -M main
   git push -u origin main
   ```

> **Proje adı:** Her yerde **SHIFTRONAUT** — itch.io başlığı, GitHub deposu
> `benmeric/SHIFTRONAUT`, `project.godot` ve HTML başlığı. Yerel klasör adı
> `game_off_2026_rocket` yalnızca geliştirme klasörüdür, yayında hiç görünmez.

## Jam teslim kontrol listesi
- [x] Tema açıklandı mı? Teması oyuna bağla (hikâye, bölge adları, mekanik): SHIFT
- [ ] Public GitHub reposu, son tarih **1 Aralık 2026 13:37 PST**
- [ ] Web (HTML5) export → itch.io'ya yükle ("This file will be played in the browser")
- [x] Gerçek ses efektleri ve müzik (Audio de bir puanlama kategorisi)
