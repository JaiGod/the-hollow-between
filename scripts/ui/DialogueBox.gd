extends Control
## Branching dialogue: typewriter text with natural pauses, portraits with
## emotions, per-character voices, choices, conditions and effects.
## Conversation format: docs/STORY_DESIGN.md → "Writing dialogue".

const SpriteLib = preload("res://scripts/art/SpriteLib.gd")
const UITheme = preload("res://scripts/ui/UITheme.gd")

signal finished

## Which voice "instrument" each speaker uses (see AudioManager.VOICES).
const VOICE_KIND := {
	"": "narrator", "Echo": "soft", "Pip": "soft", "The Archivist": "low",
	"Clockmaker": "low", "The Clockmaker": "low", "The Unfinished": "sketch",
	"???": "soft",
}
## Pauses after punctuation, in seconds. This is most of what makes text
## feel spoken rather than printed.
const PAUSES := {".": 0.22, "!": 0.22, "?": 0.24, ",": 0.1, ";": 0.12, ":": 0.12, "-": 0.06}

const BOX_BOTTOM := Vector2(16, 248)
const BOX_TOP := Vector2(16, 10)

var conv: Dictionary = {}
var conv_id: String = ""
var node: Dictionary = {}
var pages: Array = []
var page_i: int = 0
var on_done: Callable
var typing: bool = false
var wait_t: float = 0.0
var plain: String = ""
var choices: Array = []
var choice_i: int = 0
var pending_battle: Dictionary = {}
var pending_event: String = ""
var active: bool = false
var main  # set by Main; receives dialogue "event" hooks
var voice_pitch: float = 1.0
var voice_kind: String = "default"
var portrait_name: String = ""
var shake_t: float = 0.0
var at_top: bool = false

var box: PanelContainer
var portrait: TextureRect
var name_label: Label
var text_label: RichTextLabel
var choice_box: VBoxContainer
var arrow: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UITheme.theme()
	box = PanelContainer.new()
	box.position = BOX_BOTTOM
	box.size = Vector2(608, 102)
	box.custom_minimum_size = Vector2(608, 102)
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	box.gui_input.connect(_on_box_input)
	add_child(box)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	box.add_child(h)
	portrait = TextureRect.new()
	portrait.custom_minimum_size = Vector2(64, 80)
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	h.add_child(portrait)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 0)
	h.add_child(v)
	name_label = UITheme.label("", 16, UITheme.GOLD)
	v.add_child(name_label)
	text_label = RichTextLabel.new()
	text_label.bbcode_enabled = true
	text_label.fit_content = false
	text_label.scroll_active = false
	text_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text_label.custom_minimum_size = Vector2(480, 60)
	text_label.add_theme_constant_override("line_separation", 2)
	v.add_child(text_label)
	arrow = UITheme.label("v", 16, UITheme.ACCENT)
	add_child(arrow)
	choice_box = VBoxContainer.new()
	choice_box.add_theme_constant_override("separation", 4)
	add_child(choice_box)
	hide()


func start(conversation_id: String, done: Callable = Callable()) -> void:
	conv_id = conversation_id
	conv = DB.dialogue(conversation_id)
	on_done = done
	pending_battle = {}
	pending_event = ""
	if conv.is_empty():
		active = true  # so _finish still runs the callback cleanly
		_finish()
		return
	_open()
	Events.dialogue_started.emit(conversation_id)
	_goto(conv.get("start", "start"))


func start_lines(lines: Array, done: Callable = Callable(), speaker: String = "") -> void:
	conv_id = "_inline"
	conv = {"nodes": {"start": {"speaker": speaker, "text": lines}}}
	on_done = done
	pending_battle = {}
	pending_event = ""
	_open()
	_goto("start")


func _open() -> void:
	active = true
	# Like a good comic, never cover the person you're looking at: if the
	# player stands in the lower part of the screen, the box goes on top.
	at_top = false
	if main and main.overworld and main.overworld.player and main.overworld.is_inside_tree():
		var sy: float = main.overworld.player.get_global_transform_with_canvas().origin.y
		at_top = sy > 230.0
	box.position = BOX_TOP if at_top else BOX_BOTTOM
	show()


func _goto(node_id: String) -> void:
	if node_id == "" or node_id == "end" or not conv.get("nodes", {}).has(node_id):
		_finish()
		return
	node = conv["nodes"][node_id]
	if node.has("branch"):
		for b in node["branch"]:
			if GameState.check(b.get("if", "")):
				_goto(b.get("next", ""))
				return
		_finish()
		return
	if node.has("if") and not GameState.check(node["if"]):
		_goto(node.get("else", node.get("next", "")))
		return
	var txt = node.get("text", "")
	pages = txt if txt is Array else [txt]
	page_i = 0
	if pages.is_empty() or (pages.size() == 1 and pages[0] == ""):
		_after_pages()
		return
	var speaker: String = node.get("speaker", "")
	name_label.text = GameState.format_text(speaker)
	name_label.visible = speaker != ""
	var base: String = node.get("portrait", conv.get("portraits", {}).get(speaker, speaker.to_lower().replace("the ", "").replace(" ", "_")))
	var emo: String = node.get("emotion", "")
	portrait_name = base + "_" + emo if emo != "" and SpriteLib.has(base + "_" + emo) else base
	portrait.texture = SpriteLib.texture(portrait_name) if speaker != "" and SpriteLib.has(portrait_name) else null
	portrait.visible = portrait.texture != null
	voice_pitch = float(conv.get("voices", {}).get(speaker, 0.9 + float(absi(speaker.hash()) % 40) / 100.0))
	voice_kind = VOICE_KIND.get(speaker, "warm")
	if node.get("fx", "") == "shake":
		shake_t = 0.35
	if node.get("fx", "") == "quiet":
		AudioManager.duck_music(10.0, 3.0)
	_show_page()


func _show_page() -> void:
	choice_box.hide()
	var narration := str(node.get("speaker", "")) == ""
	var t := GameState.format_text(str(pages[page_i]))
	text_label.text = ("[color=#d8ccb0]%s[/color]" % t) if narration else t
	plain = text_label.get_parsed_text()
	text_label.visible_characters = 0
	typing = true
	wait_t = 0.0
	arrow.hide()


func _process(delta: float) -> void:
	if not active:
		return
	if shake_t > 0.0:
		shake_t = maxf(0.0, shake_t - delta)
		var base_pos := BOX_TOP if at_top else BOX_BOTTOM
		box.position = base_pos + Vector2(round(randf_range(-2, 2)), 0) * (1.0 if shake_t > 0.0 else 0.0)
	if typing:
		wait_t -= delta
		var speed := 45.0 * float(SaveManager.setting("text_speed", 1.0))
		while typing and wait_t <= 0.0:
			var n := text_label.visible_characters
			if n >= plain.length():
				_end_typing()
				break
			var ch := plain[n]
			text_label.visible_characters = n + 1
			wait_t += 1.0 / speed
			if ch != " " and n % 2 == 0:
				AudioManager.voice(voice_kind, voice_pitch)
			# pause after punctuation, but not inside "..." until its end
			var next := plain[n + 1] if n + 1 < plain.length() else " "
			if PAUSES.has(ch) and (next == " " or next == "\n"):
				wait_t += float(PAUSES[ch]) / float(SaveManager.setting("text_speed", 1.0))
		# Portrait "talks": a one-pixel bob while text is coming out.
		portrait.position.y = -1.0 if typing and int(Time.get_ticks_msec() / 110) % 2 == 0 else 0.0
	else:
		arrow.position = box.position + Vector2(586, 78)
		arrow.modulate.a = 1.0 if int(Time.get_ticks_msec() / 400) % 2 == 0 else 0.4


func _end_typing() -> void:
	typing = false
	portrait.position.y = 0.0
	text_label.visible_characters = -1
	if page_i == pages.size() - 1 and node.has("choices"):
		_show_choices()
	else:
		arrow.show()


func _show_choices() -> void:
	for c in choice_box.get_children():
		choice_box.remove_child(c)
		c.queue_free()
	choices = []
	for c in node["choices"]:
		if GameState.check(c.get("if", "")):
			choices.append(c)
	if choices.is_empty():
		_after_pages()
		return
	choice_i = 0
	for i in choices.size():
		var b := Button.new()
		b.text = GameState.format_text(choices[i]["text"])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_pick_choice.bind(i))
		b.mouse_entered.connect(func(): choice_i = i; _refresh_choices())
		choice_box.add_child(b)
	var y := (box.position.y + box.size.y + 6) if at_top else (box.position.y - 6 - choices.size() * 30)
	choice_box.position = Vector2(624 - 300, y)
	choice_box.size = Vector2(300, 0)
	choice_box.show()
	_refresh_choices()


func _refresh_choices() -> void:
	for i in choice_box.get_child_count():
		var b: Button = choice_box.get_child(i)
		b.add_theme_color_override("font_color", UITheme.GOLD if i == choice_i else Color.WHITE)
		b.text = ("> " if i == choice_i else "  ") + GameState.format_text(choices[i]["text"])


func _pick_choice(i: int) -> void:
	if i >= choices.size():
		return
	var c: Dictionary = choices[i]
	AudioManager.play_sfx("select")
	choice_box.hide()
	if c.has("do"):
		GameState.apply_effects(c["do"])
	if c.has("battle"):
		pending_battle = {"enemy": c["battle"], "id": c.get("battle_id", "")}
	_goto(c.get("next", ""))


func _after_pages() -> void:
	if node.has("do"):
		GameState.apply_effects(node["do"])
	if node.has("sfx"):
		AudioManager.play_sfx(node["sfx"])
	if node.has("battle"):
		pending_battle = {"enemy": node["battle"], "id": node.get("battle_id", "")}
	if node.has("event"):
		pending_event = node["event"]
	_goto(node.get("next", ""))


func _advance() -> void:
	if typing:
		_end_typing()
		return
	if choice_box.visible:
		_pick_choice(choice_i)
		return
	if page_i < pages.size() - 1:
		page_i += 1
		_show_page()
	else:
		_after_pages()


func _finish() -> void:
	var was_active := active
	active = false
	typing = false
	hide()
	if was_active:
		Events.dialogue_finished.emit(conv_id)
	finished.emit()
	var cb := on_done
	on_done = Callable()
	if cb.is_valid():
		cb.call()
	if not pending_event.is_empty():
		var ev := pending_event
		pending_event = ""
		if main:
			main.handle_event(ev)
	if not pending_battle.is_empty():
		var pb := pending_battle
		pending_battle = {}
		Events.battle_requested.emit(pb["enemy"], {"entity_id": pb["id"]})


func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if event.is_action_pressed("confirm"):
		_advance()
	elif event.is_action_pressed("cancel") and typing:
		_end_typing()
	elif choice_box.visible and event.is_action_pressed("move_up"):
		choice_i = (choice_i - 1 + choices.size()) % choices.size()
		AudioManager.play_sfx("move")
		_refresh_choices()
	elif choice_box.visible and event.is_action_pressed("move_down"):
		choice_i = (choice_i + 1) % choices.size()
		AudioManager.play_sfx("move")
		_refresh_choices()
	else:
		return
	get_viewport().set_input_as_handled()


func _on_box_input(event: InputEvent) -> void:
	if active and ((event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed)):
		if not choice_box.visible:
			_advance()
