class_name FXLiteStage
extends Node2D
## Puzzle FX Lite: the free taster of the Puzzle FX Pack. Puzzle effects in one node. The plugin adds it as the "PuzzleFXLite" autoload, so you can call
## PuzzleFXLite.explode(tile.global_position, color) from anywhere. You can also add an FXStage node
## to a scene or CanvasLayer of your own. Positions are in the stage's canvas coordinates.

const MAX_SPARKS := 24
const MAX_SHARDS := 16
const SPARK_AMOUNT := 16
const SHARD_AMOUNT := 8

var confetti_colors: Array[Color] = [Color("ff8a1f"), Color("2fb8ff"), Color("5bd46a"), Color("8a6bff"), Color("ff3fb4"), Color("ffd23f")]
## Font of the floating texts. null = the project default font.
var font: Font
var outline_color := Color("0b1730")
## Accessibility: fewer particles, no flashes, no screen shake, no hit stop.
var reduced := false
## Multiplies the number of particles (0.5 for weak phones).
var particle_scale := 1.0
## Photosensitivity limit for shockwaves and other flashes.
var max_flashes_per_second := 3
## Additive glow looks best on dark backgrounds. Set to false on light ones.
var additive := true:
	set(value):
		additive = value
		if _glow_mat:
			_glow_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD if value else CanvasItemMaterial.BLEND_MODE_MIX
## How many effects of each kind were played (handy for tests and tuning).
var stats := {}

var _glow_mat: CanvasItemMaterial
var _sparks: Array[CPUParticles2D] = []
var _shards: Array[CPUParticles2D] = []
var _confetti: CPUParticles2D
var _flash_times: Array[float] = []
var _shakes := {}          # instance id -> {node, time, duration, strength, offset}
## Replaceable clock (seconds), used by the flash limit.
var clock: Callable = func() -> float: return Time.get_ticks_msec() / 1000.0


func _ready() -> void:
	z_index = 1000
	process_mode = Node.PROCESS_MODE_ALWAYS
	reduced = ProjectSettings.get_setting("puzzle_fx/effects/reduced", reduced)
	particle_scale = ProjectSettings.get_setting("puzzle_fx/effects/particle_scale", particle_scale)
	max_flashes_per_second = ProjectSettings.get_setting("puzzle_fx/effects/max_flashes_per_second", max_flashes_per_second)
	_glow_mat = CanvasItemMaterial.new()
	additive = additive
	for k in MAX_SPARKS:
		_sparks.append(_make_sparks())
	for k in MAX_SHARDS:
		_shards.append(_make_shards())
	_confetti = _make_confetti()


func _exit_tree() -> void:
	stop_shakes()


# ---------------------------------------------------------------- particles

## Coloured sparks from a point: valid move, collected item. strength 0.5 - 2.5.
## Returns false when all emitters are busy (the budget protects the frame rate).
func burst(pos: Vector2, color: Color, strength: float = 1.0) -> bool:
	var p := _free_emitter(_sparks)
	if p == null:
		return false
	p.position = pos
	p.color = color
	p.amount = _amount(SPARK_AMOUNT * strength)
	p.restart()
	_count("burst")
	return true


## Broken pieces flying towards dir: crate, brick, ice, glass.
func shatter(pos: Vector2, color: Color, size: float = 96.0, dir: Vector2 = Vector2.UP) -> bool:
	var p := _free_emitter(_shards)
	if p == null:
		return false
	p.position = pos
	p.color = color.lightened(0.2)
	p.direction = dir
	p.amount = _amount(SHARD_AMOUNT)
	p.initial_velocity_min = size * 2.5
	p.initial_velocity_max = size * 5.5
	p.gravity = Vector2(0, size * 12.0)
	p.scale_amount_min = size / 150.0
	p.scale_amount_max = size / 90.0
	p.restart()
	_count("shatter")
	return true


## Everything a popping tile needs: sparks, shards, a soft glow and a small shockwave.
func explode(pos: Vector2, color: Color, size: float = 96.0) -> void:
	burst(pos, color.lightened(0.15), 1.2)
	shatter(pos, color, size)
	var s := _glow_sprite(FXLiteTextures.dot(), pos, color)
	s.scale = Vector2.ONE * size * 0.6 / 64.0
	var tw := s.create_tween().set_parallel(true)
	tw.tween_property(s, "scale", Vector2.ONE * size * 1.9 / 64.0, 0.28).set_ease(Tween.EASE_OUT)
	tw.tween_property(s, "modulate:a", 0.0, 0.28)
	tw.chain().tween_callback(s.queue_free)
	shockwave(pos, color.lightened(0.3), size)
	_count("explode")


## Victory confetti falling over the whole area (default: the visible screen).
func confetti(area: Rect2 = Rect2()) -> void:
	var a := area if area.has_area() else visible_area()
	_confetti.position = Vector2(a.get_center().x, a.position.y - 20.0)
	_confetti.emission_rect_extents = Vector2(a.size.x / 2.0, 10.0)
	_confetti.amount = _amount(140)
	_confetti.restart()
	_count("confetti")


# ---------------------------------------------------------------- light

## Expanding ring of light. Counts as a flash.
func shockwave(pos: Vector2, color: Color, radius: float = 120.0) -> bool:
	if not _flash_allowed():
		return false
	var s := _glow_sprite(FXLiteTextures.ring(), pos, color)
	s.scale = Vector2.ONE * radius * 0.4 / 32.0
	var tw := s.create_tween().set_parallel(true)
	tw.tween_property(s, "scale", Vector2.ONE * radius / 32.0, 0.35).set_ease(Tween.EASE_OUT)
	tw.tween_property(s, "modulate:a", 0.0, 0.35)
	tw.chain().tween_callback(s.queue_free)
	_count("shockwave")
	return true


# ---------------------------------------------------------------- text and rewards

## Text that pops, rises and fades ("+5 MOVES", "LOCKED!").
func float_text(pos: Vector2, text: String, color: Color = Color.WHITE, font_size: int = 46) -> Label:
	var l := _label(pos, text, color, font_size)
	l.scale = Vector2(0.6, 0.6)
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK)
	tw.tween_property(l, "position:y", l.position.y - 90.0, 0.9).set_delay(0.1)
	tw.tween_property(l, "modulate:a", 0.0, 0.4).set_delay(0.6)
	tw.chain().tween_callback(l.queue_free)
	_count("float_text")
	return l


## "+120" that rises from the match; bigger numbers get bigger text.
func score_pop(pos: Vector2, points: int, color: Color = Color("fff1a8")) -> Label:
	var size := clampi(36 + int(sqrt(absf(points)) * 1.6), 36, 84)
	var l := float_text(pos, ("+%d" % points) if points >= 0 else str(points), color, size)
	_count("score_pop")
	return l


# ---------------------------------------------------------------- juice on your nodes

## Screen shake of a Camera2D, Node2D or Control. It adds an offset on top of the node's own
## position, so you can keep moving the node while it shakes.
func shake(target: Node, strength: float = 12.0, duration: float = 0.3) -> bool:
	if reduced or not (target is Node2D or target is Control):
		return false
	var id := target.get_instance_id()
	if _shakes.has(id):
		var e: Dictionary = _shakes[id]
		e.strength = maxf(e.strength * (e.time / e.duration), strength)
		e.duration = maxf(e.time, duration)
		e.time = e.duration
	else:
		_shakes[id] = {"node": target, "time": duration, "duration": duration, "strength": strength, "offset": Vector2.ZERO}
	_count("shake")
	return true


func is_shaking(target: Node) -> bool:
	return _shakes.has(target.get_instance_id())


func stop_shakes() -> void:
	for e: Dictionary in _shakes.values():
		if is_instance_valid(e.node):
			_apply_offset(e, Vector2.ZERO)
	_shakes.clear()


## Squash and stretch bounce: tap feedback, a tile landing, a button.
func pop(target: CanvasItem, amount: float = 0.25, duration: float = 0.3) -> Tween:
	var base := _rest_scale(target)
	var tw := target.create_tween()
	tw.tween_property(target, "scale", base * Vector2(1.0 + amount, 1.0 - amount * 0.6), duration * 0.3).set_ease(Tween.EASE_OUT)
	tw.tween_property(target, "scale", base * Vector2(1.0 - amount * 0.4, 1.0 + amount * 0.4), duration * 0.25)
	tw.tween_property(target, "scale", base, duration * 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	target.set_meta("_fx_tween", tw)
	_count("pop")
	return tw


## Side to side "no" wiggle for an invalid move.
func wobble(target: CanvasItem, degrees: float = 14.0, duration: float = 0.4) -> Tween:
	if target.has_meta("_fx_wobble"):
		var old: Tween = target.get_meta("_fx_wobble")
		old.kill()
	if not target.has_meta("_fx_rotation"):
		target.set_meta("_fx_rotation", target.rotation)
	_center_pivot(target)
	var base: float = target.get_meta("_fx_rotation")
	var tw := target.create_tween()
	var steps := [1.0, -0.8, 0.55, -0.3, 0.0]
	for k: float in steps:
		tw.tween_property(target, "rotation", base + deg_to_rad(degrees) * k, duration / steps.size()).set_trans(Tween.TRANS_SINE)
	target.set_meta("_fx_wobble", tw)
	_count("wobble")
	return tw


## The part of the world currently on screen.
func visible_area() -> Rect2:
	return get_global_transform_with_canvas().affine_inverse() * get_viewport_rect()


func active_particles() -> int:
	var n := 0
	for p in _sparks + _shards:
		if p.emitting:
			n += 1
	return n


# ---------------------------------------------------------------- internals

func _process(delta: float) -> void:
	for id: int in _shakes.keys():
		var e: Dictionary = _shakes[id]
		if not is_instance_valid(e.node):
			_shakes.erase(id)
			continue
		e.time -= delta
		if e.time <= 0.0:
			_apply_offset(e, Vector2.ZERO)
			_shakes.erase(id)
		else:
			var power: float = e.strength * (e.time / e.duration)
			_apply_offset(e, Vector2(randf_range(-power, power), randf_range(-power, power)))


func _apply_offset(e: Dictionary, offset: Vector2) -> void:
	var node: Node = e.node
	var delta: Vector2 = offset - e.offset
	if node is Camera2D:
		(node as Camera2D).offset += delta
	elif node is Node2D:
		(node as Node2D).position += delta
	else:
		(node as Control).position += delta
	e.offset = offset


func _rest_scale(target: CanvasItem) -> Vector2:
	if target.has_meta("_fx_tween"):
		var old: Tween = target.get_meta("_fx_tween")
		old.kill()
	if not target.has_meta("_fx_scale"):
		target.set_meta("_fx_scale", target.scale)
	_center_pivot(target)
	return target.get_meta("_fx_scale")


func _center_pivot(target: CanvasItem) -> void:
	if target is Control:
		(target as Control).pivot_offset = (target as Control).size / 2.0


func _count(effect: String) -> void:
	stats[effect] = stats.get(effect, 0) + 1


func _amount(base: float) -> int:
	return maxi(3, int(base * particle_scale * (0.3 if reduced else 1.0)))


func _flash_allowed() -> bool:
	if reduced:
		return false
	var now: float = clock.call()
	while not _flash_times.is_empty() and now - _flash_times[0] > 1.0:
		_flash_times.pop_front()
	if _flash_times.size() >= max_flashes_per_second:
		return false
	_flash_times.append(now)
	return true


func _free_emitter(pool: Array[CPUParticles2D]) -> CPUParticles2D:
	for p in pool:
		if not p.emitting:
			return p
	return null


func _label(pos: Vector2, text: String, color: Color, font_size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if font:
		l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", outline_color)
	l.add_theme_constant_override("outline_size", maxi(6, font_size / 4))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.4))
	l.add_theme_constant_override("shadow_offset_y", 5)
	add_child(l)
	var half := l.get_minimum_size() / 2.0
	l.position = pos - half
	l.pivot_offset = half
	return l


func _glow_sprite(texture: Texture2D, pos: Vector2, color: Color) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = texture
	s.material = _glow_mat
	s.position = pos
	s.modulate = color
	add_child(s)
	return s


func _fade_ramp() -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.85), Color(1, 1, 1, 0)])
	return g


func _shrink_curve() -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0, 1))
	c.add_point(Vector2(1, 0.15))
	return c


func _one_shot() -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 1.0
	p.local_coords = false
	p.color_ramp = _fade_ramp()
	return p


func _make_sparks() -> CPUParticles2D:
	var p := _one_shot()
	p.amount = SPARK_AMOUNT
	p.lifetime = 0.6
	p.texture = FXLiteTextures.star()
	p.material = _glow_mat
	p.direction = Vector2.UP
	p.spread = 180.0
	p.gravity = Vector2(0, 520)
	p.initial_velocity_min = 140.0
	p.initial_velocity_max = 380.0
	p.damping_min = 60.0
	p.damping_max = 120.0
	p.scale_amount_min = 0.3
	p.scale_amount_max = 0.8
	p.scale_amount_curve = _shrink_curve()
	add_child(p)
	return p


func _make_shards() -> CPUParticles2D:
	var p := _one_shot()
	p.amount = SHARD_AMOUNT
	p.lifetime = 0.5
	p.texture = FXLiteTextures.shard()
	p.spread = 80.0
	p.angular_velocity_min = -540.0
	p.angular_velocity_max = 540.0
	p.angle_min = -180.0
	p.angle_max = 180.0
	add_child(p)
	return p


func _make_confetti() -> CPUParticles2D:
	var p := _one_shot()
	p.amount = 140
	p.lifetime = 3.0
	p.explosiveness = 0.8
	p.texture = FXLiteTextures.paper()
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.direction = Vector2.DOWN
	p.spread = 35.0
	p.gravity = Vector2(0, 280)
	p.initial_velocity_min = 80.0
	p.initial_velocity_max = 320.0
	p.angular_velocity_min = -360.0
	p.angular_velocity_max = 360.0
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	var g := Gradient.new()
	var offsets := PackedFloat32Array()
	var colors := PackedColorArray()
	for i in confetti_colors.size():
		offsets.append(float(i) / confetti_colors.size())
		colors.append(confetti_colors[i])
	g.offsets = offsets
	g.colors = colors
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	p.color_initial_ramp = g
	add_child(p)
	return p
