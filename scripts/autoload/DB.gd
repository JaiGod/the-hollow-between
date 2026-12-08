extends Node
## Read-only game database. All content (enemies, maps, dialogue, quests,
## companions, talents, items, endings) is JSON under res://data so writers
## and designers can add content without touching code.

var enemies: Dictionary = {}
var quests: Dictionary = {}
var companions: Dictionary = {}
var talents: Dictionary = {}
var items: Dictionary = {}
var endings: Dictionary = {}
var _maps: Dictionary = {}
var _dialogue: Dictionary = {}


func _ready() -> void:
	enemies = load_json("res://data/enemies.json")
	quests = load_json("res://data/quests.json")
	companions = load_json("res://data/companions.json")
	talents = load_json("res://data/talents.json")
	items = load_json("res://data/items.json")
	endings = load_json("res://data/endings.json")


func load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("DB: missing file " + path)
		return {}
	var text := FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("DB: could not parse " + path)
		return {}
	return parsed


func map(map_id: String) -> Dictionary:
	if not _maps.has(map_id):
		_maps[map_id] = load_json("res://data/maps/%s.json" % map_id)
	return _maps[map_id]


func dialogue(conversation_id: String) -> Dictionary:
	## "pip" loads data/dialogue/pip.json. "looks_village/clock" loads the
	## "clock" conversation from data/dialogue/looks_village.json, which keeps
	## the many short inspect/banter scenes of one area in one file.
	if _dialogue.has(conversation_id):
		return _dialogue[conversation_id]
	var conv: Dictionary = {}
	if conversation_id.contains("/"):
		var file := conversation_id.get_slice("/", 0)
		var key := conversation_id.get_slice("/", 1)
		var path := "res://data/dialogue/%s.json" % file
		if FileAccess.file_exists(path):
			var group: Dictionary = load_json(path)
			conv = group.get(key, {})
			if not conv.is_empty():
				# Shared portraits/voices for the whole file.
				for k in ["portraits", "voices"]:
					if group.has(k) and not conv.has(k):
						conv[k] = group[k]
	elif FileAccess.file_exists("res://data/dialogue/%s.json" % conversation_id):
		conv = load_json("res://data/dialogue/%s.json" % conversation_id)
	if conv.is_empty():
		push_warning("Dialogue not found: " + conversation_id)
	_dialogue[conversation_id] = conv
	return conv


func dialogue_ids() -> Array:
	## Every conversation id, including the ones inside grouped files.
	var out: Array = []
	for f in DirAccess.get_files_at("res://data/dialogue"):
		if not f.ends_with(".json"):
			continue
		var id := f.get_basename()
		var d: Dictionary = load_json("res://data/dialogue/" + f)
		if d.has("nodes"):
			out.append(id)
		else:
			for k in d:
				if d[k] is Dictionary and d[k].has("nodes"):
					out.append(id + "/" + k)
	return out


func enemy(enemy_id: String) -> Dictionary:
	return enemies.get(enemy_id, {})
