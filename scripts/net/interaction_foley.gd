class_name InteractionFoley
extends AudioStreamPlayer
## Quiet local paper and cloth sounds; no provider or music generation.
var sounds: Dictionary={}
func _ready() -> void:
	volume_db=-21
	for kind in ["paper","page","steps","chalk"]:sounds[kind]=make_sound(kind)

func make_sound(kind: String) -> AudioStreamWAV:
	var audio:=AudioStreamWAV.new();audio.format=AudioStreamWAV.FORMAT_16_BITS;audio.mix_rate=22050
	var rng:=RandomNumberGenerator.new();rng.seed=kind.hash()
	var length:=.45 if kind=="steps" else .24 if kind=="paper" else .14
	var raw:=PackedByteArray();var low:=0.0
	for i in range(int(length*audio.mix_rate)):
		var t:=float(i)/audio.mix_rate
		var noise:=rng.randf_range(-1,1);low=lerpf(low,noise,.12)
		var envelope:=sin(PI*t/length)*exp(-t*3)
		var value: float=(noise-low)*envelope*.15
		if kind=="steps":
			var beat: float=fmod(t,.22)
			value=(low*.4+sin(beat*TAU*85)*.16)*exp(-beat*35)
		elif kind=="chalk":value=low*envelope*.8
		var sample:=clampi(int(value*32767),-32767,32767)
		raw.append(sample&255);raw.append((sample>>8)&255)
	audio.data=raw;return audio

func cue(kind: String) -> void:
	if not sounds.has(kind):return
	stream=sounds[kind];play()
