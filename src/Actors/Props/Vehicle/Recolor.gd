extends RefCounted

## Repeint la carrosserie d'un sprite de vehicule : seuls les pixels satures
## changent de teinte. Gris, noirs, vitres (bleues) et phare (jaune) restent.
## Le carton de `ecar` (tools/ecarSprites.py) est dans la plage jaune epargnee.


static func repaint(source: Image, hue: float, sat := 1.0, val := 1.0) -> Image:
	var image: Image = source.duplicate()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			if c.a == 0.0 or c.s < 0.3 or c.v < 0.1:
				continue
			if (c.h > 0.52 and c.h < 0.72) or (c.h > 0.12 and c.h < 0.2):
				continue
			image.set_pixel(x, y, Color.from_hsv(hue, minf(c.s * sat, 1.0), minf(c.v * val, 1.0), c.a))
	return image
