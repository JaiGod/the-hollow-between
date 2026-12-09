# Architecture Guide

## Principles
1. **Content is data.** Every enemy, line of dialogue, quest, talent, map and ending lives in `data/` as JSON. Adding content rarely touches code.
2. **One scene, built in code.** `Main.tscn` holds a single script. Screens are created with `.new()`, which keeps merges clean and makes the whole game testable headlessly.
3. **Systems talk through `Events`.** The battle doesn't know the overworld exists; it emits `battle_ended` and `Main` routes it.
4. **No `class_name` dependencies.** Scripts `preload()` each other, so a fresh clone runs without the editor's class cache (important for CI).
5. **Nothing is lost.** `GameState` records every choice; the profile survives new games.

## Autoloads (in load order)
| Autoload | Role |
|---|---|
| `Events` | Signal bus (`battle_requested`, `map_change_requested`, `toast`, `quest_updated`, …) |
| `InputConfig` | Registers all input actions (keyboard, gamepad) at boot; `move_vector()` |
| `DB` | Loads JSON; caches maps and conversations on demand |
| `GameState` | The playthrough: stats, flags, history, quests, companions, inventory, talents. Condition checker + effect applier |
| `SaveManager` | Slots, autosave, cross-save profile; storage via a backend object |
| `AudioManager` | Music (`audio/music`), looping ambience beds per map (`audio/ambience`), foley with variants and pitch jitter (`audio/sfx`), per-character text voices, crossfades and ducking |
| `Achievements` | Local unlocks + Steam forwarding |

## Flow
```
TitleScreen ─New Game─▶ Main.start_new_game ─▶ Main.enter_map ─▶ Overworld
Overworld ──touch enemy──▶ Events.battle_requested ─▶ Main removes Overworld (kept alive)
                                                    ─▶ Battle ─▶ battle_ended(result)
Main ◀── re-adds Overworld, Overworld.on_battle_result, optional after_* dialogue
Dialogue node {"event":"chapter_end"} ─▶ Main.show_ending ─▶ EndingResolver ─▶ EndingScreen
```

## The condition / effect language
Used by dialogue, entities, exits and enemies. Implemented in `GameState.check()` and `GameState.apply_effects()`.

**Conditions** (comma = AND, `!` = NOT): `flag:x` · `stat:killed>=3` · `quest:pip_home=done` · `companion:echo` (recruited) · `party:echo` (with you now) · `loyalty:echo>=40` · `item:brass_gear` · `level>=3` · `shards>=5` · `choice:pip=help`

**Effects:** `set`, `record` (choice log), `stat`, `loyalty`, `give`, `take`, `quest_start`, `quest_advance`, `quest_complete`, `recruit`, `dismiss`, `xp`, `shards`, `heal`, `achievement`, `toast`, `secret`.

## Maps
Authored as ASCII in `tools/build_maps.py`, exported to `data/maps/*.json`. The script fails if a row is the wrong width, anything sits on a solid tile, an exit points to a missing spawn, or something is unreachable. Entity types: `npc`, `sign`, `save`, `item`, `enemy`, `stone` (ordered puzzle), `blocker` (vanishes when its `unless` condition is true).

## Pixel-art pipeline
- **Palette:** one palette for everything, defined in `tools/build_sprites.py` and exported with the sprites. TileBaker's tile colours use the same hue families.
- **Sprites:** drawn as ASCII in `tools/build_sprites.py` (one character = one pixel). Run `python3 tools/build_sprites.py --preview sheet.png` to validate and see the whole cast. It exports `data/art/sprites.json` (palette, sprites, animations); `SpriteLib.gd` turns rows into cached textures and plays animations (`anim_texture(name, t)`). Breathing idles are generated: the head and shoulders sink 1 px. Emotion portraits are row patches (`echo_sad`, `pip_happy`...). A PNG at `res://art/sprites/<name>.png` still overrides any sprite.
- **Tiles:** `TileBaker` bakes a map's ASCII grid into one texture. Every tile reads its neighbours: forests merge into one canopy (trunks only on the bottom edge), water gets banks and a foam line, paths get irregular rounded edges, roofs get ridges and eaves, and anything tall shadows the tile below. `godot --headless --path . -s tools/bake_preview.gd -- out/` renders every map to PNG for review.
- **Font:** monogram (CC0) at 16 or 32 px only; `UITheme.px()` snaps every size so text stays on the pixel grid.

## Audio
Music is real recorded music, not synthesized: one track per area in `audio/music/<id>.ogg`, loudness-matched (EBU R128) and looped. Maps name an `ambience` bed that plays under the music. Footsteps pick a variant and colour it by the tile underfoot. UI ticks and text voices are tiny synthesized blips; each speaker has a voice "instrument" (`DialogueBox.VOICE_KIND`) and a pitch (per dialogue file). Sources and licences: `CREDITS.md`.

## Saves & cloud
`SaveManager` talks to a backend with four methods: `read`, `write`, `exists`, `remove`. `LocalSaveBackend` writes to a temp file, keeps the previous save as `.bak` until the rename succeeds, and reads the `.bak` if a write was interrupted. For Steam Cloud, enable Auto-Cloud on `user://saves/*.json` in Steamworks (zero code). For Google Play Games / iCloud / a web API, write a backend with the same four methods and assign it in `SaveManager._ready()`.

## Adding things
| To add… | Do this |
|---|---|
| An enemy | Entry in `data/enemies.json`, sprite in `SpriteLib`, place it on a map |
| An attack pattern | New file in `scripts/battle/patterns/`, register in `PatternLibrary.gd` |
| A map | Add to `tools/build_maps.py`, run it, link with an exit |
| A conversation | `data/dialogue/<id>.json`; reference it from an entity |
| A talent | `data/talents.json` (`bonus` stats and/or `unlocks` a SKILL) |
| An ending rule | `scripts/systems/EndingResolver.gd` + text in `data/endings.json` |
