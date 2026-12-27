@tool
class_name Ui
extends RefCounted

## Briques d'interface communes, dans le style des ecrans de Save The Sheep.

const COLOR_GOLD := Color(1, 0.839216, 0.360784)
const COLOR_TEXT := Color(0.92549, 0.937255, 1)
const COLOR_DIM := Color(0.627451, 0.647059, 0.960784)
const COLOR_DARK := Color(0, 0, 0.0588235)
const COLOR_OUTLINE := Color(0.039, 0.055, 0.165)
const COLOR_SHADOW := Color(0.0, 0.129, 0.22)
const COLOR_RED := Color(1, 0.36, 0.36)
const COLOR_GREEN := Color(0.47, 1, 0.47)

const SCREEN := Vector2(480, 270)
## Duree commune des fondus et ouvertures de panneaux
const FADE_TIME := 0.12

const SKY_SHADER := preload("res://src/Levels/Shared/night_sky.gdshader")
const OUTLINE_SHADER := preload("res://src/UI/Screens/title_outline.gdshader")


const FONT := preload("res://src/UI/Controls/Shared/Pixeled.ttf")
static var _compact_fonts := {}


## Pixeled a un interligne tres haut : on le resserre comme la FontVariation
## des gros boutons de Save The Sheep
static func compact_font(size: int) -> FontVariation:
	if !_compact_fonts.has(size):
		var font := FontVariation.new()
		font.base_font = FONT
		font.spacing_top = -int(round(size * 0.75))
		font.spacing_bottom = -int(round(size * 0.4))
		_compact_fonts[size] = font
	return _compact_fonts[size]


## Ellipse (ou anneau) en pixels du jeu, ligne par ligne sans recouvrement :
## draw_circle / draw_arc seraient lisses a l'ecran (rendu en 1440x810)
static func draw_pixel_ellipse(ci: CanvasItem, center: Vector2, rx: float, ry: float, color: Color, ring := false) -> void:
	center = center.round()
	var h := int(ceil(ry))
	for y in range(-h, h):
		var w := _ellipse_half_width(rx, ry, y)
		if w <= 0:
			continue
		var inner := _ellipse_half_width(rx - 1.0, ry - 1.0, y) if ring else 0
		if inner <= 0:
			ci.draw_rect(Rect2(center.x - w, center.y + y, 2 * w, 1), color)
		else:
			var side := maxi(1, w - inner)
			ci.draw_rect(Rect2(center.x - w, center.y + y, side, 1), color)
			ci.draw_rect(Rect2(center.x + w - side, center.y + y, side, 1), color)


static func _ellipse_half_width(rx: float, ry: float, row: int) -> int:
	if rx <= 0.0 or ry <= 0.0:
		return 0
	var fy := (row + 0.5) / ry
	if absf(fy) >= 1.0:
		return 0
	return int(round(rx * sqrt(1.0 - fy * fy)))


## Degrade vertical en bandes d'un pixel du jeu (filtre nearest)
static func pixel_gradient(size: Vector2, top: Color, bottom: Color) -> GradientTexture2D:
	var gradient := GradientTexture2D.new()
	gradient.gradient = Gradient.new()
	gradient.gradient.set_color(0, top)
	gradient.gradient.set_color(1, bottom)
	gradient.fill_from = Vector2(0, 0)
	gradient.fill_to = Vector2(0, 1)
	gradient.width = 1
	gradient.height = maxi(1, int(size.y))
	return gradient


static func label(text: String, size := 8, color := COLOR_TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", compact_font(size))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


## Gros texte de titre : contour sombre et ombre portee, comme title.png
static func title(text: String, size := 32, color := COLOR_GOLD) -> Label:
	var l := label(text, size, color)
	var px := int(size / 8.0)
	l.add_theme_color_override("font_outline_color", COLOR_OUTLINE)
	l.add_theme_constant_override("outline_size", px * 2)
	l.add_theme_color_override("font_shadow_color", COLOR_SHADOW)
	l.add_theme_constant_override("shadow_offset_x", px)
	l.add_theme_constant_override("shadow_offset_y", px)
	l.add_theme_constant_override("shadow_outline_size", px * 2)
	return l


## Titre d'ecran (boutique, scores, fin de partie) : meme taille, meme hauteur
static func screen_title(parent: Node, key: String, color := COLOR_GOLD) -> Label:
	var l := title(key, 16, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(SCREEN.x, 24)
	l.position = Vector2(0, 4)
	parent.add_child(l)
	return l


static func big_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = &"BigButton"
	b.focus_mode = Control.FOCUS_ALL
	smooth_button(b)
	return b


## Petit bouton (police 8) avec les memes textures que les gros
static func small_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", compact_font(8))
	b.add_theme_font_size_override("font_size", 8)
	b.custom_minimum_size = Vector2(0, 15)
	return b


## Reglage SON / TACTILE d'un menu pause : le texte suit le signal du reglage
## (une methode, deconnectee d'office quand le bouton est libere)
class SettingToggle extends Button:
	var sound := true

	func _ready() -> void:
		auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		if sound:
			GlobalAudio.sound_toggled.connect(_refresh)
			pressed.connect(GlobalAudio.toggle_sound)
			_refresh(GlobalAudio.is_sound_enabled())
		else:
			GlobalInput.touch_mode_changed.connect(_refresh)
			pressed.connect(GlobalInput.toggle_touch_mode)
			_refresh(GlobalInput.is_touch_mode())

	func _refresh(on: bool) -> void:
		var caption := "OPTIONS_SOUND" if sound else "CONTROLS_TOUCH"
		text = "%s : %s" % [tr(caption), tr("OPTIONS_ON" if on else "OPTIONS_OFF")]


## Ajoute les boutons SON et TACTILE a la colonne d'une pause, juste avant
## `before` (pas de tactile sur Fire TV)
static func add_setting_toggles(column: VBoxContainer, before: Control) -> void:
	for sound: bool in [true, false]:
		if !sound and OS.has_feature("firetv"):
			continue
		var b := SettingToggle.new()
		b.sound = sound
		b.name = "SoundToggle" if sound else "TouchToggle"
		b.theme_type_variation = &"BigButton"
		b.focus_mode = Control.FOCUS_ALL
		smooth_button(b)
		column.add_child(b)
		column.move_child(b, before.get_index())


## Survol souris = focus (une seule surbrillance) et petit rebond au focus
static func smooth_button(b: Button) -> void:
	b.resized.connect(func(): b.pivot_offset = b.size / 2)
	b.mouse_entered.connect(func():
		if b.focus_mode != Control.FOCUS_NONE and !b.disabled and b.is_visible_in_tree():
			b.grab_focus())
	b.focus_entered.connect(func(): pop(b, 1.06, 0.15))


## Rangee de boutons de meme largeur, centree horizontalement a la hauteur y
static func button_row(parent: Control, texts: Array, y: float, width := 116.0) -> Array[Button]:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.position = Vector2(0, y)
	row.size = Vector2(SCREEN.x, 0)
	parent.add_child(row)
	var buttons: Array[Button] = []
	for text in texts:
		var b := big_button(text)
		b.custom_minimum_size = Vector2(width, 0)
		row.add_child(b)
		buttons.append(b)
	return buttons


## Bandeau central du HUD : centre a l'ecran, mais toujours entre les panneaux
## de gauche (facultatif) et de droite, avec `gap` px d'ecart
static func keep_between(panel: Control, left: Control, right: Control, gap := 4.0) -> void:
	var place := func():
		panel.size = panel.get_combined_minimum_size()
		var low := left.position.x + left.size.x + gap if left else gap
		var high := maxf(low, right.position.x - gap - panel.size.x)
		panel.position.x = clampf(roundf((SCREEN.x - panel.size.x) / 2.0), low, high)
	for node: Control in [panel, left, right]:
		if node:
			node.resized.connect(place)
			node.minimum_size_changed.connect(place, CONNECT_DEFERRED)
	place.call_deferred()


## Fond assombri + panneau centre (cache au depart), comme les panneaux du menu.
## Renvoie la colonne du panneau ; le fond est dans get_meta("overlay").
static func overlay_panel(parent: Node, title_key: String, width: float) -> VBoxContainer:
	var overlay := Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.visible = false
	parent.add_child(overlay)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.10, 0.75)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(width, 0)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)

	var heading := title(title_key, 16, COLOR_GOLD)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)

	register_overlay(column)
	return column


## Branche un overlay construit dans l'editeur (Overlay > Dim + Center >
## PanelContainer > VBoxContainer) sur show_overlay / is_overlay_open
static func register_overlay(column: VBoxContainer) -> void:
	var panel := column.get_parent() as Control
	var overlay := panel.get_parent().get_parent() as Control
	panel.resized.connect(func(): panel.pivot_offset = panel.size / 2)
	overlay.set_meta("panel", panel)
	overlay.set_meta("column", column)
	column.set_meta("overlay", overlay)


## Groupe des overlays ouverts : TouchControls masque ses commandes tant
## qu'il n'est pas vide
const OVERLAY_GROUP := "ui_overlay_open"


## Ouverture / fermeture animee d'un overlay_panel ; a l'ouverture, focus sur
## son premier bouton
static func show_overlay(column: VBoxContainer, show: bool) -> void:
	var overlay: Control = column.get_meta("overlay")
	var panel: Control = overlay.get_meta("panel")
	if overlay.has_meta("tween"):
		(overlay.get_meta("tween") as Tween).kill()
	var tween := overlay.create_tween().set_parallel()
	overlay.set_meta("tween", tween)
	overlay.set_meta("open", show)
	# Des l'appel, sans attendre la fin du tween
	if show:
		overlay.add_to_group(OVERLAY_GROUP)
	elif overlay.is_in_group(OVERLAY_GROUP):
		overlay.remove_from_group(OVERLAY_GROUP)
	if show:
		overlay.visible = true
		overlay.modulate.a = 0.0
		panel.scale = Vector2(0.9, 0.9)
		tween.tween_property(overlay, "modulate:a", 1.0, FADE_TIME)
		tween.tween_property(panel, "scale", Vector2.ONE, FADE_TIME * 1.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		for child in column.get_children():
			if child is Button or (child is Container and child.get_child_count() > 0):
				var b: Control = child if child is Button else _first_button(child)
				if b:
					b.grab_focus()
					break
	else:
		tween.tween_property(overlay, "modulate:a", 0.0, FADE_TIME)
		tween.tween_property(panel, "scale", Vector2(0.95, 0.95), FADE_TIME)
		tween.chain().tween_callback(func(): overlay.visible = false)


static func is_overlay_open(column: VBoxContainer) -> bool:
	return column.get_meta("overlay").get_meta("open", false)


static func _first_button(node: Node) -> Button:
	for child in node.get_children():
		if child is Button and child.focus_mode != Control.FOCUS_NONE:
			return child
	return null


## Fond de ciel etoile plein ecran (shader de Save The Sheep)
## Numero de version du projet (application/config/version), ex. "v0.2.0"
static func version_text() -> String:
	return "v" + str(ProjectSettings.get_setting("application/config/version", ""))


## Petit numero de version en bas a gauche d'un ecran
static func version_label(parent: Node) -> Label:
	var l := label(version_text(), 8, COLOR_DIM)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.position = Vector2(6, SCREEN.y - 14)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


static func sky(parent: Node, show_moon := true, moon_position := Vector2(0.06, 0.12)) -> ColorRect:
	var mat := ShaderMaterial.new()
	mat.shader = SKY_SHADER
	mat.set_shader_parameter("star_cell", 8.0)
	mat.set_shader_parameter("star_density", 0.12)
	mat.set_shader_parameter("show_moon", show_moon)
	mat.set_shader_parameter("moon_position", moon_position)
	var rect := ColorRect.new()
	rect.material = mat
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	return rect


## Contour 1 px des acteurs (outline.gdshader de Save the Sheep) : halo clair
## sur fond sombre, liseré sombre sur fond clair ; kind = "ally" ou "pickup"
static func actor_outline(kind := "ally") -> ShaderMaterial:
	return load("res://src/Actors/Shared/outline_%s.tres" % kind)


static func outline_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = OUTLINE_SHADER
	return mat


## Animation decoupee dans une bande d'images carrees
static func add_strip(frames: SpriteFrames, anim: String, path: String, frame_size: Vector2i, fps := 8.0, loop := true) -> void:
	var tex: Texture2D = load(path)
	frames.add_animation(anim)
	frames.set_animation_speed(anim, fps)
	frames.set_animation_loop(anim, loop)
	var count := int(tex.get_width() / frame_size.x)
	for i in count:
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(i * frame_size.x, 0, frame_size.x, frame_size.y)
		frames.add_frame(anim, atlas)


static func gordon_frames() -> SpriteFrames:
	return load("res://src/Actors/Players/Gordon/gordon_frames.tres")


static func product_texture(product: String) -> Texture2D:
	return load("res://src/Actors/Props/Products/product-%s.png" % product)


## Petit rebond d'un noeud (scale), pour les feedbacks
static func pop(node: CanvasItem, amount := 1.3, duration := 0.25) -> void:
	var tween := node.create_tween()
	node.scale = Vector2(amount, amount)
	tween.tween_property(node, "scale", Vector2.ONE, duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


static func shake(node: Node2D, strength := 2.0, duration := 0.25) -> void:
	if !GlobalFeel.shake_allowed():
		return
	var base := node.position
	var tween := node.create_tween()
	var steps := 6
	for i in steps:
		var offset := Vector2(randf_range(-strength, strength), randf_range(-strength * 0.5, strength * 0.5))
		tween.tween_property(node, "position", base + offset, duration / steps)
	tween.tween_property(node, "position", base, 0.03)


const CONFETTI_COLORS := [COLOR_GOLD, COLOR_GREEN, COLOR_RED, Color(0.62, 0.5, 1.0), COLOR_TEXT]

## Confettis pixel : petits carres qui jaillissent, retombent et s'effacent
static func confetti(parent: Node, pos: Vector2, count := 18) -> void:
	for i in count:
		var bit := ColorRect.new()
		bit.color = CONFETTI_COLORS[i % CONFETTI_COLORS.size()]
		bit.size = Vector2(2, 2) if randf() < 0.6 else Vector2(3, 2)
		bit.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bit.z_index = 30
		bit.position = pos
		parent.add_child(bit)
		var velocity := Vector2(randf_range(-70, 70), randf_range(-120, -50))
		var duration := randf_range(0.6, 0.9)
		var start := pos
		var tween := bit.create_tween()
		tween.tween_method(func(t: float):
			bit.position = (start + velocity * t + Vector2(0, 260) * t * t).round(), 0.0, duration, duration)
		tween.parallel().tween_property(bit, "modulate:a", 0.0, duration * 0.4).set_delay(duration * 0.6)
		tween.tween_callback(bit.queue_free)


## Gros texte (« +15 ») qui apparait en pop, monte et s'efface
static func rising_text(parent: Node, text: String, pos: Vector2, color: Color, size := 16) -> Label:
	var l := title(text, size, color)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.z_index = 30
	parent.add_child(l)
	l.reset_size()
	l.position = pos - Vector2(l.size.x / 2, l.size.y / 2)
	var screen := l.get_viewport_rect().size
	l.position.x = clampf(l.position.x, 2.0, screen.x - l.size.x - 2.0)
	l.pivot_offset = l.size / 2
	l.scale = Vector2(1.8, 1.8)
	var tween := l.create_tween()
	tween.tween_property(l, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(l, "position:y", l.position.y - 24, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(l, "modulate:a", 0.0, 0.3).set_delay(0.6)
	tween.tween_callback(l.queue_free)
	return l


## Tampon encadre et incline qui arrive en grand et claque a sa taille ;
## reste affiche (le parent gere sa disparition)
static func stamp(parent: Node, text_key: String, pos: Vector2, color := COLOR_RED, angle := -0.25) -> Label:
	var l := label(text_key, 8, color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.z_index = 30
	l.add_theme_color_override("font_outline_color", COLOR_OUTLINE)
	l.add_theme_constant_override("outline_size", 2)
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color(0, 0, 0, 0)
	frame.set_border_width_all(1)
	frame.border_color = color
	frame.anti_aliasing = false
	frame.content_margin_left = 3
	frame.content_margin_right = 2
	frame.content_margin_top = 1
	frame.content_margin_bottom = 1
	l.add_theme_stylebox_override("normal", frame)
	parent.add_child(l)
	l.reset_size()
	l.position = pos - l.size / 2
	l.pivot_offset = l.size / 2
	l.rotation = angle
	l.scale = Vector2(2.5, 2.5)
	l.modulate.a = 0.0
	var tween := l.create_tween()
	tween.tween_property(l, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(l, "modulate:a", 1.0, 0.08)
	return l
