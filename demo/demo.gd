extends Control
## Demo: a tiny "tap two or more of the same colour" board wired to the effects of Puzzle FX Lite,
## plus a button for every effect. Look at _on_match() to see how a real move uses the addon.

const COLS := 6
const ROWS := 7
const CELL := 104.0
const ORIGIN := Vector2(48, 168)
const COLORS: Array[Color] = [Color("ff5a76"), Color("ffb020"), Color("3ddc84"), Color("35b6ff"), Color("a66bff")]
const BUTTONS := ["Sparks", "Explode", "Shockwave", "Float text", "Shake", "Wobble", "Pop", "Confetti", "Reduced: off"]

## The stage that plays the effects: the PuzzleFXLite autoload unless set before add_child().
var fx: FXLiteStage
var board: Node2D
var grid: Array = []        # grid[x][y] = Sprite2D
var score := 0
var score_label: Label
var busy := false


func _ready() -> void:
	if fx == null:
		fx = get_node("/root/PuzzleFXLite")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := ColorRect.new()
	bg.color = Color("11132b")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := Panel.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color("1b1e40")
	box.set_corner_radius_all(26)
	panel.add_theme_stylebox_override("panel", box)
	panel.position = ORIGIN - Vector2(14, 14)
	panel.size = Vector2(COLS, ROWS) * CELL + Vector2(28, 28)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	var title := _text("PUZZLE FX LITE", 40, Color("f4f1ff"))
	title.position = Vector2(40, 30)
	score_label = _text("SCORE 0", 34, Color("ffd23f"))
	score_label.position = Vector2(40, 90)
	board = Node2D.new()
	add_child(board)
	seed(7)
	for x in COLS:
		grid.append([])
		for y in ROWS:
			grid[x].append(_new_tile(x, y, (x / 2 + y / 2 * 2 + (1 if (x * 7 + y * 3) % 5 == 4 else 0)) % COLORS.size()))
	var buttons := GridContainer.new()
	buttons.columns = 3
	buttons.position = Vector2(34, 924)
	buttons.add_theme_constant_override("h_separation", 12)
	buttons.add_theme_constant_override("v_separation", 12)
	add_child(buttons)
	for name_: String in BUTTONS:
		var b := Button.new()
		b.text = name_
		b.custom_minimum_size = Vector2(210, 70)
		b.add_theme_font_size_override("font_size", 22)
		b.pressed.connect(_on_button.bind(b))
		buttons.add_child(b)


func cell_pos(x: int, y: int) -> Vector2:
	return ORIGIN + Vector2(x + 0.5, y + 0.5) * CELL


func _new_tile(x: int, y: int, kind: int) -> Sprite2D:
	var t := Sprite2D.new()
	t.texture = FXLiteTextures.tile()
	t.modulate = COLORS[kind]
	t.position = cell_pos(x, y)
	t.set_meta("kind", kind)
	board.add_child(t)
	return t


func _text(text: String, size_: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size_)
	l.add_theme_color_override("font_color", color)
	add_child(l)
	return l


func _unhandled_input(event: InputEvent) -> void:
	if busy or not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var p := (make_input_local(event) as InputEventMouseButton).position - ORIGIN
	var x := floori(p.x / CELL)
	var y := floori(p.y / CELL)
	if x >= 0 and x < COLS and y >= 0 and y < ROWS:
		tap(x, y)


## All tiles of the same colour connected to (x, y).
func group_at(x: int, y: int) -> Array[Vector2i]:
	var kind: int = grid[x][y].get_meta("kind")
	var found: Array[Vector2i] = [Vector2i(x, y)]
	var i := 0
	while i < found.size():
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := found[i] + d
			if n.x >= 0 and n.x < COLS and n.y >= 0 and n.y < ROWS and not found.has(n) and grid[n.x][n.y].get_meta("kind") == kind:
				found.append(n)
		i += 1
	return found


func tap(x: int, y: int) -> void:
	var group := group_at(x, y)
	if group.size() < 2:
		fx.wobble(grid[x][y])
		return
	_on_match(group, Vector2i(x, y))


func _on_match(group: Array[Vector2i], at: Vector2i) -> void:
	busy = true
	var color: Color = grid[at.x][at.y].modulate
	var pos := cell_pos(at.x, at.y)
	for c in group:
		fx.explode(cell_pos(c.x, c.y), color, CELL)
		grid[c.x][c.y].queue_free()
		grid[c.x][c.y] = null
	var points := group.size() * group.size() * 10
	fx.score_pop(pos, points)
	if group.size() >= 4:
		fx.shake(board, 14.0, 0.3)
	score += points
	score_label.text = "SCORE %d" % score
	await get_tree().create_timer(0.25).timeout
	_collapse()
	busy = false


func _collapse() -> void:
	for x in COLS:
		var column: Array = grid[x].filter(func(t): return t != null)
		var missing := ROWS - column.size()
		for i in missing:
			var t := _new_tile(x, i, randi() % COLORS.size())
			t.position = cell_pos(x, i - missing)
			column.insert(i, t)
		grid[x] = column
		for y in ROWS:
			var tile: Sprite2D = column[y]
			if tile.position != cell_pos(x, y):
				var tw := tile.create_tween()
				tw.tween_property(tile, "position", cell_pos(x, y), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				tw.tween_callback(fx.pop.bind(tile, 0.18, 0.22))


func _on_button(b: Button) -> void:
	if b.text.begins_with("Reduced"):
		fx.reduced = not fx.reduced
		b.text = "Reduced: on" if fx.reduced else "Reduced: off"
		return
	play(b.text)


## Plays one effect by its button name.
func play(effect: String) -> void:
	var x := randi() % COLS
	var y := randi() % ROWS
	var pos := cell_pos(x, y)
	var color := COLORS[randi() % COLORS.size()]
	var center := ORIGIN + Vector2(COLS, ROWS) * CELL / 2.0
	match effect:
		"Sparks": fx.burst(pos, color, 2.0)
		"Explode": fx.explode(pos, color, CELL)
		"Shockwave": fx.shockwave(center, color, 280.0)
		"Float text": fx.float_text(center, "LOCKED!", Color.WHITE)
		"Shake": fx.shake(board, 18.0, 0.4)
		"Wobble": fx.wobble(grid[x][y])
		"Pop": fx.pop(grid[x][y], 0.35)
		"Confetti": fx.confetti(Rect2(0, 0, 720, 1280))
