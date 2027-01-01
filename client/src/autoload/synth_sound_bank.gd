class_name SynthSoundBank
extends RefCounted
## Процедурный PCM-синтезатор звуковых откликов интерфейса и эмбиент-дрона ЦОД (US-601, 0 внешних аудиофайлов).

const SAMPLE_RATE := 22050


static func build_all_streams() -> Dictionary:
	return {
		"tap": _synth_tone_sequence([{"freq": 760.0, "end_freq": 980.0, "dur": 0.026, "amp": 0.24}]),
		"upgrade": _synth_tone_sequence([
			{"freq": 523.25, "end_freq": 523.25, "dur": 0.045, "amp": 0.26},
			{"freq": 659.25, "end_freq": 659.25, "dur": 0.045, "amp": 0.28},
			{"freq": 783.99, "end_freq": 830.61, "dur": 0.065, "amp": 0.30},
		]),
		"fabricate": _synth_tone_sequence([
			{"freq": 440.0, "end_freq": 660.0, "dur": 0.055, "amp": 0.26},
			{"freq": 660.0, "end_freq": 880.0, "dur": 0.055, "amp": 0.28},
			{"freq": 1174.66, "end_freq": 1318.51, "dur": 0.085, "amp": 0.30},
		]),
		"victory": _synth_tone_sequence([
			{"freq": 587.33, "end_freq": 587.33, "dur": 0.050, "amp": 0.26},
			{"freq": 739.99, "end_freq": 739.99, "dur": 0.050, "amp": 0.28},
			{"freq": 880.00, "end_freq": 880.00, "dur": 0.055, "amp": 0.28},
			{"freq": 1174.66, "end_freq": 1174.66, "dur": 0.095, "amp": 0.32},
		]),
		"alert": _synth_tone_sequence([
			{"freq": 250.0, "end_freq": 215.0, "dur": 0.075, "amp": 0.30},
			{"freq": 205.0, "end_freq": 170.0, "dur": 0.090, "amp": 0.30},
		]),
		"ambient_drone": _synth_ambient_loop(2.0),
	}


static func _synth_tone_sequence(segments: Array) -> AudioStreamWAV:
	var total_samples := 0
	for seg in segments:
		total_samples += maxi(1, int(roundf(float(seg.get("dur", 0.04)) * float(SAMPLE_RATE))))

	var pcm := PackedByteArray()
	pcm.resize(total_samples * 2)
	var write_idx := 0
	var phase := 0.0

	for seg in segments:
		var count := maxi(1, int(roundf(float(seg.get("dur", 0.04)) * float(SAMPLE_RATE))))
		var f0 := float(seg.get("freq", 440.0))
		var f1 := float(seg.get("end_freq", f0))
		var amp := float(seg.get("amp", 0.25))
		for i in range(count):
			var t := float(i) / float(maxi(1, count - 1))
			var freq := lerpf(f0, f1, t)
			phase = fmod(phase + TAU * freq / float(SAMPLE_RATE), TAU)
			# Мягкая огибающая атаки и спада без щелчков
			var attack := clampf(float(i) / 48.0, 0.0, 1.0)
			var decay := 1.0 - t * 0.72
			var wave := (sin(phase) * 0.78 + sin(phase * 2.0) * 0.22) * amp * attack * decay
			var s16 := clampi(int(roundf(wave * 32767.0)), -32768, 32767)
			pcm.encode_s16(write_idx, s16)
			write_idx += 2

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = pcm
	return wav


static func _synth_ambient_loop(duration_sec: float) -> AudioStreamWAV:
	var samples := int(roundf(duration_sec * float(SAMPLE_RATE)))
	var pcm := PackedByteArray()
	pcm.resize(samples * 2)
	# Целое число периодов на длине буфера для бесшовного цикла (65 Hz, 97.5 Hz, 130 Hz)
	for i in range(samples):
		var t := float(i) / float(SAMPLE_RATE)
		var lfo := 0.82 + 0.18 * sin(TAU * 0.5 * t)
		var sig := (sin(TAU * 65.0 * t) * 0.55 + sin(TAU * 97.5 * t) * 0.28 + sin(TAU * 130.0 * t) * 0.17) * 0.10 * lfo
		var s16 := clampi(int(roundf(sig * 32767.0)), -32768, 32767)
		pcm.encode_s16(i * 2, s16)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = samples
	wav.data = pcm
	return wav
