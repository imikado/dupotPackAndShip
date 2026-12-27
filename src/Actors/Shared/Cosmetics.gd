class_name Cosmetics
extends RefCounted

## Apparences achetees a la boutique (GlobalProgress.equipped) : tenue de
## Gordon et couleur des vehicules. Rien d'equipe : textures d'origine.

const Recolor := preload("res://src/Actors/Props/Vehicle/Recolor.gd")
const OUTFIT_SHADER := preload("res://src/Actors/Players/Gordon/outfit.gdshader")
# Teintes de la tenue dans les sprites : pantalon, pli, sangle, boucle.
# Le pelage et le contour n'y figurent pas
const OUTFIT_FROM := ["3f3f74", "2c2c56", "e8943a", "f6d678"]
const OUTFITS := {
	"outfit_red": ["ac3232", "7a2030", "eeeeee", "ffffff"],
	"outfit_gold": ["d9a52e", "9c6f1c", "37946e", "8fe0a8"],
}
# id -> [teinte, saturation, valeur]
const PAINTS := {
	"paint_violet": [0.79, 0.9, 1.3],
	"paint_gold": [0.1, 1.0, 1.9],
}

static var _cache := {}


static func _equipped(slot: String) -> String:
	return GlobalProgress.equipped.get(slot, "")


## Materiau de la tenue equipee (ou de `id`), null pour la tenue d'origine
static func outfit_material(id := _equipped("outfit")) -> ShaderMaterial:
	if !OUTFITS.has(id):
		return null
	var material := ShaderMaterial.new()
	material.shader = OUTFIT_SHADER
	for i in OUTFIT_FROM.size():
		material.set_shader_parameter("from_%d" % i, Color(OUTFIT_FROM[i] as String))
		material.set_shader_parameter("to_%d" % i, Color(OUTFITS[id][i] as String))
	return material


## Meme remplacement applique a l'image : pour la ville 3D, qui a son shader
static func outfit_texture(texture: Texture2D, id := _equipped("outfit")) -> Texture2D:
	if !OUTFITS.has(id):
		return texture
	var key := "%s|%s" % [texture.resource_path, id]
	if !_cache.has(key):
		var image: Image = texture.get_image()
		if image.is_compressed():
			image.decompress()
		image.convert(Image.FORMAT_RGBA8)
		for y in image.get_height():
			for x in image.get_width():
				var color := image.get_pixel(x, y)
				var at := OUTFIT_FROM.find(color.to_html(false))
				if at >= 0 and color.a > 0.0:
					image.set_pixel(x, y, Color(Color(OUTFITS[id][at] as String), color.a))
		_cache[key] = ImageTexture.create_from_image(image)
	return _cache[key]


## Sprite de vehicule, repeint selon la couleur equipee (ou `id`)
static func painted(path: String, id := _equipped("paint")) -> Texture2D:
	if !PAINTS.has(id):
		return load(path)
	var key := "%s|%s" % [path, id]
	if !_cache.has(key):
		var paint: Array = PAINTS[id]
		var texture: Texture2D = load(path)
		_cache[key] = ImageTexture.create_from_image(
				Recolor.repaint(texture.get_image(), paint[0], paint[1], paint[2]))
	return _cache[key]


## Repeint les images decoupees d'un vehicule anime (quai)
static func paint_sprite(sprite: AnimatedSprite2D) -> void:
	if !PAINTS.has(_equipped("paint")):
		return
	var frames: SpriteFrames = sprite.sprite_frames.duplicate(true)
	for anim in frames.get_animation_names():
		for i in frames.get_frame_count(anim):
			var source := frames.get_frame_texture(anim, i) as AtlasTexture
			var view := AtlasTexture.new()
			view.atlas = painted(source.atlas.resource_path)
			view.region = source.region
			frames.set_frame(anim, i, view, frames.get_frame_duration(anim, i))
	sprite.sprite_frames = frames
	sprite.play("idle")
