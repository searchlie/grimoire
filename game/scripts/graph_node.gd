extends GraphNode


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass


func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			# 押された時の視覚効果（例： modulate を使って色を変える）
#			self.modulate = Color(0.8, 0.8, 1.2)
			pass
		else:
			# 離された時の視覚効果（元に戻す）
#			self.modulate = Color(1, 1, 1)
			emit_signal("custom_pressed")
			var self_pos := self.global_position
			self.get_node("PopupMenu").popup(Rect2(self_pos.x, self_pos.y + self.size.y, 200, 100))
			
func _on_focus_entered() -> void:
	self.selected = true

func _on_focus_exited() -> void:
	self.selected = false
