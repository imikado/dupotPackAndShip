class_name TRex
extends Node2D

## Le T-Rex de Save the Sheep pousse un chariot le long d'une allee, puis sort
## de l'ecran ; aucune collision.
## - Bonus (kind = coffee / clock) : au passage de drop_x le chariot cahote et
##   un objet tombe : signal dropped(kind, pos), la scene y pose le bonus.
## - Reassort (deliveries non vide, kind = produit) : chariot de cartons ; au
##   passage de chaque armoire il lui lance ses cartons, puis appelle done.
## Origine aux pieds (monde trie en Y). TRex/trex-idle.png : 4 cadres 64x64
## de Save the Sheep (tourne a droite) ; TRex/cart.png : chariot genere.

signal dropped(kind: String, pos: Vector2)

# Zone devant le T-Rex (chariot compris) qui bouscule, et force du choc
const BUMP_BACK := 12.0
const BUMP_FRONT := 44.0
const BUMP_HALF_Y := 14.0
const BUMP_PUSH := Vector2(220, 110)

const SPEED := 46.0
const DELIVERY_SPEED := 80.0
const LOAD := [Vector2(-5, -15), Vector2(6, -15), Vector2(0, -24)]
const FALL_TIME := 0.45
const TOSS_TIME := 0.4
const SCREEN_W := 480.0
# Cartons visibles lances par armoire (le reste est sous-entendu)
const MAX_TOSSED := 2

var kind := "coffee"
var direction := 1.0
var drop_x := 240.0
var floor_clamp: Callable
## Reassort : [{x, target (Vector2, global), count, done (Callable)}]
var deliveries: Array = []
## Carte T-Rex presse : Gordon, bouscule une fois au passage (null sinon)
var bump_target: Gordon = null

const SCENE := "res://src/Actors/Props/TRex.tscn"

var _load: Array[Sprite2D] = []
var _anim_time := 0.0
var _dropped := false
var _restock := false

@onready var _trex: Sprite2D = $TRex
@onready var _cart: Node2D = $Cart
@onready var _cart_body: Sprite2D = $Cart/Body


static func create() -> TRex:
	return load(SCENE).instantiate()


func _ready() -> void:
	scale.x = direction
	_restock = !deliveries.is_empty()
	GlobalAudio.play_sfx("roar", 0.05, -6.0)
	# armoires dans l'ordre de passage
	deliveries.sort_custom(func(a, b): return a.x * direction < b.x * direction)
	var visible_count := LOAD.size()
	if _restock:
		visible_count = 0
		for d in deliveries:
			visible_count += mini(d.count, MAX_TOSSED)
		visible_count = mini(visible_count, LOAD.size())
	var tex := _load_texture()
	for i in visible_count:
		var item := Sprite2D.new()
		item.texture = tex
		item.position = LOAD[i]
		item.material = Ui.actor_outline("pickup")
		# au retour (scale.x = -1) les objets restent lisibles
		item.scale.x = direction
		_cart.add_child(item)
		# derriere la caisse du chariot
		_cart.move_child(item, _cart_body.get_index())
		_load.append(item)


# Bonus : son icone ; reassort : un petit carton du produit
func _load_texture() -> Texture2D:
	if !_restock:
		return load("res://src/Actors/Props/PowerUp/powerup-%s.png" % kind)
	var crate := AtlasTexture.new()
	crate.atlas = load("res://src/Actors/Props/Shelf/crates-%s.png" % kind)
	crate.region = Rect2(0, 0, 11, 10)
	return crate


func _process(delta: float) -> void:
	position.x += direction * (DELIVERY_SPEED if _restock else SPEED) * delta
	_anim_time += delta
	_trex.frame = int(_anim_time * 8.0) % 4
	# roues sur le carrelage : le chariot vibre un peu
	_cart.position.y = -1.0 if int(_anim_time * 12.0) % 2 == 0 else 0.0
	_check_bump()
	if _restock:
		if !deliveries.is_empty() and (position.x + direction * _cart.position.x - deliveries[0].x) * direction >= 0.0:
			_deliver(deliveries.pop_front())
	elif !_dropped and (position.x - drop_x) * direction >= 0.0:
		_dropped = true
		_drop()
	if position.x < -80.0 or position.x > SCREEN_W + 80.0:
		# sorti avant la fin (ne devrait pas arriver) : livrer quand meme
		for d in deliveries:
			d.done.call()
		deliveries.clear()
		queue_free()


func _check_bump() -> void:
	if bump_target == null or bump_target.frozen:
		return
	var ahead := (bump_target.position.x - position.x) * direction
	var side := bump_target.position.y - position.y
	if ahead < -BUMP_BACK or ahead > BUMP_FRONT or absf(side) > BUMP_HALF_Y:
		return
	bump_target.bump(Vector2(direction * BUMP_PUSH.x, BUMP_PUSH.y if side >= 0.0 else -BUMP_PUSH.y))
	bump_target = null


# Le reste du chargement saute au cahot
func _jolt() -> void:
	for other in _load:
		var hop := other.create_tween()
		hop.tween_property(other, "position:y", other.position.y - 4.0, 0.08)
		hop.tween_property(other, "position:y", other.position.y, 0.12)
	GlobalAudio.play_sfx("ui_move", 0.1, -2.0, 0.8)


# Objet qui quitte le chariot et retombe en cloche sur end
func _fly(item: Sprite2D, end: Vector2, height: float, time: float, spin: bool, on_land: Callable) -> void:
	var flying := Sprite2D.new()
	flying.texture = item.texture
	flying.material = item.material
	flying.z_index = 25
	get_parent().add_child(flying)
	var start := item.global_position
	flying.global_position = start
	item.queue_free()
	var arc := func(t: float) -> void:
		flying.global_position = start.lerp(end, t) + Vector2(0, -height * 4.0 * t * (1.0 - t))
		if spin:
			flying.rotation = t * TAU * direction
	var tween := flying.create_tween()
	tween.tween_method(arc, 0.0, 1.0, time)
	tween.tween_callback(func():
		flying.queue_free()
		on_land.call())


# Bonus : l'objet du dessus saute du chariot et retombe devant, au sol
func _drop() -> void:
	var item: Sprite2D = _load.pop_back()
	var land := position + Vector2(direction * randf_range(36.0, 52.0), randf_range(-4.0, 6.0))
	if floor_clamp.is_valid():
		land = floor_clamp.call(land)
	_jolt()
	_fly(item, land + Vector2(0, -11), 22.0, FALL_TIME, true, func(): dropped.emit(kind, land))


# Reassort : les cartons volent un a un jusqu'a l'armoire ; done au dernier
func _deliver(d: Dictionary) -> void:
	var tossed := mini(mini(d.count, MAX_TOSSED), _load.size())
	if tossed == 0:
		d.done.call()
		return
	_jolt()
	for i in tossed:
		var item: Sprite2D = _load.pop_back()
		var end: Vector2 = d.target + Vector2(i * 12, 0)
		var last := i == tossed - 1
		var toss := func():
			_fly(item, end, 16.0, TOSS_TIME, false, func():
				GlobalAudio.play_sfx("action", 0.05, -6.0, 1.2)
				if last:
					d.done.call())
		if i == 0:
			toss.call()
		else:
			# Tween lie au T-Rex (il meurt avec lui) : un timer du SceneTree
			# survivrait au noeud et rappellerait une instance liberee apres
			# un changement de scene.
			var wait := create_tween()
			wait.tween_interval(0.12 * i)
			wait.tween_callback(toss)
