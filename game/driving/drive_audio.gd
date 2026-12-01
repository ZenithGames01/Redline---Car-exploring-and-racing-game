extends Node

const TIRE := preload("res://assets/audio/tire.wav")
const WIND := preload("res://assets/audio/wind.wav")
const RAIN := preload("res://assets/audio/rain.wav")
const SHIFT := preload("res://assets/audio/shift.wav")
const IMPACT := preload("res://assets/audio/impact.wav")
const BOOST := preload("res://assets/audio/boost.wav")
const RADIO := preload("res://assets/audio/radio.wav")
const COAST_MUSIC := preload("res://assets/audio/coast_music.wav")
const RACE_MUSIC := preload("res://assets/audio/race_music.wav")

var car: RedlineCar
var race_intensity := 0.0
var rain := 0.0
var _coast: AudioStreamPlayer
var _load: AudioStreamPlayer
var _tire: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _rain: AudioStreamPlayer
var _boost: AudioStreamPlayer
var _music: AudioStreamPlayer
var _race_music: AudioStreamPlayer
var _shift: AudioStreamPlayer
var _impact: AudioStreamPlayer
var _radio: AudioStreamPlayer
var _gear := 1
var _sample := 0.0
var _throttle := 0.0
var _music_mix := 0.0
var _exhaust := 0.0
var _last_speed := 0.0
var _last_load := 0.0
var _impact_delay := 0.0


func configure(target: RedlineCar, racer: String, throat: float) -> void:
	car = target
	_exhaust = throat
	_coast = _play(load("res://assets/audio/%s_coast.wav" % racer), "Engine")
	_load = _play(load("res://assets/audio/%s_load.wav" % racer), "Engine")
	_tire = _play(TIRE, "Effects")
	_wind = _play(WIND, "Effects")
	_rain = _play(RAIN, "Effects")
	_boost = _play(BOOST, "Engine")
	_music = _play(COAST_MUSIC, "Music")
	_race_music = _play(RACE_MUSIC, "Music")
	_shift = _play(SHIFT, "Effects", false)
	_impact = _play(IMPACT, "Effects", false)
	_radio = _play(RADIO, "Voice", false)
	_radio.process_mode = Node.PROCESS_MODE_ALWAYS
	_update_mix(0.04)


func radio_chime() -> void:
	_radio.volume_db = -15.0
	if DisplayServer.get_name() != "headless":
		_radio.play()


func _process(delta: float) -> void:
	_sample += delta
	if _sample >= 0.032:
		_update_mix(_sample)
		_sample = 0.0


func _update_mix(delta: float) -> void:
	var blend := 1.0 - exp(-9.0 * delta)
	_throttle = lerpf(_throttle, car.controls.throttle, blend)
	var pitch := lerpf(0.58, 2.55, clampf(car.rpm / car.rpm_limit, 0.0, 1.0))
	_coast.pitch_scale = pitch
	_load.pitch_scale = pitch * (1.0 - _exhaust * 0.07)
	_coast.volume_db = _volume(0.25 - _throttle * 0.18)
	_load.volume_db = _volume(0.055 + _throttle * (0.35 + _exhaust * 0.18))
	_boost.pitch_scale = 0.65 + car.rpm / car.rpm_limit * 0.72
	var boost_gain := 0.17 if car.induction == RedlineCar.Induction.TURBO else 0.1
	_boost.volume_db = _volume(car.boost * boost_gain)
	var slip := 0.0
	var rough := 0.0
	var load_change := 0.0
	for wheel in car.wheels:
		if wheel.touching:
			slip = maxf(slip, absf(wheel.slip_angle) + minf(0.8, absf(wheel.slip_ratio) * 0.28))
			rough += 0.25 if wheel.surface in ["mud", "gravel", "dirt", "snow", "sand"] else 0.0
			load_change += wheel.load
	var speed := absf(car.speed)
	_tire.pitch_scale = lerpf(1.42, 0.71, rough) + slip * 0.17
	_tire.volume_db = _volume(smoothstep(2.0, 12.0, speed) * (slip * 0.57 + rough * 0.22))
	_wind.volume_db = _volume(smoothstep(12.0, 68.0, speed) * 0.44)
	_rain.volume_db = _volume(rain * 0.45)
	_music_mix = lerpf(_music_mix, race_intensity, 1.0 - exp(-4.0 * delta))
	_music.volume_db = _volume(0.39 - _music_mix * 0.17)
	_race_music.volume_db = _volume(_music_mix * 0.38)
	_one_shots(speed, load_change, delta)


func _one_shots(speed: float, wheel_load: float, delta: float) -> void:
	if _gear != car.gear and DisplayServer.get_name() != "headless":
		_shift.volume_db = -17.0
		_shift.play()
	_gear = car.gear
	_impact_delay = maxf(0.0, _impact_delay - delta)
	var drop := _last_speed - speed
	var landing := (wheel_load - _last_load) / 65000.0
	var strike := maxf(smoothstep(3.0, 13.0, drop), smoothstep(0.28, 0.75, landing))
	var audible := DisplayServer.get_name() != "headless"
	if _impact_delay == 0.0 and strike > 0.09 and speed > 3.0 and audible:
		_impact.volume_db = _volume(strike * 0.8)
		_impact.pitch_scale = 0.72 + strike * 0.5
		_impact.play()
		_impact_delay = 0.32
	_last_speed = speed
	_last_load = wheel_load


func _play(sample: AudioStreamWAV, bus_name: String, repeats := true) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = bus_name
	player.volume_db = -70
	player.stream = sample
	if repeats:
		var loop := sample.duplicate() as AudioStreamWAV
		loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
		loop.loop_end = loop.data.size() >> 1
		player.stream = loop
	add_child(player)
	if repeats and DisplayServer.get_name() != "headless":
		player.play()
	return player


func _volume(gain: float) -> float:
	return linear_to_db(clampf(gain, 0.0003, 1.0))


func _exit_tree() -> void:
	for player: AudioStreamPlayer in get_children():
		player.stop()
