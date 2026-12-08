extends SceneTree
## Dev tool: bakes every map to PNG so tile art can be reviewed without
## running the game.  godot --headless --path . -s tools/bake_preview.gd -- <out_dir>
const TileBaker = preload("res://scripts/art/TileBaker.gd")

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "user://map_previews"
	DirAccess.make_dir_recursive_absolute(out)
	for f in DirAccess.get_files_at("res://data/maps"):
		var m = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/" + f))
		var img: Image = TileBaker.bake_image(m["tiles"])
		img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
		img.save_png(out.path_join(f.get_basename() + ".png"))
		print("baked ", f)
	quit()
