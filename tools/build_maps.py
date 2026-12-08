#!/usr/bin/env python3
"""Map authoring tool for The Hollow Between.

Maps are written here as plain ASCII art (easier to edit than JSON), then
exported to data/maps/<id>.json and validated: every row same width, every
spawn/entity/exit reachable on a walkable tile.

    python3 tools/build_maps.py

Legend (see scripts/art/TileBaker.gd):
  .  grass         ,  path          "  flowers       :  memory moss
  #  trees*        ~  water*        =  bridge        W  stone wall*
  f  plaza         h  house wall*   r  roof*         d  door*
  x  void*         *  starfield     b  shelves*      p  paper floor
  t  stump*        (* = solid)
"""
import json
import os
import sys

SOLID = set("#~Whrdxbt")
ROOT = os.path.join(os.path.dirname(__file__), "..", "data", "maps")

MAPS = {}

MAPS["glade_of_waking"] = {
    "name": "Glade of Waking",
    "region": "Memory Forest",
    "music": "forest",
    "ambience": "forest_day",
    "outdoor": True,
    "tint": "#e8f0ff",
    "weather": "motes",
    # The path stops short of where you landed: nobody walks out here.
    "tiles": [
        "##########,,##############",
        "#########.,,.#############",
        "#######\"\".,,..\"\"##########",
        "#####\"\"....,,....\"\"..#####",
        "####\"......,,........\"####",
        "###\".......,,..........###",
        "###........,,...........##",
        "##.........,,.....::....##",
        "##..~~~.....,,...::::...##",
        "##.~~~~~.....,....::....##",
        "##..~~~~..........:.....##",
        "##...~~...::.:::........##",
        "##........:.....:.......##",
        "###.......::...::......###",
        "###\"\".......:::......\"####",
        "####\"\".............\"\"#####",
        "######.............#######",
        "##########################",
    ],
    "spawns": {"start": [12, 12, "up"], "from_forest": [10, 1, "down"]},
    "exits": [{"rect": [10, 0, 2, 1], "to": "forest_path", "spawn": "from_glade"}],
    "scenes": [
        {"id": "glade_first_look", "if": "flag:met_echo,!flag:scene.glade_first_look", "dialogue": "banter/glade_after_echo"},
    ],
    "entities": [
        {"type": "inspect", "id": "landing", "sprite": "pressed_grass", "solid": False, "x": 12, "y": 11, "dialogue": "looks_glade/landing"},
        {"type": "npc", "id": "echo_glade", "sprite": "echo", "x": 9, "y": 8, "float": True, "dialogue": "echo_glade", "if": "!party:echo,!flag:echo_left"},
        {"type": "sign", "id": "glade_sign", "x": 9, "y": 3, "dialogue": "sign_glade"},
        {"type": "save", "id": "glade_lantern", "x": 19, "y": 12, "dialogue": "looks_glade/lantern"},
        {"type": "item", "id": "glade_berry", "item": "glowberry", "sprite": "berry", "x": 21, "y": 14, "text": "Tucked in the flowers: a Glowberry. It glows a little brighter when you pick it, like it was hoping you would."},
        {"type": "inspect", "id": "glade_pond", "solid": True, "x": 4, "y": 8, "dialogue": "looks_glade/pond"},
    ],
}

MAPS["forest_path"] = {
    "name": "Whispering Path",
    "region": "Memory Forest",
    "music": "forest",
    "ambience": "forest_night",
    "outdoor": True,
    "tint": "#dfe8ff",
    "weather": "fireflies",
    "tiles": [
        "#####################,,#################",
        "####################.,,.################",
        "###########\"\"........,,........#########",
        "#########\"\"..........,,..........\"\"#####",
        "####.......::........,,.............####",
        "###.........:........,,...............##",
        "##.........,,,,,,,,,,,,,,,,,,,,,,,,,,,,,",
        "##........,,.....................\"\"...,,",
        "##.......,,....~~~~.......:::.........##",
        "###..t...,,...~~~~~~......:::.....\"\"..##",
        ",,,,,,,,,,,...~~~~~~~...........##....##",
        "###......,,....~~~~~...........####...##",
        "###..\"\"...,,.......~.............##...##",
        "####.......,,,,,,,,=,,,,,,......\"\"....##",
        "#####..............~...,,.............##",
        "######...\"\"........~....,,....:::....###",
        "#######............~.....,,..::::...####",
        "#########.........~~~.....,,.......#####",
        "##############...~~~~~....,,.....#######",
        "##########################,,############",
    ],
    "spawns": {
        "from_glade": [26, 18, "up"],
        "from_village": [38, 6, "left"],
        "from_grove": [21, 1, "down"],
        "from_hollow": [2, 10, "right"],
    },
    "exits": [
        {"rect": [26, 19, 2, 1], "to": "glade_of_waking", "spawn": "from_forest"},
        {"rect": [39, 6, 1, 2], "to": "lanternrest", "spawn": "from_forest"},
        {"rect": [21, 0, 2, 1], "to": "archivist_grove", "spawn": "from_forest", "if": "flag:has_lantern",
         "blocked": "forest_north_dark"},
        {"rect": [0, 10, 1, 1], "to": "hidden_hollow", "spawn": "start"},
    ],
    "scenes": [
        {"id": "path_first", "if": "party:echo,!flag:scene.path_first", "dialogue": "banter/path_first"},
        {"id": "path_after_kill", "if": "party:echo,stat:killed>=1,!flag:scene.path_after_kill", "dialogue": "banter/path_after_kill"},
    ],
    "entities": [
        {"type": "sign", "id": "stones_sign", "x": 7, "y": 7, "dialogue": "sign_stones"},
        {"type": "stone", "id": "stone_west", "puzzle": "forest_stones", "order": 1, "count": 3, "x": 4, "y": 5, "solved_flag": "puzzle.forest_stones",
         "solved_text": ["The three stones sing a single note together.", "To the west, the brambles loosen, like a held breath let go."]},
        {"type": "stone", "id": "stone_east", "puzzle": "forest_stones", "order": 2, "count": 3, "x": 14, "y": 4, "solved_flag": "puzzle.forest_stones"},
        {"type": "stone", "id": "stone_water", "puzzle": "forest_stones", "order": 3, "count": 3, "x": 13, "y": 12, "solved_flag": "puzzle.forest_stones"},
        {"type": "blocker", "id": "brambles", "x": 2, "y": 10, "unless": "flag:puzzle.forest_stones", "dialogue": "looks_forest/brambles"},
        {"type": "npc", "id": "pip", "sprite": "pip", "x": 31, "y": 15, "float": True, "dialogue": "pip", "if": "!flag:pip_home"},
        {"type": "inspect", "id": "pip_spot", "solid": False, "x": 31, "y": 15, "dialogue": "looks_forest/pip_spot", "if": "flag:pip_home"},
        {"type": "item", "id": "gear", "item": "brass_gear", "sprite": "gear", "x": 36, "y": 11, "text": "A brass gear, warm as a hand. It ticks once, hopefully.", "do": {"quest_advance": "lost_gear"}},
        {"type": "inspect", "id": "bench", "sprite": "bench_cups", "solid": True, "x": 22, "y": 9, "dialogue": "looks_forest/bench"},
        {"type": "inspect", "id": "stump", "solid": True, "x": 5, "y": 9, "dialogue": "looks_forest/stump"},
        {"type": "inspect", "id": "post_w", "sprite": "empty_post", "sprite_if": [{"if": "flag:has_lantern", "sprite": "lantern"}], "solid": True, "x": 19, "y": 3, "dialogue": "looks_forest/post"},
        {"type": "inspect", "id": "post_e", "sprite": "empty_post", "sprite_if": [{"if": "flag:has_lantern", "sprite": "lantern"}], "solid": True, "x": 24, "y": 3, "dialogue": "looks_forest/post"},
        {"type": "enemy", "id": "fp_lostling_a", "enemy": "lostling", "x": 16, "y": 6, "wander": 28},
        {"type": "enemy", "id": "fp_lostling_b", "enemy": "lostling", "x": 26, "y": 9, "wander": 22},
        {"type": "enemy", "id": "fp_moth", "enemy": "thornmoth", "x": 30, "y": 4, "wander": 30},
        {"type": "npc", "id": "echo_path", "sprite": "echo", "x": 24, "y": 15, "float": True, "dialogue": "echo_path", "if": "!party:echo,flag:echo_left,!flag:echo_rejoined"},
    ],
}

MAPS["lanternrest"] = {
    "name": "Lanternrest",
    "region": "Memory Forest",
    "music": "village",
    "ambience": "village",
    "outdoor": True,
    "tint": "#fff4e8",
    "weather": "fireflies",
    "tiles": [
        "##################################",
        "##rrrrrr####rrrrrrrr####rrrrrr####",
        "##rrrrrr####rrrrrrrr####rrrrrr####",
        "##hhhdhh####hhhhdhhh####hhdhhh####",
        "##...,..\"\"......,.........,.....\"#",
        "#....,,,,,,,,,,,,,,,,,,,,,,......#",
        "#...........ffffffffff...........#",
        ",,,,,,,,,,,,ffffffffff....,......#",
        ",,..........ffffffffff....,..rrrr#",
        "#...........ffffffffff....,..rrrr#",
        "#...........ffffffffff....,..hdhh#",
        "#...\"\"........,,,,,,,,,,,,,,,,,..#",
        "#.....::.................\"\".....##",
        "##....::....~~~~~....\"\"........###",
        "###........~~~~~~~...........#####",
        "#####.......~~~~~..........#######",
        "##################################",
    ],
    "spawns": {"from_forest": [1, 7, "right"]},
    "exits": [{"rect": [0, 7, 1, 2], "to": "forest_path", "spawn": "from_village"}],
    "scenes": [
        {"id": "village_first", "if": "!flag:scene.village_first", "dialogue": "banter/village_first"},
    ],
    "entities": [
        {"type": "npc", "id": "clockmaker", "sprite": "clockmaker", "x": 17, "y": 4, "dialogue": "clockmaker", "if": "!party:clockmaker", "face": True},
        {"type": "npc", "id": "mira", "sprite": "mira", "x": 24, "y": 7, "dialogue": "mira", "face": True},
        {"type": "npc", "id": "oskar", "sprite": "oskar", "x": 7, "y": 6, "dialogue": "oskar", "face": True},
        {"type": "npc", "id": "juniper", "sprite": "juniper", "x": 31, "y": 11, "dialogue": "juniper", "face": True, "flip": True},
        {"type": "save", "id": "village_lantern", "x": 17, "y": 9, "dialogue": "looks_village/lantern"},
        {"type": "inspect", "id": "big_clock", "sprite": "big_clock", "anim_if": [{"if": "quest:lost_gear=done", "anim": "big_clock_running"}], "solid": True, "x": 14, "y": 7, "dialogue": "looks_village/clock"},
        {"type": "inspect", "id": "rack", "sprite": "lantern_rack", "sprite_if": [{"if": "flag:pip_home", "sprite": "lantern_rack_full"}], "solid": True, "x": 23, "y": 6, "dialogue": "looks_village/rack"},
        {"type": "inspect", "id": "board", "sprite": "notice_board", "solid": True, "x": 10, "y": 6, "dialogue": "looks_village/board"},
        {"type": "sign", "id": "village_sign", "x": 2, "y": 6, "dialogue": "sign_village"},
    ],
}

MAPS["archivist_grove"] = {
    "name": "The Archive",
    "region": "Memory Forest",
    "music": "archive",
    "ambience": "",
    "outdoor": False,
    "tint": "#d8c8b8",
    "weather": "ink",
    "tiles": [
        "##########################",
        "##bbbbbbbbbbbbbbbbbbbbbb##",
        "##bppppppppppppppppppppb##",
        "##bppppppppppppppppppppb##",
        "##bppbbbbppppppppbbbbppb##",
        "##bppppppppppppppppppppb##",
        "##bppbbbbppppppppbbbbppb##",
        "##bppppppppppppppppppppb##",
        "##bppbbbbppppppppbbbbppb##",
        "###bppppppppppppppppppb###",
        "####bbbbbppppppppbbbbb####",
        "######bb..pppppp..bb######",
        "#######...........########",
        "########....,,....########",
        "#########...,,...#########",
        "##########..,,..##########",
        "###########.,,.###########",
        "############,,############",
    ],
    "spawns": {"from_forest": [12, 16, "up"]},
    "exits": [{"rect": [12, 17, 2, 1], "to": "forest_path", "spawn": "from_grove"}],
    "scenes": [
        {"id": "archive_first", "if": "!flag:scene.archive_first", "dialogue": "banter/archive_first"},
    ],
    "entities": [
        {"type": "save", "id": "grove_lantern", "x": 8, "y": 12, "dialogue": "looks_archive/lantern"},
        {"type": "enemy", "id": "grove_shade_a", "enemy": "ink_shade", "x": 6, "y": 5, "wander": 30},
        {"type": "enemy", "id": "grove_shade_b", "enemy": "ink_shade", "x": 18, "y": 7, "wander": 30},
        {"type": "enemy", "id": "archivist", "enemy": "archivist", "x": 12, "y": 3, "wander": 0, "dialogue": "archivist_pre"},
        {"type": "inspect", "id": "desk", "sprite": "desk", "solid": True, "x": 15, "y": 2, "dialogue": "looks_archive/desk"},
        {"type": "inspect", "id": "shelf_said", "solid": True, "x": 6, "y": 4, "dialogue": "looks_archive/shelf_said"},
        {"type": "inspect", "id": "shelf_umbrellas", "solid": True, "x": 18, "y": 6, "dialogue": "looks_archive/shelf_umbrellas"},
        {"type": "inspect", "id": "shelf_village", "solid": True, "x": 7, "y": 8, "dialogue": "looks_archive/shelf_village"},
        {"type": "sign", "id": "grove_sign", "x": 16, "y": 12, "dialogue": "sign_grove"},
    ],
}

MAPS["hidden_hollow"] = {
    "name": "Between the Between",
    "region": "???",
    "music": "hollow",
    "ambience": "",
    "outdoor": False,
    "tint": "#c8c0ff",
    "weather": "stars",
    # You walk on unpainted sky. The grass is only sketched where someone
    # got around to it.
    "tiles": [
        "xxxxxxxxxxxxxxxxxx",
        "x****************x",
        "x******....******x",
        "x****........***.x",
        "x***....\"\".....**x",
        "x***...\"\"\"....***x",
        "x****........****x",
        "x*****......*****x",
        "x*******..*******x",
        "*****************x",
        "x****************x",
        "xxxxxxxxxxxxxxxxxx",
    ],
    "spawns": {"start": [1, 9, "right"]},
    "exits": [{"rect": [0, 9, 1, 1], "to": "forest_path", "spawn": "from_hollow"}],
    "entities": [
        {"type": "npc", "id": "unfinished", "sprite": "unfinished", "x": 11, "y": 4, "float": True, "dialogue": "unfinished"},
        {"type": "inspect", "id": "sketch_tree", "sprite": "sketch_tree", "solid": True, "x": 6, "y": 5, "dialogue": "looks_hollow/tree"},
        {"type": "inspect", "id": "dev_note", "sprite": "note", "solid": False, "x": 9, "y": 7, "dialogue": "looks_hollow/note"},
        {"type": "item", "id": "hollow_shard", "sprite": "shard", "x": 16, "y": 3, "text": "A shard of someone's memory, alone on its own little island. It hums your name.",
         "do": {"secret": "hollow", "achievement": "secret_hollow", "give": {"memory_tonic": 1}}},
    ],
}


def validate(map_id, m):
    errors = []
    rows = m["tiles"]
    w = len(rows[0])
    for i, r in enumerate(rows):
        if len(r) != w:
            errors.append(f"row {i} width {len(r)} != {w}: {r}")
    h = len(rows)

    def tile(x, y):
        if 0 <= y < h and 0 <= x < len(rows[y]):
            return rows[y][x]
        return "#"

    def walkable(x, y):
        return tile(x, y) not in SOLID

    for name, sp in m.get("spawns", {}).items():
        if not walkable(sp[0], sp[1]):
            errors.append(f"spawn {name} at {sp[:2]} on solid '{tile(sp[0], sp[1])}'")
    for e in m.get("entities", []):
        if e["type"] in ("inspect", "blocker"):
            continue
        if not walkable(e["x"], e["y"]):
            errors.append(f"entity {e.get('id')} at ({e['x']},{e['y']}) on solid '{tile(e['x'], e['y'])}'")
    for ex in m.get("exits", []):
        x, y, ew, eh = ex["rect"]
        if not any(walkable(x + i, y + j) for i in range(ew) for j in range(eh)):
            errors.append(f"exit to {ex['to']} has no walkable tile")
        if ex["to"] not in MAPS:
            errors.append(f"exit to unknown map {ex['to']}")
        elif ex.get("spawn", "start") not in MAPS[ex["to"]].get("spawns", {}):
            errors.append(f"exit to {ex['to']} uses unknown spawn {ex.get('spawn')}")

    # Reachability: flood-fill from the first spawn, treating blocking
    # entities (NPCs, signs, lanterns, stones) as walls but ignoring blockers
    # (they open later). Everything must be reachable or adjacent-reachable.
    blocking = {(e["x"], e["y"]) for e in m.get("entities", []) if e["type"] in ("npc", "sign", "save", "stone") or (e["type"] == "inspect" and e.get("solid"))}
    first = next(iter(m["spawns"].values()))
    seen, stack = set(), [(first[0], first[1])]
    while stack:
        x, y = stack.pop()
        if (x, y) in seen or not walkable(x, y) or (x, y) in blocking:
            continue
        seen.add((x, y))
        stack += [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]

    def near(x, y):
        return any(p in seen for p in [(x, y), (x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)])

    for e in m.get("entities", []):
        if not near(e["x"], e["y"]):
            errors.append(f"entity {e.get('id')} unreachable")
    for name, sp in m["spawns"].items():
        if not near(sp[0], sp[1]):
            errors.append(f"spawn {name} unreachable")
    return errors


def main():
    os.makedirs(ROOT, exist_ok=True)
    bad = False
    for map_id, m in MAPS.items():
        errs = validate(map_id, m)
        for e in errs:
            print(f"[{map_id}] {e}")
        bad = bad or bool(errs)
        with open(os.path.join(ROOT, map_id + ".json"), "w") as f:
            json.dump(m, f, indent="\t")
    print("maps:", ", ".join(MAPS), "-> FAILED" if bad else "-> OK")
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
