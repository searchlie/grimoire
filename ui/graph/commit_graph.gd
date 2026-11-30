## ポーズメニューのコミットグラフ。仕様: docs/commit_graph.md
##
## 表示と選択だけを担当し、Store は操作しない。
## 戻る先が決まったら commit_selected、gc が確定したら gc_requested、
## もう一方のブランチの削除が確定したら delete_branch_requested を出す。
class_name CommitGraph
extends Control

signal commit_selected(cid: int)
signal gc_requested
signal delete_branch_requested
## フォーカス（＝選択）が cid に移った
signal commit_focused(cid: int)
## フォーカスがノードから外れた（下のボタンへ移った）。選択中のノードはない
signal commit_unfocused
signal title_requested

const COL_W := 56.0
const LANE_H := 48.0
const NODE_R := 10.0
const MARGIN := Vector2(48, 40)
const ARROW_LEN := 9.0
const ARROW_HALF_W := 5.0
const EDGE_W := 3.0
const SCROLL_TIME := 0.2
const WHEEL_STEP := 60.0
const ROOM_HEADER_H := 24.0  ## 部屋の見出しの帯の高さ
const ROOM_BAND_COLORS: Array[Color] = [Color(1, 1, 1, 0.14), Color(0, 0, 0, 0.25)]
const ROOM_HEADER_COLOR := Color(1, 1, 1, 0.85)
const ROOM_BORDER_COLOR := Color(1, 1, 1, 0.35)

const RUBY_COLOR := Color(1.0, 0.3, 0.3)
const SAPPHIRE_COLOR := Color(0.35, 0.5, 1.0)
const AMETHYST_COLOR := Color(0.75, 0.4, 1.0)
const PLAIN_COLOR := Color(1, 1, 1)
const ORPHAN_COLOR := Color(0.6, 0.6, 0.6, 0.35)
## 今の 2 本のブランチの分岐点（LCA）に付ける菱形。ゲーム中の LCA のアメジストと同じ色
const LCA_COLOR := AMETHYST_COLOR
const LCA_R := NODE_R + 7.0  ## 菱形の中心から頂点まで
const LCA_W := 2.0
## 分岐点の先読み（_add_lca_marker / _update_preview）
var _lca_cid := -1
var _preview_cid := -1
var _preview: Control

const Merge = preload("res://addons/pmap/merge.gd")

## 分類ごとのノードの色（BOTH は左右に塗り分けるのでここにはない）
const CLASS_COLORS := {
	CommitGraphClassify.RUBY: RUBY_COLOR,
	CommitGraphClassify.SAPPHIRE: SAPPHIRE_COLOR,
	CommitGraphClassify.AMETHYST: AMETHYST_COLOR,
	CommitGraphClassify.REACHABLE: PLAIN_COLOR,
	CommitGraphClassify.ORPHAN: ORPHAN_COLOR,
}

var _scroll: ScrollContainer
var _canvas: Control
var _detail: Label
var _var_table: VarTable
var _confirm_gc: ConfirmationDialog
var _delete_button: Button
var _show_button: Button  # 変数表の開閉。状態はメニューを閉じても保持する
var _confirm_delete: ConfirmationDialog

var _store: Store
var _current_branch := ""
var _layout := {}   # cid → Vector2i(列, レーン)
var _classes := {}  # cid → 分類
var _buttons := {}  # cid → Button
var _dots := {}     # cid → ノードの丸を描く Control（点滅対象）
var _room_bands: Array[Dictionary] = []  # {from_col, to_col, label} 同じ部屋が続く列の範囲
var _focused_cid := -1
var _focus_frame := -1  # フォーカスが移ったフレーム（クリック1回目を見分ける）
var _press_armed := false  # このボタン押下がロードとして有効か
var _scroll_tween: Tween
var _blink_tween: Tween
var _dragging := false
var _lang_button: Button
var _confirm_title: ConfirmationDialog


func _ready() -> void:
	var vbox := VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(vbox)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.follow_focus = false  # 自前で滑らかに追う
	_scroll.gui_input.connect(_on_scroll_gui_input)
	# スクロールバーがキーボードフォーカスを奪わないようにする（移動はノード間だけ）
	_scroll.get_h_scroll_bar().focus_mode = Control.FOCUS_NONE
	_scroll.get_v_scroll_bar().focus_mode = Control.FOCUS_NONE
	vbox.add_child(_scroll)

	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_PASS
	_canvas.draw.connect(_draw_edges)
	_scroll.add_child(_canvas)

	# 下半分：選択中のコミットの変数表
	_var_table = VarTable.new()
	_var_table.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_var_table.visible = false  # 普段はグラフを画面いっぱいに見せる
	vbox.add_child(_var_table)

	var bottom := HBoxContainer.new()
	vbox.add_child(bottom)
	_detail = Label.new()
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(_detail)
	_show_button = Button.new()
	_show_button.text = "show"
	_show_button.pressed.connect(_toggle_var_table)
	bottom.add_child(_show_button)
	var gc_button := Button.new()
	gc_button.text = "GC"
	gc_button.pressed.connect(func() -> void: _confirm_gc.popup_centered())
	bottom.add_child(gc_button)
	_delete_button = Button.new()
	_delete_button.pressed.connect(func() -> void: _confirm_delete.popup_centered())
	bottom.add_child(_delete_button)
	# 言語の切り替え。ボタンには切り替え先の言語名を出す。show / GC と同じくキーボードでもフォーカスできる
	_lang_button = Button.new()
	_lang_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_lang_button.pressed.connect(func() -> void:
		Lang.toggle()
		_update_lang_button()
		if _store:
			_update_delete_button(_store.list_branches()))
	bottom.add_child(_lang_button)
	_update_lang_button()
	# タイトル画面に戻る（確認ダイアログで OK）
	var title_button := Button.new()
	title_button.text = "Title"
	title_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	title_button.pressed.connect(func() -> void: _confirm_title.popup_centered())
	bottom.add_child(title_button)

	_confirm_gc = ConfirmationDialog.new()
	# dialog_text は翻訳キーとして自動で訳される。英語は i18n/en.po
	_confirm_gc.dialog_text = "閉じた扉の先に残った、半透明のコミットを削除しますか？\n（元に戻せません）"
	_confirm_gc.confirmed.connect(func() -> void: gc_requested.emit())
	add_child(_confirm_gc)

	_confirm_title = ConfirmationDialog.new()
	_confirm_title.dialog_text = "タイトル画面に戻ります。コミットされていない状況は消えますが、\nよろしいですか？"
	_confirm_title.confirmed.connect(func() -> void: title_requested.emit())
	add_child(_confirm_title)

	_confirm_delete = ConfirmationDialog.new()
	_confirm_delete.confirmed.connect(func() -> void: delete_branch_requested.emit())
	add_child(_confirm_delete)


## Store の内容でグラフを作り直し、現在のブランチの先頭を中央に表示する。
func refresh(store: Store, current_branch: String) -> void:
	_store = store
	_current_branch = current_branch
	_layout = CommitGraphLayout.compute(store.commits)
	_classes = CommitGraphClassify.classify(store.commits, store.list_branches())

	for child in _canvas.get_children():
		child.queue_free()
	_buttons.clear()
	_dots.clear()
	_focused_cid = -1
	_var_table.show_vars(null)

	var max_cell := Vector2i.ZERO
	for cid: int in _layout:
		var cell: Vector2i = _layout[cid]
		max_cell = max_cell.max(cell)
		var button := _make_node_button(cid)
		_canvas.add_child(button)
		_buttons[cid] = button
	_canvas.custom_minimum_size = _cell_pos(max_cell) + MARGIN

	_room_bands = _compute_room_bands()
	_add_room_headers()
	_add_branch_labels()
	_add_lca_marker()
	_canvas.queue_redraw()
	_update_delete_button(store.list_branches())
	_update_lang_button()

	var branches := store.list_branches()
	if branches.has(current_branch):
		var head_cid: int = branches[current_branch]
		_start_blink(_dots[head_cid])
		_buttons[head_cid].grab_focus.call_deferred()


## 変数表を開閉する。グラフの高さが変わるので、フォーカス中のノードを中央に戻す
func _toggle_var_table() -> void:
	_var_table.visible = not _var_table.visible
	_show_button.text = "hide" if _var_table.visible else "show"
	if not _buttons.has(_focused_cid):
		return
	var node: Control = _buttons[_focused_cid]
	node.grab_focus()  # ボタンに移ったフォーカスをグラフへ戻す
	await get_tree().process_frame  # レイアウト更新後の _scroll.size で計算する
	_scroll_to_center(node)


## 言語ボタンには切り替え先の言語名を出す
func _update_lang_button() -> void:
	_lang_button.text = "English" if Lang.is_ja() else "日本語"


## 分岐しているときだけ、もう一方のブランチの削除を出す
func _update_delete_button(branches: Dictionary) -> void:
	var other := ""
	for name: String in branches:
		if name != _current_branch:
			other = name
	_delete_button.visible = branches.size() == 2 and other != ""
	if not _delete_button.visible:
		return
	_delete_button.text = tr("{branch} を削除").format({branch = other})
	_confirm_delete.dialog_text = tr("{branch} のブランチを削除しますか？\n（そのコミットは GC までは残ります）").format({branch = other})


func _make_node_button(cid: int) -> Button:
	# ボタン自体は透明にし、丸は子の dot に描く（左右の塗り分けと点滅のため）
	var button := Button.new()
	# Godot 4.6 はマウスで移ったフォーカスの focus スタイルを描かないので、
	# 選択中の輪は focus ではなく normal 等の差し替えで出す（_set_selected_style）
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_set_selected_style(button, false)
	button.size = Vector2.ONE * NODE_R * 2
	var dot := Control.new()
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.size = button.size
	dot.draw.connect(_draw_dot.bind(dot, _classes[cid]))
	button.add_child(dot)
	_dots[cid] = dot
	button.position = _cell_pos(_layout[cid]) - Vector2.ONE * NODE_R
	button.focus_entered.connect(_on_node_focused.bind(cid))
	button.focus_exited.connect(_on_node_focus_exited.bind(cid))
	button.button_down.connect(_on_node_down.bind(cid))
	button.pressed.connect(_on_node_pressed)
	return button


func _set_selected_style(button: Button, selected: bool) -> void:
	# 選択中の輪は今のブランチの色（位置の印のフォーカスの + と揃える）
	var base: StyleBox = _ring(branch_color(_current_branch)) if selected else StyleBoxEmpty.new()
	button.add_theme_stylebox_override("normal", base)
	button.add_theme_stylebox_override("pressed", base)
	button.add_theme_stylebox_override("hover", base if selected else _ring(Color(1, 1, 1, 0.5)))


## ブランチの色
static func branch_color(branch: String) -> Color:
	match branch:
		"ruby": return RUBY_COLOR
		"sapphire": return SAPPHIRE_COLOR
	return AMETHYST_COLOR


## ノードの外側に出る輪（選択・ホバー表示）
func _ring(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.draw_center = false
	box.set_corner_radius_all(int(NODE_R) + 3)
	box.set_border_width_all(3)
	box.border_color = color
	box.set_expand_margin_all(3)
	return box


## ノードの丸。両方のブランチが指すコミットは左を赤、右を青に塗り分ける。
func _draw_dot(dot: Control, cls: String) -> void:
	var center := Vector2.ONE * NODE_R
	if cls == CommitGraphClassify.BOTH:
		dot.draw_colored_polygon(_half_disc(center, PI / 2.0), RUBY_COLOR)
		dot.draw_colored_polygon(_half_disc(center, -PI / 2.0), SAPPHIRE_COLOR)
	else:
		dot.draw_circle(center, NODE_R, CLASS_COLORS[cls], true, -1.0, true)


## start から反時計回りに半周する半円（start = PI/2 なら左半分）
func _half_disc(center: Vector2, start: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 17:
		points.append(center + Vector2.from_angle(start + PI * i / 16.0) * NODE_R)
	return points


func _add_branch_labels() -> void:
	var by_head := {}  # cid → [ブランチ名]
	var branches := _store.list_branches()
	for name: String in branches:
		by_head.get_or_add(branches[name], []).append(name)
	for cid: int in by_head:
		var names: Array = by_head[cid]
		names.sort()  # ruby → sapphire の順（丸の左＝赤、右＝青とそろう）
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for name: String in names:
			var label := Label.new()
			label.text = name
			label.add_theme_color_override("font_color", CLASS_COLORS.get(name, PLAIN_COLOR))
			label.add_theme_font_size_override("font_size", 16)
			label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(label)
		_canvas.add_child(row)
		# 1つならノードの真上に中央ぞろえ、2つなら2つの境界をノードの真上に置く
		var row_size := row.get_combined_minimum_size()
		var anchor_x := row_size.x / 2.0
		if names.size() == 2:
			var first: Label = row.get_child(0)
			anchor_x = first.get_combined_minimum_size().x + row.get_theme_constant("separation") / 2.0
		row.position = _cell_pos(_layout[cid]) + Vector2(-anchor_x, -NODE_R - 4 - row_size.y)


## ruby と sapphire の分岐点（LCA）のコミットを菱形で囲み、下に「分岐点」と出す。
## グラフで片方のブランチを動かすと分岐点も移ることを、目で確かめられるようにする
func _add_lca_marker() -> void:
	_lca_cid = -1
	_preview = null
	var branches := _store.list_branches()
	if not (branches.has("ruby") and branches.has("sapphire")):
		return
	var cid: int = Merge.find_lca(_store, branches["ruby"], branches["sapphire"])
	if not _layout.has(cid):
		return
	_lca_cid = cid
	# 選んだコミットへ戻したときの分岐点（破線の菱形）
	# 大きさはグラフ全体にする。Control は自分の矩形が画面の外だと描かれないので、大きさ 0 で左上に置くと、
	# 右へスクロールしたときに菱形ごと消える
	_preview = Control.new()
	_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview.size = _canvas.custom_minimum_size.max(_canvas.size)
	# 作り直した直後に古い _preview の draw が来ても、その古いほうに描く（_preview は新しいほうを指している）
	_preview.draw.connect(_draw_preview.bind(_preview))
	_canvas.add_child(_preview)
	var center := _cell_pos(_layout[cid])
	var marker := Control.new()
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marker.position = center
	marker.draw.connect(func() -> void:
		var pts := PackedVector2Array([Vector2(0, -LCA_R), Vector2(LCA_R, 0), Vector2(0, LCA_R), Vector2(-LCA_R, 0), Vector2(0, -LCA_R)])
		marker.draw_polyline(pts, LCA_COLOR, LCA_W, true))
	_canvas.add_child(marker)
	var label := Label.new()
	label.text = "分岐点"
	label.add_theme_color_override("font_color", LCA_COLOR)
	label.add_theme_font_size_override("font_size", 16)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(label)
	var label_size := label.get_combined_minimum_size()
	label.position = center + Vector2(-label_size.x / 2.0, LCA_R + 2)


## フォーカス中のコミットへ今のブランチを戻したら、分岐点はどこへ移るか
func _update_preview() -> void:
	_preview_cid = -1
	if _preview == null or not is_instance_valid(_preview):
		return
	var branches := _store.list_branches()
	var other := "sapphire" if _current_branch == "ruby" else "ruby"
	if _focused_cid >= 0 and branches.has(other) and _focused_cid != branches.get(_current_branch, -1):
		var cid: int = Merge.find_lca(_store, _focused_cid, branches[other])
		if cid != _lca_cid and _layout.has(cid):
			_preview_cid = cid
	_preview.queue_redraw()


func _draw_preview(target: Control) -> void:
	if _preview_cid < 0 or target != _preview:
		return
	# 移り先を破線の菱形で囲むだけ（今の分岐点から線は引かない。画面が混み合うため）
	var to := _cell_pos(_layout[_preview_cid])
	var r := LCA_R + 3.0
	var pts := PackedVector2Array([Vector2(0, -r), Vector2(r, 0), Vector2(0, r), Vector2(-r, 0), Vector2(0, -r)])
	for i in 4:
		target.draw_dashed_line(to + pts[i], to + pts[i + 1], LCA_COLOR, LCA_W, 4.0)


func _cell_pos(cell: Vector2i) -> Vector2:
	return MARGIN + Vector2(cell.x * COL_W, ROOM_HEADER_H + cell.y * LANE_H)


# --- 部屋の見出しと背景 -------------------------------------------------------

## 列の順に見て、同じ部屋のコミットが続く範囲をまとめる
func _compute_room_bands() -> Array[Dictionary]:
	var by_col := {}  # 列 → 部屋の表示名
	for cid: int in _layout:
		var room_path: String = _store.checkout_commit(cid).value.get_value("player/room", "")
		by_col[_layout[cid].x] = Room.id_for_path(room_path)
	var bands: Array[Dictionary] = []
	var cols: Array = by_col.keys()
	cols.sort()
	for col: int in cols:
		if not bands.is_empty() and bands[-1].label == by_col[col] and bands[-1].to_col == col - 1:
			bands[-1].to_col = col
		else:
			bands.append({"from_col": col, "to_col": col, "label": by_col[col]})
	return bands




func _band_rect(band: Dictionary) -> Rect2:
	var left := _cell_pos(Vector2i(band.from_col, 0)).x - COL_W / 2.0
	var right := _cell_pos(Vector2i(band.to_col, 0)).x + COL_W / 2.0
	return Rect2(left, 0, right - left, maxf(_canvas.size.y, _canvas.custom_minimum_size.y))


func _add_room_headers() -> void:
	for band: Dictionary in _room_bands:
		var rect := _band_rect(band)
		var label := Label.new()
		label.text = band.label
		label.add_theme_color_override("font_color", ROOM_HEADER_COLOR)
		label.add_theme_font_size_override("font_size", 14)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.clip_text = true
		label.position = Vector2(rect.position.x + 4, 2)
		label.size = Vector2(rect.size.x - 4, ROOM_HEADER_H)
		_canvas.add_child(label)


# --- 矢印の描画 ---------------------------------------------------------------

func _draw_edges() -> void:
	for i in _room_bands.size():
		var rect := _band_rect(_room_bands[i])
		_canvas.draw_rect(rect, ROOM_BAND_COLORS[i % ROOM_BAND_COLORS.size()])
		if i > 0:  # 部屋の境目の縦線
			_canvas.draw_line(rect.position, rect.position + Vector2(0, rect.size.y), ROOM_BORDER_COLOR, 1.0)
	for cid: int in _layout:
		var parents: Array = _store.commits[cid].parents
		# 線は置き去りならグレー、それ以外は白（ブランチの色は先頭ノードだけ）
		var color := ORPHAN_COLOR if _classes[cid] == CommitGraphClassify.ORPHAN else PLAIN_COLOR
		for i in parents.size():
			if not _layout.has(parents[i]):
				continue
			var points := _edge_points(_cell_pos(_layout[parents[i]]), _cell_pos(_layout[cid]), i > 0)
			_canvas.draw_polyline(points, color, EDGE_W, true)
			_draw_arrow_head(points, color)


## 親 → 子の折れ線。枝分かれは親の直後で、マージは子の直前でレーンを移る。
func _edge_points(from: Vector2, to: Vector2, is_merge: bool) -> PackedVector2Array:
	var start := from + Vector2(NODE_R, 0)
	var end := to - Vector2(NODE_R + ARROW_LEN, 0)
	if is_equal_approx(from.y, to.y):
		return PackedVector2Array([start, end])
	var curve_from := start if not is_merge else Vector2(to.x - COL_W, from.y)
	var curve_to := Vector2(curve_from.x + COL_W - NODE_R * 2, to.y)
	var points := PackedVector2Array()
	if is_merge:
		points.append(start)
	points.append_array(_s_curve(curve_from, curve_to))
	points.append(end)
	return points


func _s_curve(a: Vector2, b: Vector2) -> PackedVector2Array:
	var mid_x := (a.x + b.x) / 2.0
	var c1 := Vector2(mid_x, a.y)
	var c2 := Vector2(mid_x, b.y)
	var points := PackedVector2Array()
	for i in 13:
		var t := i / 12.0
		points.append(a.bezier_interpolate(c1, c2, b, t))
	return points


func _draw_arrow_head(points: PackedVector2Array, color: Color) -> void:
	var tip := points[points.size() - 1] + Vector2(ARROW_LEN, 0)
	var back := points[points.size() - 1]
	var side := Vector2(0, ARROW_HALF_W)
	_canvas.draw_colored_polygon(PackedVector2Array([tip, back - side, back + side]), color)


# --- 操作 ---------------------------------------------------------------------

func _on_node_focused(cid: int) -> void:
	if _buttons.has(_focused_cid):
		_set_selected_style(_buttons[_focused_cid], false)
	_set_selected_style(_buttons[cid], true)
	_focused_cid = cid
	_focus_frame = Engine.get_process_frames()
	commit_focused.emit(cid)
	_update_preview()
	var commit = _store.commits[cid]
	var heads: Array[String] = []
	var branches := _store.list_branches()
	for name: String in branches:
		if branches[name] == cid:
			heads.append(name)
	_detail.text = "#%d  %s%s" % [cid, CommitMessage.format(commit.message),
		("   [%s]" % ", ".join(heads)) if not heads.is_empty() else ""]
	_var_table.show_vars(_store.checkout_commit(cid).value)
	_scroll_to_center(_buttons[cid])


## cid のコミットを選ぶ（無ければ何もしない）
func focus_commit(cid: int) -> void:
	if _buttons.has(cid):
		_buttons[cid].grab_focus()


## ノードからフォーカスが外れた。移った先が別のノードでなければ（下のボタンなど）、選択中の輪と
## 分岐点の先読みを消す。_focused_cid は覚えておく（上キーでノードへ戻るとき、詳細欄・変数表もそのまま）
func _on_node_focus_exited(cid: int) -> void:
	await get_tree().process_frame  # 移った先のフォーカスが決まってから見る
	if not is_instance_valid(self) or not _buttons.has(cid):
		return
	var owner_ := get_viewport().gui_get_focus_owner()
	if owner_ != null and owner_ in _buttons.values():
		return
	# メニューの中で学院長が話すあいだは吹き出しがフォーカスを取る。選んでいるコミットの話をするので消さない
	if CrystalBall.talking:
		return
	_set_selected_style(_buttons[cid], false)
	_preview_cid = -1
	if _preview != null and is_instance_valid(_preview):
		_preview.queue_redraw()
	commit_unfocused.emit()


## クリックはフォーカスを移してから button_down が来る。
## 同じフレームでフォーカスが移ったなら、それは選択のためのクリックなのでロードしない。
func _on_node_down(cid: int) -> void:
	_press_armed = not (_focused_cid == cid and _focus_frame == Engine.get_process_frames())


func _on_node_pressed() -> void:
	if _press_armed:
		_load_focused()


## 現在のブランチの先頭でもロードできる（クイックロードと同じ）
func _load_focused() -> void:
	if _focused_cid >= 0:
		commit_selected.emit(_focused_cid)


func _scroll_to_center(node: Control) -> void:
	# ノードがまだ配置前（refresh 直後）でも位置は確定しているので計算できる
	var target := node.position + node.size / 2.0 - _scroll.size / 2.0
	if _scroll_tween:
		_scroll_tween.kill()
	_scroll_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_scroll_tween.tween_property(_scroll, "scroll_horizontal", int(maxf(target.x, 0)), SCROLL_TIME)
	_scroll_tween.tween_property(_scroll, "scroll_vertical", int(maxf(target.y, 0)), SCROLL_TIME)


func _start_blink(dot: Control) -> void:
	if _blink_tween:
		_blink_tween.kill()
	_blink_tween = create_tween().set_loops()
	_blink_tween.tween_property(dot, "modulate:a", 0.3, 0.5)
	_blink_tween.tween_property(dot, "modulate:a", 1.0, 0.5)


## ホイールで横スクロール、左ドラッグで自由にパン
func _on_scroll_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_LEFT:
				if event.pressed:
					_scroll.scroll_horizontal -= int(WHEEL_STEP)
				_scroll.accept_event()
			MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_RIGHT:
				if event.pressed:
					_scroll.scroll_horizontal += int(WHEEL_STEP)
				_scroll.accept_event()
			MOUSE_BUTTON_LEFT:
				_dragging = event.pressed
	elif event is InputEventMouseMotion and _dragging:
		if _scroll_tween:
			_scroll_tween.kill()
		_scroll.scroll_horizontal -= int(event.relative.x)
		_scroll.scroll_vertical -= int(event.relative.y)
