extends SceneTree

# 各部屋を単独で load+instantiate し、TileMapLayer が TileSet に存在しない
# タイル座標を参照していないか検査する（GUT 失敗時のエンジンエラーの部屋特定用）。

var _paths: Array[String] = []

func _init() -> void:
	_collect("res://levels/rooms", _paths)
	_paths.sort()
	print("ROOMS_FOUND=", _paths.size())
	for p in _paths:
		print("ROOM_START ", p)
		var scene: PackedScene = load(p)
		var inst: Node = scene.instantiate()
		var missing := {}
		for n in _walk(inst):
			var tml := n as TileMapLayer
			if tml == null:
				continue
			var ts: TileSet = tml.tile_set
			if ts == null:
				continue
			for c in tml.get_used_cells():
				var sid: int = tml.get_cell_source_id(c)
				if sid < 0:
					continue
				var src: TileSetSource = ts.get_source(sid)
				if src == null:
					continue
				var ac: Vector2i = tml.get_cell_atlas_coords(c)
				var ok := false
				if src is TileSetAtlasSource:
					ok = (src as TileSetAtlasSource).has_tile(ac)
				else:
					ok = true
				if not ok:
					var key := "%s src=%d atlas=(%d, %d) alt=%d" % [_node_path(n), sid, ac.x, ac.y, tml.get_cell_alternative_tile(c)]
					if not missing.has(key):
						missing[key] = 0
					missing[key] += 1
		for k in missing:
			print("  MISSING x%d  %s" % [missing[k], k])
		inst.free()
		print("ROOM_END ", p)
	print("ALL_DONE")
	quit(0)

func _walk(n: Node) -> Array:
	var out := [n]
	for c in n.get_children():
		out.append_array(_walk(c))
	return out

func _node_path(n: Node) -> String:
	var parts: Array[String] = []
	var cur: Node = n
	while cur != null:
		parts.push_front(str(cur.name))
		cur = cur.get_parent()
	return "/".join(parts)

func _collect(dir: String, out: Array[String]) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".tscn"):
			out.append(dir + "/" + f)
	for d in DirAccess.get_directories_at(dir):
		_collect(dir + "/" + d, out)
