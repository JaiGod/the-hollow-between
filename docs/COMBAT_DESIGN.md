# Combat Design Document

## Turn structure
**Player turn** → choose one:
| Command | Effect |
|---|---|
| **FIGHT** | A cursor sweeps a bar. Damage = max(1, ATK − DEF) × (0.35 + accuracy), ×1.8 inside the gold crit window. Hits above 62% accuracy chain a combo (up to 3, each faster, combo hits ×0.6). Attacking lowers mercy by 10. |
| **ACT** | *Check* (free: stats, a one-line read of the enemy, reveals the mercy meter) plus 3-5 actions unique to that enemy. Each defines mercy gain, a reply, optional effects (`atk`, `difficulty`, story `do`). Combos: an ACT with `requires` (or a variant with `after`) only lands after another ACT, e.g. the Ink Shade's word can only be guessed once you've read it. `variants` with `if` let the world change the outcome (a Lostling backs away from hands with dust on them). Repeats give 30%. Bosses add ACTs per phase. |
| **DEFEND** | Halve damage this turn, +10 Focus. With *Counterweight*, counterattack for ATK × 0.6. |
| **SKILL** | Spend Focus (see below). |
| **ITEM** | Heal / restore Focus. |
| **MERCY** | Spare at 100 mercy (the button turns gold and reads SPARE!); Flee 70% (never vs bosses). |

**Enemy turn** → the box resizes to fit the attack; steer your soul. I-frames 0.9s. Damage = enemy ATK × multiplier (beams ×1.3) − DEF/2, min 1. A no-hit turn gives +8 Focus.

## Focus & grazing
Passing within 11px of a bullet without being hit = a **graze**: +4 Focus (more with Ranger/Chronomancer). This rewards risky, skilled play and funds Specials.

| Skill | Cost | Source |
|---|---|---|
| Mend (heal 40%) | 20 | Always |
| Time Slow (next attack ×0.55 speed) | 35 | Chronomancer 1 |
| Shield (block 3 hits) | 30 | Guardian 2 |
| Call Friends (each companion acts: Echo heals, the Clockmaker ends the next attack early) | 40 | Any companion in party |

**Cut in the redesign:** *Illusions* (a hidden 40% chance to ignore hits: random, invisible, removed the skill from dodging) and *Reflection* (dealt damage while you were trying to be merciful, muddying the game's central choice). The Mystic tree became **Listener**: Inner Light (+25% SKILL power), Kind Words (+25% mercy from ACTs), Read the Room (mercy meter always visible, CHECK gives a hint). Every talent now feeds either survival or understanding.

**Assist:** Settings has *Assist: take half damage*, *Reduce flashing* and *Screen shake* toggles.

## Patterns (`scripts/battle/patterns/`)
| Key | Description | Teaches |
|---|---|---|
| `rain` | Falling shards with drift | Basic dodging |
| `orbit` | Rings close in on the center — each has a gap | Reading gaps |
| `beam` | Blinking warning → beam sweep | Telegraphs |
| `mines` | Pulse faster, burst into rings | Spacing |
| `wave` | Walls with a gap riding a sine wave | Tracking |
| `gravity` | Soul falls; UP/Z jumps over floor thorns | Mode switch |
| `teleport` | Eyes blink in and fire aimed spreads | Moving on cue |
| `pages` | Spinning pages bearing words from your history | The Archivist's story |

`difficulty` = enemy base + 0.25/phase + ACT effects + 0.04/turn (+0.25 vs bosses if you've killed 3+), clamped 0.5–2.4. Later turns and boss phases may combine two patterns.

## Bosses
`phases` list in `enemies.json`. A phase triggers at `hp_below` **or** at `turn` — so a pacifist who only talks still sees every phase. Each phase can set patterns, taunts, extra ACTs, `flavor` and `companion_lines`. `mercy_per_turn` lets bosses soften as you endure.

**The Archivist:** 170 HP, 3 phases (pages+rain → pages/beam/orbit → pages/gravity/teleport/mines). Spare route: survive and keep talking; *Whose page?* in phase 2 reveals you were filed, *Offer to remember* in phase 3 is the emotional key.

**Future bosses** (designs): *Forgotten King* — box shape changes each turn. *Puppeteer* — takes control of a companion's summon and uses it against you. *Hollow Beast* — multi-screen, 5 phases. *Final boss* — builds its patterns from `GameState.history`.

## Progression
XP curve: 10, 30, 60, 100, 160, 240, 350, 500, 700, 1000. Each level: +4 max HP, +2 ATK, +1 DEF, 1 talent point. Sparing gives 50% XP so pacifist players still grow.

## Adding an enemy
```json
"my_enemy": {
  "name": "...", "sprite": "...", "hp": 30, "atk": 5, "def": 1, "xp": 9, "shards": 5,
  "difficulty": 1.0, "patterns": ["rain", "wave"], "bg": "#3a2050",
  "intro": "...", "flavor": ["..."], "taunts": ["..."],
  "check": "One line that tells the player who this is.",
  "hint": "What Read the Room reveals.",
  "acts": {
    "listen": {"label": "Listen", "text": "...", "reply": "...", "mercy": 20},
    "answer": {"label": "Answer it", "requires": "listen", "too_soon": "...", "text": "...", "reply": "...", "mercy": 50},
    "hands": {"label": "Show your hands", "text": "...", "mercy": 30,
              "variants": [{"if": "stat:killed>=1", "reply": "It backs away.", "mercy": -10}]}
  },
  "spare_text": "...", "kill_text": "..."
}
```
Keep ACT labels at 18 characters or fewer (they're shown two to a row). Then place `{"type": "enemy", "id": "unique_id", "enemy": "my_enemy", "x": 5, "y": 5}` on a map.
