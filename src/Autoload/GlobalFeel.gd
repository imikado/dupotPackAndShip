extends Node

## Sensations : arret sur image et vibrations. Purement cosmetique : aucune
## regle ne depend de ces effets.

const HITSTOP_SCALE := 0.05
const HITSTOP_MAX := 0.06

var _stopped := false


## Fige presque le jeu un court instant ; les appels ne se cumulent pas
func hitstop(seconds := 0.05) -> void:
	if _stopped or GlobalGame.test_mode:
		return
	_stopped = true
	Engine.time_scale = HITSTOP_SCALE
	# Timer actif en pause et insensible a l'echelle de temps
	await get_tree().create_timer(minf(seconds, HITSTOP_MAX), true, false, true).timeout
	Engine.time_scale = 1.0
	_stopped = false


## Manettes connectees, et le telephone lui-meme sur mobile
func rumble(weak: float, strong: float, seconds: float) -> void:
	if !GlobalGame.vibration or GlobalGame.test_mode:
		return
	for pad in Input.get_connected_joypads():
		Input.start_joy_vibration(pad, weak, strong, seconds)
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(int(seconds * 1000.0))


func shake_allowed() -> bool:
	return GlobalGame.screen_shake
