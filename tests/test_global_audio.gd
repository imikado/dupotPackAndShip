extends TestCase

## GlobalAudio : bruitages charges, boucle de moteur

var _sfx_enabled := true


func before_each() -> void:
	# sans set_sound_enabled : les vrais reglages ne sont pas ecrits
	_sfx_enabled = GlobalAudio.sfx_enabled
	GlobalAudio.sfx_enabled = true


func after_each() -> void:
	GlobalAudio.engine_stop()
	GlobalAudio.sfx_enabled = _sfx_enabled


func test_every_listed_sound_has_a_stream() -> void:
	for sfx_name in GlobalAudio.SFX_LIST:
		assert_not_null(GlobalAudio._streams.get(sfx_name), sfx_name)


func test_engine_loops_and_stops() -> void:
	GlobalAudio.engine(0.5)
	assert_true(GlobalAudio._engine.playing, "moteur en marche")
	var stream := GlobalAudio._engine.stream as AudioStreamWAV
	assert_eq(stream.loop_mode, AudioStreamWAV.LOOP_FORWARD, "en boucle")
	assert_eq(stream.loop_end, 11025, "boucle de 0,5 s")
	GlobalAudio.engine_stop()
	assert_false(GlobalAudio._engine.playing, "moteur coupe")


func test_engine_pitch_is_bounded() -> void:
	assert_almost(GlobalAudio.engine_pitch(-1.0), 0.7, 0.001)
	assert_almost(GlobalAudio.engine_pitch(5.0), 1.6, 0.001)
	assert_almost(GlobalAudio.engine_pitch(0.0, true), 0.7 * GlobalAudio.ENGINE_ELECTRIC_PITCH, 0.001)
	assert_almost(GlobalAudio.engine_pitch(5.0, true), 1.6 * GlobalAudio.ENGINE_ELECTRIC_PITCH, 0.001)


func test_electric_engine_is_quieter() -> void:
	GlobalAudio.engine(0.5)
	var thermal := GlobalAudio._engine.volume_db
	GlobalAudio.engine(0.5, true)
	assert_true(GlobalAudio._engine.volume_db < thermal, "plus discret")
