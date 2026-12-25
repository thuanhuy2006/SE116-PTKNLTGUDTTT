extends RefCounted
## Endless Mode visual effects, GL-safe shader helpers, diamond crests, and motion utilities.

const SHADER_SHEEN := preload("res://ui/endless/shaders/ui_sheen_panel.gdshader")
const SHADER_CORE_AURA := preload("res://ui/endless/shaders/ui_core_aura.gdshader")
const SHADER_MERGE_SHIMMER := preload("res://ui/endless/shaders/ui_merge_shimmer.gdshader")

const COLOR_OBSIDIAN_TOP := Color(0.043, 0.102, 0.149, 0.96)     # #0B1A26
const COLOR_OBSIDIAN_BOT := Color(0.020, 0.047, 0.075, 0.98)     # #050C13
const COLOR_ANTIQUE_GOLD := Color(0.784, 0.667, 0.431, 1.0)      # #C8AA6E
const COLOR_PARCHMENT_CREAM := Color(0.941, 0.902, 0.824, 1.0)   # #F0E6D2
const COLOR_GOLD_BRASS := Color(0.471, 0.353, 0.157, 1.0)        # #785A28


class EndlessUIParticles extends Control:
	var biome_id: String = "arcane_gold"
	var particle_count: int = 18
	var _particles: Array[Dictionary] = []
	var _t: float = 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true
		set_anchors_preset(Control.PRESET_FULL_RECT)
		_seed_particles()
		set_process(true)

	func set_biome(new_biome: String, count: int = -1) -> void:
		biome_id = new_biome
		if count > 0:
			particle_count = count
		_seed_particles()
		queue_redraw()

	func _seed_particles() -> void:
		_particles.clear()
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(biome_id) ^ 0x51A7
		for i in range(particle_count):
			_particles.append({
				"x": rng.randf(),
				"y": rng.randf(),
				"vx": rng.randf_range(-0.025, 0.025),
				"vy": rng.randf_range(-0.14, -0.04),
				"size": rng.randf_range(1.6, 3.8),
				"phase": rng.randf_range(0.0, TAU),
				"freq": rng.randf_range(1.2, 2.8),
				"alpha": rng.randf_range(0.32, 0.86),
				"variant": i % 3,
			})

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_t += delta
		for p in _particles:
			var speed_mul := 1.0
			if biome_id == "lava":
				speed_mul = 1.55
			elif biome_id == "moon_spirit":
				speed_mul = 0.72
			p["y"] = float(p["y"]) + float(p["vy"]) * delta * speed_mul
			p["x"] = float(p["x"]) + (float(p["vx"]) + sin(_t * float(p["freq"]) + float(p["phase"])) * 0.014) * delta
			if float(p["y"]) < -0.05:
				p["y"] = 1.04
			if float(p["x"]) < -0.04:
				p["x"] = 1.03
			elif float(p["x"]) > 1.04:
				p["x"] = -0.03
		queue_redraw()

	func _draw() -> void:
		var sz := size
		if sz.x <= 4.0 or sz.y <= 4.0:
			return
		for p in _particles:
			var pos := Vector2(float(p["x"]) * sz.x, float(p["y"]) * sz.y)
			var r := float(p["size"])
			var pulse := 0.55 + 0.45 * sin(_t * float(p["freq"]) * 1.5 + float(p["phase"]))
			var a := float(p["alpha"]) * pulse
			var col := _particle_color(int(p["variant"]), a)
			var halo := Color(col.r, col.g, col.b, a * 0.28)
			draw_circle(pos, r * 2.2, halo)
			if biome_id == "moon_spirit" and int(p["variant"]) == 0:
				# 4-point star mote
				var s := r * 1.7
				draw_line(pos + Vector2(-s, 0.0), pos + Vector2(s, 0.0), col, 1.3, true)
				draw_line(pos + Vector2(0.0, -s), pos + Vector2(0.0, s), col, 1.3, true)
				draw_circle(pos, r * 0.65, Color(1, 1, 1, a))
			elif biome_id == "desert":
				var d := r * 1.15
				draw_colored_polygon(PackedVector2Array([
					pos + Vector2(0, -d), pos + Vector2(d, 0),
					pos + Vector2(0, d), pos + Vector2(-d, 0)
				]), col)
			else:
				draw_circle(pos, r, col)

	func _particle_color(variant: int, alpha: float) -> Color:
		match biome_id:
			"forest_swamp":
				var cols := [Color(0.32, 0.94, 0.64), Color(0.56, 1.0, 0.78), Color(0.28, 0.82, 0.88)]
				var c: Color = cols[variant]
				return Color(c.r, c.g, c.b, alpha)
			"desert":
				var cols := [Color(0.96, 0.78, 0.36), Color(1.0, 0.88, 0.56), Color(0.90, 0.64, 0.24)]
				var c: Color = cols[variant]
				return Color(c.r, c.g, c.b, alpha)
			"lava":
				var cols := [Color(1.0, 0.46, 0.16), Color(1.0, 0.74, 0.24), Color(1.0, 0.92, 0.52)]
				var c: Color = cols[variant]
				return Color(c.r, c.g, c.b, alpha)
			"moon_spirit":
				var cols := [Color(0.76, 0.88, 1.0), Color(0.64, 0.92, 0.98), Color(0.84, 0.72, 1.0)]
				var c: Color = cols[variant]
				return Color(c.r, c.g, c.b, alpha)
			_:
				var cols := [Color(0.92, 0.80, 0.48), Color(0.30, 0.84, 0.76), Color(1.0, 0.93, 0.72)]
				var c: Color = cols[variant]
				return Color(c.r, c.g, c.b, alpha)


class EndlessUIBurst extends Control:
	var burst_center: Vector2 = Vector2.ZERO
	var burst_color: Color = Color(1.0, 0.85, 0.38, 1.0)
	var spark_count: int = 12
	var _elapsed: float = 0.0
	var _duration: float = 0.42
	var _rays: Array[Dictionary] = []

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true
		set_anchors_preset(Control.PRESET_FULL_RECT)
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		for i in range(spark_count):
			var ang := (TAU * float(i) / float(maxi(1, spark_count))) + rng.randf_range(-0.22, 0.22)
			_rays.append({
				"dir": Vector2(cos(ang), sin(ang)),
				"speed": rng.randf_range(56.0, 138.0),
				"size": rng.randf_range(2.2, 4.4),
			})
		set_process(true)

	func _process(delta: float) -> void:
		_elapsed += delta
		if _elapsed >= _duration:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var t := clampf(_elapsed / _duration, 0.0, 1.0)
		var ease_t := 1.0 - pow(1.0 - t, 2.2)
		var alpha := (1.0 - t) * 0.92
		# Expanding shock ring
		var ring_r := 10.0 + ease_t * 58.0
		draw_arc(burst_center, ring_r, 0.0, TAU, 36, Color(burst_color.r, burst_color.g, burst_color.b, alpha * 0.55), 2.0, true)
		for ray in _rays:
			var dir: Vector2 = ray["dir"]
			var dist := float(ray["speed"]) * ease_t
			var p := burst_center + dir * dist
			var tail := burst_center + dir * maxf(0.0, dist - 14.0 * (1.0 - t))
			var c := Color(burst_color.r, burst_color.g, burst_color.b, alpha)
			draw_line(tail, p, c, 2.0, true)
			draw_circle(p, float(ray["size"]) * (1.0 - t * 0.4), Color(1.0, 0.98, 0.88, alpha))


class EndlessDiamondCrest extends Control:
	var gold_outer: Color = COLOR_ANTIQUE_GOLD
	var gold_inner: Color = COLOR_GOLD_BRASS
	var gem_glow: Color = Color(0.18, 0.82, 0.72, 1.0)

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.44
		if r < 6.0:
			return
		# Soft radial core aura behind diamond
		draw_circle(c, r * 1.05, Color(gem_glow.r, gem_glow.g, gem_glow.b, 0.16))
		draw_circle(c, r * 0.72, Color(gem_glow.r, gem_glow.g, gem_glow.b, 0.22))

		# Outer diamond shadow & obsidian fill
		var outer := PackedVector2Array([
			c + Vector2(0, -r), c + Vector2(r, 0),
			c + Vector2(0, r), c + Vector2(-r, 0),
		])
		var inner_r := r * 0.82
		var inner := PackedVector2Array([
			c + Vector2(0, -inner_r), c + Vector2(inner_r, 0),
			c + Vector2(0, inner_r), c + Vector2(-inner_r, 0),
		])
		draw_colored_polygon(outer, Color(0.02, 0.05, 0.08, 0.92))
		draw_colored_polygon(inner, Color(0.05, 0.11, 0.16, 0.96))

		# Double beveled gold diamond outline
		var closed_outer := PackedVector2Array([outer[0], outer[1], outer[2], outer[3], outer[0]])
		var closed_inner := PackedVector2Array([inner[0], inner[1], inner[2], inner[3], inner[0]])
		draw_polyline(closed_outer, gold_outer, 2.2, true)
		draw_polyline(closed_inner, gold_inner, 1.2, true)

		# Corner diamond pips
		for pt in outer:
			draw_circle(pt, 3.0, Color(1.0, 0.93, 0.74, 0.95))


static func make_sheen_material(
	glow_color: Color,
	rim_color: Color = COLOR_ANTIQUE_GOLD,
	glow_intensity: float = 0.34,
	sheen_offset: float = 0.0,
	sheen_strength: float = 0.22,
	bg_opacity: float = 1.0,
	radial_mask: float = 0.0
) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER_SHEEN
	mat.set_shader_parameter("base_top", COLOR_OBSIDIAN_TOP)
	mat.set_shader_parameter("base_bottom", COLOR_OBSIDIAN_BOT)
	mat.set_shader_parameter("glow_color", glow_color)
	mat.set_shader_parameter("rim_color", rim_color)
	mat.set_shader_parameter("glow_intensity", glow_intensity)
	mat.set_shader_parameter("sheen_offset", sheen_offset)
	mat.set_shader_parameter("sheen_strength", sheen_strength)
	mat.set_shader_parameter("bg_opacity", bg_opacity)
	mat.set_shader_parameter("radial_mask", radial_mask)
	return mat


static func make_core_aura(
	size_px: Vector2,
	aura_color: Color,
	accent_color: Color = COLOR_ANTIQUE_GOLD,
	spin_speed: float = 0.36,
	intensity: float = 0.85
) -> ColorRect:
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.custom_minimum_size = size_px
	rect.size = size_px
	rect.color = Color.WHITE
	var mat := ShaderMaterial.new()
	mat.shader = SHADER_CORE_AURA
	mat.set_shader_parameter("aura_color", aura_color)
	mat.set_shader_parameter("accent_color", accent_color)
	mat.set_shader_parameter("spin_speed", spin_speed)
	mat.set_shader_parameter("intensity", intensity)
	rect.material = mat
	return rect


static func make_merge_shimmer_overlay(border_color: Color = Color(1.0, 0.74, 0.22, 1.0), active_strength: float = 0.95) -> ColorRect:
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.color = Color.WHITE
	var mat := ShaderMaterial.new()
	mat.shader = SHADER_MERGE_SHIMMER
	mat.set_shader_parameter("border_color", border_color)
	mat.set_shader_parameter("active_strength", active_strength)
	rect.material = mat
	return rect


static func make_card_particles(biome_id: String, count: int = 16) -> EndlessUIParticles:
	var p := EndlessUIParticles.new()
	p.biome_id = biome_id
	p.particle_count = count
	return p


static func make_backdrop_particles(biome_id: String = "arcane_gold", count: int = 24) -> EndlessUIParticles:
	var p := EndlessUIParticles.new()
	p.biome_id = biome_id
	p.particle_count = count
	return p


static func make_diamond_crest(crest_size: float, gem_color: Color, icon_ctrl: Control = null) -> Control:
	var holder := CenterContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.custom_minimum_size = Vector2(crest_size, crest_size)

	var crest := EndlessDiamondCrest.new()
	crest.custom_minimum_size = Vector2(crest_size, crest_size)
	crest.gem_glow = gem_color
	holder.add_child(crest)

	if icon_ctrl != null:
		var icon_center := CenterContainer.new()
		icon_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_center.custom_minimum_size = Vector2(crest_size, crest_size)
		icon_center.add_child(icon_ctrl)
		holder.add_child(icon_center)
	return holder


static func make_ornate_title(
	title_text: String,
	subtitle_text: String = "",
	title_font: Font = null,
	body_font: Font = null,
	title_size: int = 30
) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 3)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)

	row.add_child(_make_wing_divider(true))

	var lbl := Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.text = title_text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if title_font != null:
		lbl.add_theme_font_override("font", title_font)
	lbl.add_theme_font_size_override("font_size", title_size)
	lbl.add_theme_color_override("font_color", COLOR_PARCHMENT_CREAM)
	lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.08, 0.96))
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.add_theme_color_override("font_shadow_color", Color(0.78, 0.67, 0.43, 0.45))
	lbl.add_theme_constant_override("shadow_offset_y", 2)
	row.add_child(lbl)

	row.add_child(_make_wing_divider(false))
	box.add_child(row)

	if not subtitle_text.is_empty():
		var sub := Label.new()
		sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sub.text = subtitle_text
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if body_font != null:
			sub.add_theme_font_override("font", body_font)
		sub.add_theme_font_size_override("font_size", 14)
		sub.add_theme_color_override("font_color", COLOR_ANTIQUE_GOLD)
		box.add_child(sub)

	return box


static func _make_wing_divider(left_wing: bool) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.custom_minimum_size = Vector2(96, 16)
	c.draw.connect(func() -> void:
		var mid_y := c.size.y * 0.5
		var x0 := 0.0 if left_wing else c.size.x
		var x1 := c.size.x - 8.0 if left_wing else 8.0
		var tip := Vector2(x1, mid_y)
		c.draw_line(Vector2(x0, mid_y), tip, Color(0.784, 0.667, 0.431, 0.55), 1.6, true)
		var d := 4.5
		c.draw_colored_polygon(PackedVector2Array([
			tip + Vector2(0, -d), tip + Vector2(d, 0),
			tip + Vector2(0, d), tip + Vector2(-d, 0)
		]), COLOR_ANTIQUE_GOLD)
	)
	return c


static func attach_card_hover(card: Control, sheen_mat: ShaderMaterial = null, base_glow: float = 0.34, hover_glow: float = 0.72) -> void:
	if card == null or not is_instance_valid(card):
		return
	card.mouse_entered.connect(func() -> void:
		if not is_instance_valid(card):
			return
		card.pivot_offset = card.size * 0.5
		var tw := card.create_tween()
		tw.set_parallel(true)
		tw.set_ease(Tween.EASE_OUT)
		tw.set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(card, "scale", Vector2(1.032, 1.032), 0.14)
		if sheen_mat != null:
			tw.tween_method(func(v: float) -> void: sheen_mat.set_shader_parameter("glow_intensity", v), base_glow, hover_glow, 0.14)
	)
	card.mouse_exited.connect(func() -> void:
		if not is_instance_valid(card):
			return
		card.pivot_offset = card.size * 0.5
		var tw := card.create_tween()
		tw.set_parallel(true)
		tw.set_ease(Tween.EASE_OUT)
		tw.set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(card, "scale", Vector2.ONE, 0.16)
		if sheen_mat != null:
			tw.tween_method(func(v: float) -> void: sheen_mat.set_shader_parameter("glow_intensity", v), hover_glow, base_glow, 0.16)
	)


static func animate_card_reveal(card: Control, delay: float = 0.0) -> void:
	if card == null or not is_instance_valid(card) or not card.is_inside_tree():
		return
	# Preserve readability & rect bounds even during headless 1-frame checks
	card.modulate = Color(1.0, 1.0, 1.0, 0.85)
	card.pivot_offset = card.size * 0.5
	card.scale = Vector2(0.95, 0.95)
	var tw := card.create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.set_parallel(true)
	tw.set_ease(Tween.EASE_OUT)
	tw.set_trans(Tween.TRANS_BACK)
	tw.tween_property(card, "scale", Vector2.ONE, 0.18)
	tw.tween_property(card, "modulate", Color.WHITE, 0.16)


static func animate_reroll_flip(cards: Array) -> void:
	for i in range(cards.size()):
		var card: Control = cards[i]
		if card == null or not is_instance_valid(card) or not card.is_inside_tree():
			continue
		card.pivot_offset = card.size * 0.5
		var tw := card.create_tween()
		if i > 0:
			tw.tween_interval(0.03 * float(i))
		tw.tween_property(card, "scale:x", 0.88, 0.07).set_ease(Tween.EASE_IN)
		tw.tween_property(card, "scale:x", 1.0, 0.11).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


static func spawn_spark_burst(host: Control, global_center: Vector2, color: Color = Color(1.0, 0.86, 0.42), count: int = 12) -> void:
	if host == null or not is_instance_valid(host) or not host.is_inside_tree():
		return
	var burst := EndlessUIBurst.new()
	var local_center := host.get_global_transform().affine_inverse() * global_center
	burst.burst_center = local_center
	burst.burst_color = color
	burst.spark_count = count
	host.add_child(burst)


static func ensure_modal_backdrop(modal: Control, aura_color: Color = Color(0.18, 0.72, 0.65), particle_biome: String = "arcane_gold") -> Control:
	if modal == null or not is_instance_valid(modal):
		return null
	var existing := modal.get_node_or_null("BackdropFX") as Control
	if existing != null:
		var old_particles := existing.get_node_or_null("Particles") as EndlessUIParticles
		if old_particles != null and old_particles.biome_id != particle_biome:
			old_particles.set_biome(particle_biome)
		return existing
	var layer := Control.new()
	layer.name = "BackdropFX"
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.clip_contents = true
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal.add_child(layer)
	# Place right after Dim (index 1) so it renders above the dim scrim and below Center content.
	var dim := modal.get_node_or_null("Dim")
	if dim != null:
		modal.move_child(layer, dim.get_index() + 1)

	var center_aura := CenterContainer.new()
	center_aura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_aura.set_anchors_preset(Control.PRESET_FULL_RECT)
	center_aura.add_child(make_core_aura(Vector2(560, 560), aura_color, COLOR_ANTIQUE_GOLD, 0.16, 0.34))
	layer.add_child(center_aura)

	var pts := make_backdrop_particles(particle_biome, 22)
	pts.name = "Particles"
	layer.add_child(pts)
	return layer


static func add_framed_card_fx(
	pick: Control,
	frame_key: String,
	accent: Color,
	card_w: float,
	card_h: float,
	sheen_offset: float = 0.0
) -> ShaderMaterial:
	var fx_margin := MarginContainer.new()
	fx_margin.name = "InnerFX"
	fx_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx_margin.clip_contents = true
	fx_margin.add_theme_constant_override(&"margin_left", roundi(card_w * 0.085))
	fx_margin.add_theme_constant_override(&"margin_right", roundi(card_w * 0.085))
	fx_margin.add_theme_constant_override(&"margin_top", roundi(card_h * 0.085))
	fx_margin.add_theme_constant_override(&"margin_bottom", roundi(card_h * 0.095))
	pick.add_child(fx_margin)

	var sheen_rect := ColorRect.new()
	sheen_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheen_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	sheen_rect.color = Color.WHITE
	var mat := make_sheen_material(accent, COLOR_ANTIQUE_GOLD, 0.32, sheen_offset, 0.24, 0.22, 1.0)
	sheen_rect.material = mat
	fx_margin.add_child(sheen_rect)

	var p_biome := frame_key
	if p_biome == "forest_sword":
		p_biome = "forest_swamp"
	var particles := make_card_particles(p_biome, 14)
	fx_margin.add_child(particles)
	return mat
