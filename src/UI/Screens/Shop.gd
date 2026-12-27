extends Control

## Boutique : solde du portefeuille en haut, puis la liste defilante du
## catalogue (ShopCatalog) avec prix et bouton ACHETER / EQUIPER / EQUIPE.

signal closed

const LIST_SIZE := Vector2(444, 164)
const TEXT_WIDTH := 252.0
const ICON_SIZE := UpgradePicker.ICON_SIZE
# Marge sous la derniere ligne et avant la barre de defilement
const LIST_MARGIN := 6
const MENU_SCENE := "res://src/UI/Screens/Menu.tscn"

## id -> bouton d'etat et etiquette de prix
var buttons := {}
var prices := {}
var wallet_label: Label
var menu_button: Button


func _ready() -> void:
	Ui.sky(self)
	Ui.screen_title(self, "SHOP_TITLE")

	wallet_label = Ui.label("", 8, Ui.COLOR_TEXT)
	wallet_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	wallet_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wallet_label.size = Vector2(480, 14)
	wallet_label.position = Vector2(0, 32)
	add_child(wallet_label)

	var panel := PanelContainer.new()
	panel.position = Vector2((Ui.SCREEN.x - LIST_SIZE.x) / 2, 50)
	panel.custom_minimum_size = LIST_SIZE
	add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_right", LIST_MARGIN)
	margin.add_theme_constant_override("margin_bottom", LIST_MARGIN)
	scroll.add_child(margin)
	margin.add_child(list)
	for entry in ShopCatalog.ITEMS:
		var row := _row(entry)
		list.add_child(row)
		buttons[entry.id].focus_entered.connect(_scroll_to.bind(scroll, row))

	menu_button = Ui.button_row(self, ["BUTTON_MENU"], 232)[0]
	menu_button.pressed.connect(_back)

	_refresh()
	buttons[ShopCatalog.ITEMS[0].id].grab_focus()
	GlobalAudio.play_music("menu")


# Montre toute la ligne choisie, et la marge du bas avec la derniere
func _scroll_to(scroll: ScrollContainer, row: Control) -> void:
	if row.get_index() == ShopCatalog.ITEMS.size() - 1:
		scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
	else:
		scroll.ensure_control_visible(row)


func _row(entry: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var info: Dictionary = Upgrades.CARDS.get(entry.id, {})
	row.add_child(_icon(entry))
	var texts := VBoxContainer.new()
	texts.add_theme_constant_override("separation", 0)
	texts.custom_minimum_size = Vector2(TEXT_WIDTH, 0)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_child(Ui.label(entry.name, 8, Ui.COLOR_GOLD))
	var effect := Ui.label("", 8, Ui.COLOR_TEXT)
	effect.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Effet de la carte, sinon le genre de l'article
	if info.is_empty():
		effect.text = tr("SHOP_SLOT_" + String(entry.slot).to_upper())
	else:
		effect.text = tr(info.effect).replace("\n", ", ")
	texts.add_child(effect)
	row.add_child(texts)

	var price := Ui.label(str(entry.price), 8, Ui.COLOR_GOLD)
	price.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	price.custom_minimum_size = Vector2(28, 0)
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	price.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(price)
	prices[entry.id] = price

	var button := Ui.small_button("")
	button.custom_minimum_size = Vector2(76, 20)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(_press.bind(entry.id))
	row.add_child(button)
	buttons[entry.id] = button
	return row


# Apercu : icone de la carte, Gordon dans la tenue, voiture (repeinte) ; les
# klaxons et decors n'ont qu'une place vide, pour aligner les textes
func _icon(entry: Dictionary) -> Control:
	if Upgrades.CARDS.has(entry.id):
		return UpgradePicker.icon_rect(entry.id, ICON_SIZE)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2.ONE * ICON_SIZE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	match entry.slot:
		"outfit":
			icon.texture = Ui.gordon_frames().get_frame_texture("idle", 0)
			icon.material = Cosmetics.outfit_material(entry.id)
		"vehicle", "paint":
			var view := AtlasTexture.new()
			var path := "res://src/Actors/Props/Vehicle/%s/%s_idle_right.png"
			var dir: String = "ecar" if entry.slot == "vehicle" else "car"
			view.atlas = Cosmetics.painted(path % [dir, dir], entry.id)
			view.region = Rect2(Vector2.ZERO, Vector2(150, 150))
			var used := view.atlas.get_image().get_region(Rect2i(view.region)).get_used_rect()
			view.region = Rect2(used)
			icon.texture = view
	return icon


# Le bouton reste actif meme trop cher : il garde le focus
func _press(id: String) -> void:
	var slot: String = ShopCatalog.item(id).slot
	match ShopCatalog.state(slot, id):
		ShopCatalog.State.BUY:
			if !ShopCatalog.buy(id):
				Ui.pop(prices[id])
				return
		ShopCatalog.State.EQUIP:
			GlobalProgress.equip(slot, id)
		ShopCatalog.State.EQUIPPED:
			GlobalProgress.equip(slot, "")
		ShopCatalog.State.OWNED:
			return
	GlobalAudio.play_sfx("action")
	_refresh()


func _refresh() -> void:
	wallet_label.text = tr("SHOP_WALLET") % GlobalProgress.wallet
	for id: String in buttons:
		var entry := ShopCatalog.item(id)
		var state := ShopCatalog.state(entry.slot, id)
		buttons[id].text = ShopCatalog.STATE_KEYS[state]
		var price: Label = prices[id]
		# Le prix disparait une fois achete, sans deplacer la ligne
		price.modulate.a = 1.0 if state == ShopCatalog.State.BUY else 0.0
		price.add_theme_color_override("font_color", Ui.COLOR_GOLD if GlobalProgress.wallet >= entry.price else Ui.COLOR_RED)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_back()


func _back() -> void:
	closed.emit()
	if GlobalGame.test_mode:
		return
	GlobalTransition.change_scene(MENU_SCENE)
