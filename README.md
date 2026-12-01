# SHIFTRONAUT — GitHub Game Off 2026 (theme: SHIFT)

*One-Key Rocket*

One astronaut, one rocket, one key. Hold **SHIFT** to fire the engine, release to cut it. Climb as high as you can without hitting meteors and space junk.

- Engine: **Godot 4.7** (GL Compatibility, ready for web export)
- Resolution: 1280×720
- No asset pipeline: all graphics are drawn in code (`_draw()`) and all sounds are generated procedurally

## Gameplay

| Phase | What happens |
|---|---|
| Intro | The astronaut leaves the hangar, walks to the tower and rides the elevator into the rocket (skippable with SHIFT) |
| Launch | SHIFT held = engine on. In the atmosphere, releasing lets gravity pull you back down (hard landing = damage) |
| Space (after 2200 px / 220 km) | Hold = thrust forward, release = slow down and stop. Hazards pass from both sides |
| Damage | 3 hearts. A hit grants brief invincibility and the rocket starts smoking |
| Game over | Tap SHIFT to retry; the best run is saved to `user://save.cfg` |

Some hazards aim at **where you would be if you never let go of the throttle**, others at **where you would be if you stopped**. Neither holding nor stopping works on its own — you need timing. Orange arrows at the screen edge warn you about incoming hazards.

### Zones (the background changes continuously)

Earth → Atmosphere → Low Earth Orbit (space junk, satellites) → The Moon → Mars → Asteroid Belt (dense rocks) → Jupiter → Saturn → Neptune → Milky Way Edge → endless random planets

## Project structure

```
scenes/Main.tscn            Single scene: Background / World / Camera / HUD
scripts/game.gd             State machine, hazard spawning, collisions, camera, saving
scripts/rocket.gd           Rocket physics + drawing + exhaust/smoke particles
scripts/astronaut.gd        Walking astronaut drawing
scripts/earth.gd            Ground, mountains, hangar, ramp, tower, elevator, clouds
scripts/space_background.gd Sky colour, stars, Milky Way, nebula, planets, Earth globe
scripts/hazard.gd           Meteor / space junk / satellite
scripts/hud.gd              Altitude, hearts, warning arrows, banners, game over
scripts/menu.gd             Main menu + settings + about (sliding panel, badges, transitions)
scripts/engine_audio.gd     Procedural engine and explosion sounds
scripts/music.gd            Code-generated background music ("Drift", A minor, 68 BPM, loop)
scripts/world_data.gd       Zones, planets, space colours (balance settings live here)
scripts/loc.gd              Localisation: TR/EN text tables (English by default)
scripts/fx.gd               Particle helpers
tests/                      Headless test bots (see below)
```

## Tuning points

- Rocket feel: `rocket.gd` → `THRUST_ACC`, `GRAVITY`, `SPACE_DAMP`, `SPACE_MAX_UP`
- Difficulty: `game.gd` → `_spawn_hazards` (interval), `_spawn_one` (speed, size, aim ratios)
- Map: `world_data.gd` → `ZONES`, `PLANETS`, `SPACE_TINTS`
- Language: `loc.gd` → `STRINGS`, `ZONE_NAMES`, `ZONE_SUBS`, `PLANET_LABELS`
- Music: `music.gd` → `BPM`, `CHORDS`, `PAD_GAIN` / `BASS_GAIN` / `ARP_GAIN`, `MUSIC_DB`
- About links: `menu.gd` → `SITE_URL`, `JAM_URL`

## Music

The background music is also generated entirely in code (`music.gd`); there are no audio files.
A minor, 68 BPM, four-chord loop: **Am7 → Fmaj7 → Cmaj7 → G6** (14.1 s).

- **Pad**: two detuned triangle oscillators per note + a slowly sweeping low-pass filter
- **Bass**: clean sine root plus a sub-octave sine for depth
- **Arpeggio**: crystal-clear eighth-note plucks, ping-ponged left/right; silent in the first bar to leave room to breathe
- **Space**: the sound plays on a "Music" bus with an `AudioEffectReverb` for a sense of place

The buffer is generated once and returned as an `AudioStreamWAV`, so playback costs almost no CPU.
Volume follows the VOLUME slider in Settings via the Master bus.

## Language (TR / EN)

The game **starts in English** by default. In SETTINGS → `LANGUAGE`, hold SHIFT to switch between
Turkish and English; the choice is written to `user://save.cfg`. The menu, HUD, zone/planet names
and game-over text all switch immediately.

## Fullscreen

The game **starts fullscreen** by default: `project.godot` → `window/size/mode=3` and
`menu.gd` → `settings["fullscreen"] = true`. **F11** toggles it anywhere in the game;
SETTINGS → `FULLSCREEN` does the same. The choice is stored in `user://save.cfg` and a short
on-screen notification confirms the change.

> If **Embedded Game Window** is enabled in the Godot editor, the in-editor game view cannot go
> fullscreen. Press F5 to run the game in a separate window, or launch an exported build.

## About

The **ABOUT** row in the main menu opens a credits screen with the author **Meriç Yüzaklı / RMR Studio**,
the jam (**Game Off 2026**, theme: SHIFT) and a short description. Two rows open in the browser
when you hold SHIFT:

- `RUMER.TR` → https://rumer.tr/
- `GAME OFF 2026` → https://itch.io/jam/game-off-2026

Text lives under the `about_*` keys in `loc.gd`; URLs are the `SITE_URL` / `JAM_URL` constants at the
top of `menu.gd`. These rows also work in the web (HTML5) build.

## Tests

```
godot --headless --fixed-fps 60 -s tests/test_sim.gd -- hold     # always thrust
godot --headless --fixed-fps 60 -s tests/test_sim.gd -- stop     # never thrust in space
godot --headless --fixed-fps 60 -s tests/test_sim.gd -- random
godot --headless --fixed-fps 60 -s tests/test_sim.gd -- smart    # forward-looking bot
```
Current balance: hold ≈17 s, stop ≈17 s, random ≈26 s average survival. The smart bot survives about 4 minutes.

## Publishing (itch.io)

1. Build the HTML5 export with the **Web** preset in `export_presets.cfg`:
   ```
   godot --headless --path . --export-release "Web" ../build/web/index.html
   ```
2. Zip the contents of `build/web/` (**`index.html` must be at the root of the zip**): `build/SHIFTRONAUT-web.zip`.
3. itch.io → *Dashboard → New project*: title `SHIFTRONAUT`, cover `build/cover.png`,
   short description and tags (`godot`, `game-jam`, `single-button`, `space`).
4. Upload the zip, tick **"This file will be played in the browser"**, set the game dimensions to
   **1280×720** and save the page as *public*.
5. On the jam page, choose *Submit your game* and select **Game Off 2026**.
   Deadline: **December 1, 2026, 13:37 PST**.
6. Public GitHub repository: https://github.com/new → name **`SHIFTRONAUT`**, do not add a README there.
   The remote is already configured (`origin = https://github.com/benmeric/SHIFTRONAUT.git`):
   ```
   git branch -M main
   git push -u origin main
   ```

> **Project name:** **SHIFTRONAUT** everywhere — itch.io title, GitHub repository
> `benmeric/SHIFTRONAUT`, `project.godot` and the HTML title. The local folder name
> `game_off_2026_rocket` is only a development folder and never appears in the published game.

## Jam submission checklist

- [x] Theme announced and tied to the game (story, zone names, mechanics): SHIFT
- [ ] Public GitHub repository, due **December 1, 2026, 13:37 PST**
- [ ] Web (HTML5) build uploaded to itch.io ("This file will be played in the browser")
- [x] Real sound effects and music (Audio is one of the judging categories)
