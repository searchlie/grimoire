extends Control
## DotGothic16 の描画設定を並べて比べる。

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var base: FontFile = load("res://assets/fonts/dot_gothic_16_regular.ttf")
	var variants := [
		["import as-is", null],
		["aa none", {"aa": TextServer.FONT_ANTIALIASING_NONE}],
		["aa none+hint none+subpx off", {"aa": TextServer.FONT_ANTIALIASING_NONE, "hint": TextServer.HINTING_NONE, "sub": TextServer.SUBPIXEL_POSITIONING_DISABLED}],
		["aa none+subpx off", {"aa": TextServer.FONT_ANTIALIASING_NONE, "sub": TextServer.SUBPIXEL_POSITIONING_DISABLED}],
		["aa none+subpx off+oversamp1", {"aa": TextServer.FONT_ANTIALIASING_NONE, "sub": TextServer.SUBPIXEL_POSITIONING_DISABLED, "os": 1.0}],
	]
	var y := 8
	for v in variants:
		var font: FontFile = base
		if v[1] != null:
			font = base.duplicate()
			var o: Dictionary = v[1]
			font.antialiasing = o.get("aa", font.antialiasing)
			if o.has("hint"): font.hinting = o["hint"]
			if o.has("sub"): font.subpixel_positioning = o["sub"]
			if o.has("os"): font.oversampling = o["os"]
		var l := Label.new()
		l.add_theme_font_override("font", font)
		l.add_theme_font_size_override("font_size", 16)
		l.text = "魔術学院の禁書庫  " + v[0]
		l.position = Vector2(8, y)
		add_child(l)
		y += 24
