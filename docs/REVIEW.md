# Redesign Review — The Hollow Between, Chapter 1

*December 2026. A full audit of every script, data file, map and asset, followed by fixes and a redesign of art, audio, writing and battle feel. This file is the record: what was wrong, what changed, why, and what is still left to do.*

**How it was checked:** every one of the 40 scripts and all data files were read; the game was run headless in Godot 4.4.1 and its smoke test extended from 92 to 123 checks (all passing), including a regression test for each bug below; every map was baked to an image and every screen captured and inspected.

---

## 1. Bugs found and fixed

| # | Severity | Bug | Effect on the player | Fix |
|---|---|---|---|---|
| 1 | **Crash** | A battle could emit `battle_ended` twice (two bullets hit on the frame you die, or a spare and a timeout overlap). `Main` then freed the battle twice and called methods on `null`. | Game froze or crashed at the end of a fight. | `Battle._end()` runs once (`ended` guard); `_lose()` ignores repeat hits; the signal is connected one-shot; `Main` ignores a result when no world exists. |
| 2 | **Save corruption** | On entering a map, the autosave stored the *new* map ID with the *previous* map's player position (position was only updated after you moved). | "Continue" could drop you inside a wall or off the map. | Overworld writes the spawn position before autosaving; loading also refuses a position you can't stand on. |
| 3 | **Softlock-ish** | Touching an already-lit puzzle stone reset the whole stone puzzle. | Players who checked a stone twice lost progress with no explanation and often gave up on the secret area. | Lit stones say they're awake and keep progress; a wrong order now also hints at the sign. |
| 4 | **Story logic** | Finishing Pip's quest set `has_lantern`, opening the dark north path, but the player never received a lantern. The blocked-path text says you need a light. | Contradiction between what the game says and does. | Mira now gives you *Pip's Lantern* when you visit her after Pip comes home: the quest gets an emotional payoff and the rule stays true. |
| 5 | Double start | Pressing Enter in the name box *and* the Begin button started two new games at once. | Doubled intro, broken state. | Guarded in the title screen and in `Main`. |
| 6 | Wrong save | "Continue" always loaded the autosave even if a lantern save was newer. | Lost progress after saving manually. | Continue loads the most recent save (`SaveManager.latest_slot()`). |
| 7 | Save safety | The old save was deleted *before* the new one was renamed into place. | A crash at that instant erased the slot. | Old save kept as `.bak` until the new one is in place; reads fall back to `.bak`. |
| 8 | Flee loop | After fleeing, the enemy was only disabled for 3 s while you stood on it. | Fled battles restarted immediately. | You step back out of reach and the enemy waits 4 s. |
| 9 | Double encounter | Touching an enemy could request two battles in consecutive frames during the transition. | Occasional duplicate battle request. | The enemy disables itself the moment it's touched; `Main` ignores requests while transitioning. |
| 10 | Text blip spam | Battle text played a blip on *every frame* the character count was a multiple of 3. | Buzzing at high frame rates (144 Hz monitors). | One blip per new character pair. |
| 11 | Follower jitter | Companions were destroyed and re-created after every conversation. | Followers teleported behind you after each line of dialogue. | Rebuilt only when the party actually changes. |
| 12 | Juniper loop | Asking about the Memory Tonic with no money looped the shop menu forever. | Couldn't leave without picking "Just browsing". | The answer now ends in a buy-or-leave choice. |
| 13 | Missing dialogue node | Choices pointing at a non-existent `end` node closed the conversation silently. | Echo and the Clockmaker said nothing when you declined them. | Real goodbye lines added. |
| 14 | Unclipped bullets | Bullets and Archivist pages drew outside the battle box. | Attacks were readable before they entered, and the UI looked messy. | Hazards are drawn inside a clipped layer the size of the box. |
| 15 | Map leftovers | Lanternrest and the glade had disconnected one-tile path stubs and a door path one tile off its door. | Looked like mistakes, because they were. | Map layouts redrawn. |

**Technical debt removed:** `*.import` was git-ignored, so import settings (pixel font filtering, audio loops) could never be committed; the unused `battle_finished` signal; the illusion/reflection/decoy code paths; music pitch-shifting "intensity" (it detuned real music); `TileBaker`'s unused palette-shift parameter; sprites duplicated per companion slot.

---

## 2. Quality control: every system, kept or cut

| System | Why it exists | Improves play? | Decision |
|---|---|---|---|
| FIGHT timing bar + combos | Violence takes skill and is a choice, not a default | Yes | Kept |
| TALK (5 generic verbs for every enemy) | Mercy route | Weakly: every enemy had the same five options, so the puzzle was "try all five" | **Replaced** with per-enemy ACTs + CHECK |
| ACT combos (`requires` / `after`) | Understanding should be a small puzzle per enemy | Yes: Thornmoth wants respect before questions; Ink Shade must be read before you guess its word | **Added** |
| Mercy meter | Shows progress once you've tried to understand an enemy | Yes (Deltarune shows it; we only show it after CHECK/ACT, so it's earned) | **Added** |
| DEFEND | Trade a turn for Focus and safety | Yes | Kept |
| SKILLs: Mend, Time Slow, Shield, Call Friends | Spend Focus earned by grazing | Yes | Kept |
| SKILL: Illusions | Random 40% chance to ignore hits | No: invisible RNG that removes the dodging the game is about | **Cut** |
| SKILL: Reflection | Hits bounce back as damage | No: deals damage on a pacifist run, muddying the central choice | **Cut** |
| Clockmaker summon (slowed time) | Companion identity | Duplicated Time Slow exactly | **Changed**: ends the next attack early |
| Mystic talent tree | Magic build | Two of three talents were the cut SKILLs | **Reworked** into *Listener* (more mercy, Read the Room) |
| Talent trees | Builds | Yes, four distinct identities now | Kept |
| Grazing → Focus | Rewards risky dodging | Yes | Kept, now taught by a tip |
| Day/night cycle | Mood; lanterns glow at night | Mild | Kept (cheap, atmospheric) |
| Weather particles | Area identity | Yes, toned down | Kept, fewer particles |
| Stone puzzle | Gate to the secret area | Yes | Kept, bug fixed, hint added |
| 6 endings | Choices matter | Yes | Kept |
| Echo's tutorial speech (4 pages of controls) | Teach mechanics | No: exposition dump in the first conversation | **Replaced** with one-time contextual tips |
| Synthesized chiptune music | Zero-asset build | No: generic, and the project rule is to use real, copyright-safe music | **Replaced** with CC0 tracks |

---

## 3. Story: weaknesses found and what changed

- **Exposition dumps.** Echo explained the controls, Oskar explained the lore. Now Echo's first scene is about *her* and ends on a two-word line ("So will I."); Oskar became a character who speaks in numbered list items that change with what you do.
- **Mechanical parentheticals in dialogue** ("Echo can be summoned with the SPECIAL command") removed. The game teaches through short tips at the moment they matter.
- **No foreshadowing.** Added: a stump carved "P + M" before you meet Mira; Mira's lantern rack with one empty hook tagged "P"; a bench with two cups, one cold; Oskar's smudged item three; the Archivist's filing card ("FILED: you. REASON: by request.") before the boss; the Unfinished's pinned note.
- **Locations had no history.** Each now has 3-5 inspectable things that tell its story and change as it changes (the Big Clock starts ticking, the rack fills up, the notice board posts a warning if Lostlings start disappearing).
- **Companions were silent between story beats.** Echo and the Clockmaker now comment on arrivals and on what you inspect, Deltarune-style; the Clockmaker and the Archivist turn out to be old friends with a standing Tuesday appointment.
- **The world didn't react to violence enough.** Now Pip asks whether you'll make him dust too, Juniper closes her bakery, lanterns flicker, the board posts a warning, a Lostling backs away from your hands, and Echo tells you once, quietly, that she knows.
- **The Pip quest ended at Pip.** It now closes at Mira's table, and her gift is what lights your way north.
- **Name entry** got a few reactions ("ECHO: That name's taken. By someone who needs it more."); WARDEN hints at the secret ending.
- **Kept on purpose:** the premise (you were forgotten *by request*), the Archivist's arc, the six endings, the Unfinished's fourth-wall role.

Nothing is copied from Undertale or Deltarune: no characters, lines, places or mechanics' names. What's borrowed is craft: enemy-specific actions, a world that remembers, short punchy pages, the sincere line last.

## 4. Art: weaknesses found and what changed

| Was | Now |
|---|---|
| Single-frame sprites; walking was a 1-px bob plus *rotation*, which smears pixel art | 3-frame walk cycles in 4 directions, breathing idles for everyone, scarf that trails when walking sideways |
| Every human NPC except Mira used the same "villager" sprite | Oskar (glasses, notebook) and Juniper (bun with a spoon, floury apron) drawn as distinct people |
| Enemies were 16 px sprites scaled 5-6x in battle (blurry-looking blocks) | Dedicated 32-48 px battle sprites with idle animations (Lostling blinks, Thornmoth beats its wings, Ink Shade drips, the Archivist reads) |
| No expressions | Emotion portraits (Echo happy/sad/surprised, Pip, Mira) and a talking bob |
| Tiles drawn in isolation: forests were a grid of identical boxes, water and paths were hard squares | Neighbour-aware tiles: one merged canopy with trunks only along the edge, water with banks and foam, paths with soft rounded edges, roof ridges and eaves, lit windows, cobbled plaza, shadows under anything tall, pencil-sketched edges in the unfinished area |
| Smooth system font on pixel art | monogram pixel font, snapped to 16/32 px |
| Separate ad-hoc colours in tiles, sprites and UI | One palette for sprites; tiles use the same hue families |
| Sprites hard-coded in a 400-line GDScript dictionary | Authored in `tools/build_sprites.py` with validation and a contact-sheet preview |

## 5. Animation and effects added

Walk cycles · breathing idles · NPCs hop slightly when spoken to · lantern flames flicker · the Big Clock's pendulum swings once fixed · water glints · dithered (ordered Bayer) screen transitions instead of smooth fades · battle intro: your soul spark leaves your body and drops into the box · hit flash and shake on enemies · enemies dissolve into their own pixels when defeated (memory motes) · gold sparkles when an ACT lands well · item pickup sparkle · camera leans toward where you walk · dialogue box moves to the top when you're standing at the bottom of the screen · text pauses after punctuation.

## 6. Audio: weaknesses found and what changed

- **Generic synthesized music** (two-voice square/triangle loops) → nine real public-domain/CC0 tracks, one per area, loudness-matched. See `CREDITS.md` for every source and licence.
- **No ambience** → layered CC0 beds: birdsong by day in the glade, crickets on the Whispering Path, a hearth in Lanternrest; silence in the Archive so page turns carry.
- **No footsteps** → Kenney footsteps (CC0), five variants, never the same one twice, pitched by surface (soft on grass, bright on cobbles, hollow on the bridge, faint on the starfield).
- **One text blip for everyone** → per-character voices (Echo soft, the Archivist low, the Unfinished like pencil on paper).
- **UI sounds** → cloth for menus, coins at the shop, a tick for the clock, page turns when the Archivist changes phase.
- Music ducks under a few key lines (`"fx": "quiet"`).

**Not verified by ear.** The tracks were chosen by title, mood and measured tempo/brightness; please listen and swap any that don't fit (same filename in `audio/music/`).

## 7. Polish

Save box confirms exactly what was saved · a lantern icon flickers in the corner whenever the game saves · the current objective appears for a few seconds when it changes or you arrive somewhere · one-time tips for ACT/MERCY, moving your spark, gravity, and Focus · Settings: ambience volume, **Reduce flashing**, **Screen shake**, **Assist: take half damage** · game-over lines change with your party and death count · "Continue" loads your newest save.

---

## 8. Remaining work, prioritised

### High priority
1. **Play it with real hands.** Automated tests cover logic, not feel. Play the whole chapter twice (pacifist, then violent) on keyboard and on a phone, and note anywhere you were confused.
2. **Listen to the music in context** and replace any track that fights the scene (especially `forest.ogg` and `ending.ogg`).
3. **Touch controls with the new ACT grid:** two-column ACT menus need left/right; check them on a phone.
4. **Web build size** grew to roughly 15 MB of music. If loading is slow on mobile data, re-encode at lower quality (`-q:a 1`) or stream the battle/boss tracks only when needed.

### Medium priority
5. A **unique encounter** in the Whispering Path (one optional, non-hostile meeting) and a **second puzzle** in the Archive, so the middle of the chapter has more texture.
6. **Battle backgrounds per enemy** (currently a shared animated grid tinted per enemy).
7. **Portrait emotions** for the Clockmaker, Oskar, Juniper and the Archivist.
8. **Map transitions with doors:** houses in Lanternrest can't be entered; either add one interior (Mira's house would carry the most story) or make doors say why they're closed.
9. **Gamepad glyphs** in tips (they currently mention keys).

### Low priority
10. Hand-drawn PNG replacements for any sprite you want to push further (drop into `art/sprites/`).
11. Localisation pass: all text is in JSON already; extract UI strings from scripts.
12. A "Memories" gallery on the title screen for endings found.

## 9. Estimated player-experience improvements

These are judgement calls, not measurements:

- **First five minutes:** much stronger. Old: four pages of control instructions in the first conversation. New: the opening is all character and the controls show up as one line.
- **Battles:** the mercy route is now a set of small puzzles instead of "try every verb"; fights against the same enemy type play differently depending on what you've done before.
- **Feel:** walk cycles, footsteps, ambience, dithered transitions and the soul-spark intro remove the "prototype" look and sound more than any single change.
- **Story:** the chapter now foreshadows its own twist three times before the Archivist says it, and the Pip/Mira quest has an ending you'll remember.
- **Reliability:** two save-integrity bugs and a crash are gone, each with a regression test so they stay gone.
