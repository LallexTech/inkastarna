class_name FutsalAudio
extends Node

var streams: Dictionary = {}

func _ready() -> void:
	streams["kick"] = synth(110,0.10,false)
	streams["hit"] = synth(65,0.14,true)
	streams["goal"] = synth(620,0.44,false)
	streams["whistle"] = synth(1050,0.24,false)

func synth(frequency: float, duration: float, noise: bool) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	var frames: int = int(duration*wav.mix_rate)
	var data := PackedByteArray()
	data.resize(frames*2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 735
	for i in range(frames):
		var time: float = float(i)/wav.mix_rate
		var envelope: float = minf(1.0,time*160.0)*(1.0-time/duration)
		var pulse: float = sin(TAU*frequency*time*(1.0-0.12*time/duration))
		if noise: pulse = pulse*0.4+rng.randf_range(-1,1)*0.6
		data.encode_s16(i*2,int(pulse*envelope*10500))
	wav.data = data
	return wav

func play_sound(id: String) -> void:
	var sound := AudioStreamPlayer.new()
	sound.stream = streams.get(id)
	sound.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	sound.volume_db = -12
	add_child(sound)
	sound.finished.connect(sound.queue_free)
	sound.play()
