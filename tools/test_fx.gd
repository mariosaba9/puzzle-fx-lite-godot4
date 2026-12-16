extends SceneTree
## godot --headless --path . -s tools/test_fx.gd

var checks := 0
var failed := 0
var frames := 0
var started := false
var now := 100.0


func _process(_d: float) -> bool:
	frames += 1
	if not started and frames > 3:
		started = true
		_run()
	return false


func check(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		failed += 1
		print("FAIL ", what)


func wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout


func kids(fx: FXLiteStage) -> int:
	return fx.get_child_count()


func _run() -> void:
	var fx: FXLiteStage = root.get_node("PuzzleFXLite")
	check(fx != null, "autoload present")
	check(fx.z_index == 1000, "drawn above the game")
	check(fx.max_flashes_per_second == 3, "flash limit default")
	fx.clock = func() -> float: return now
	var base := kids(fx)
	check(base == FXLiteStage.MAX_SPARKS + FXLiteStage.MAX_SHARDS + 1, "pools built once")

	for t: Texture2D in [FXLiteTextures.dot(), FXLiteTextures.ring(), FXLiteTextures.star(), FXLiteTextures.shard(), FXLiteTextures.paper(), FXLiteTextures.tile()]:
		check(t != null and t.get_width() > 0, "texture generated")
	check(FXLiteTextures.star() == FXLiteTextures.star(), "textures cached")

	# particle budget
	for i in FXLiteStage.MAX_SPARKS:
		check(fx.burst(Vector2(100, 100), Color.RED), "burst %d" % i)
	check(not fx.burst(Vector2.ZERO, Color.RED), "spark budget respected")
	check(kids(fx) == base, "bursts allocate nothing")
	await wait(1.4)
	check(fx.active_particles() == 0, "emitters free again")
	check(fx.burst(Vector2.ZERO, Color.RED, 2.0), "emitter reused")
	for i in FXLiteStage.MAX_SHARDS:
		fx.shatter(Vector2(50, 50), Color.BLUE)
	check(not fx.shatter(Vector2.ZERO, Color.BLUE), "shard budget respected")
	await wait(1.4)

	# flash limit (shockwave counts as a flash)
	now += 10.0
	check(fx.shockwave(Vector2.ZERO, Color.WHITE), "flash 1")
	check(fx.shockwave(Vector2.ZERO, Color.WHITE), "flash 2")
	check(fx.shockwave(Vector2.ZERO, Color.WHITE), "flash 3")
	check(not fx.shockwave(Vector2.ZERO, Color.WHITE), "4th flash in a second is dropped")
	now += 1.1
	check(fx.shockwave(Vector2.ZERO, Color.WHITE), "flash allowed one second later")

	# one-off effects clean themselves up
	now += 10.0
	fx.explode(Vector2(200, 200), Color.GREEN)
	fx.float_text(Vector2(200, 200), "HELLO")
	var score_label: Label = fx.score_pop(Vector2(200, 200), 400)
	check(score_label.text == "+400", "score_pop text")
	check(fx.score_pop(Vector2.ZERO, -5).text == "-5", "negative score text")
	fx.confetti()
	check(fx.visible_area().has_area(), "visible area")
	await wait(2.2)
	check(kids(fx) == base, "nothing left behind (%d vs %d)" % [kids(fx), base])

	# shake keeps the node's own movement
	var node := Node2D.new()
	node.position = Vector2(10, 20)
	root.add_child(node)
	check(fx.shake(node, 20.0, 0.2), "shake starts")
	await process_frame
	node.position += Vector2(100, 0)
	await wait(0.5)
	check(node.position.is_equal_approx(Vector2(110, 20)), "position restored, movement kept " + str(node.position))
	check(not fx.is_shaking(node), "shake ended")
	var cam := Camera2D.new()
	root.add_child(cam)
	fx.shake(cam, 10.0, 0.1)
	fx.shake(cam, 30.0, 0.1)
	await wait(0.4)
	check(cam.offset.is_equal_approx(Vector2.ZERO), "camera offset restored")
	fx.shake(node, 20.0, 2.0)
	await process_frame
	fx.stop_shakes()
	check(node.position.is_equal_approx(Vector2(110, 20)), "stop_shakes restores")
	var doomed := Node2D.new()
	root.add_child(doomed)
	fx.shake(doomed)
	doomed.free()
	await process_frame
	check(true, "freed target does not crash the shake")
	var plain := Node.new()
	check(not fx.shake(plain), "shake ignores nodes without a position")
	plain.free()

	# pop and wobble return to rest even when interrupted
	var tile := Sprite2D.new()
	tile.texture = FXLiteTextures.tile()
	root.add_child(tile)
	tile.scale = Vector2(2, 2)
	fx.pop(tile)
	await wait(0.08)
	fx.pop(tile)
	await wait(0.6)
	check(tile.scale.is_equal_approx(Vector2(2, 2)), "pop returns to the original scale " + str(tile.scale))
	var box := ColorRect.new()
	box.size = Vector2(100, 60)
	root.add_child(box)
	fx.wobble(box)
	await wait(0.08)
	fx.wobble(box)
	await wait(0.7)
	check(is_zero_approx(box.rotation), "wobble returns to the original angle")
	check(box.pivot_offset == Vector2(50, 30), "Control pivots on its centre")

	# reduced effects
	now += 10.0
	await wait(1.5)
	fx.reduced = true
	check(not fx.shockwave(Vector2.ZERO, Color.WHITE), "reduced: no flashes")
	check(not fx.shake(node), "reduced: no shake")
	check(fx._amount(100.0) == 30, "reduced: fewer particles")
	fx.reduced = false
	fx.particle_scale = 0.5
	check(fx._amount(100.0) == 50, "particle_scale")
	fx.particle_scale = 1.0
	fx.additive = false
	check(fx._glow_mat.blend_mode == CanvasItemMaterial.BLEND_MODE_MIX, "additive off")
	fx.additive = true

	# own stage and demo
	var own := FXLiteStage.new()
	root.add_child(own)
	check(own.burst(Vector2.ZERO, Color.RED), "a second stage works on its own")
	var demo: Control = load("res://demo/demo.tscn").instantiate()
	demo.fx = own
	root.add_child(demo)
	await process_frame
	var group: Array[Vector2i] = demo.group_at(0, 0)
	check(group.size() >= 2, "demo board has a group to tap")
	demo.tap(0, 0)
	await wait(1.6)
	check(demo.score == group.size() * group.size() * 10, "demo scores the match")
	var full := true
	for column: Array in demo.grid:
		full = full and column.size() == 7 and column.all(func(t): return is_instance_valid(t))
	check(full, "demo refills the board")
	for name_: String in demo.BUTTONS:
		if not name_.begins_with("Reduced"):
			demo.play(name_)
		await wait(0.02)
	await wait(0.5)
	check(true, "every demo button runs")
	own.free()

	print("checks %d, failed %d" % [checks, failed])
	print("RESULT ", "OK" if failed == 0 else "FAILED")
	quit(0 if failed == 0 else 1)
