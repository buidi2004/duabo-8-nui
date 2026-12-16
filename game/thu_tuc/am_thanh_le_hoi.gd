extends Node
## Âm thanh lễ hội Đua Bò Bảy Núi sinh thủ tục thời gian thực bằng AudioStreamGenerator (0 file ngoài, siêu nhẹ CPU!):
## - Tiếng trống lễ hội / trống chầu đếm ngược (3-2-1-TÙNG!) & nhịp trống dồn Vòng Thả
## - Tiếng vút cây xà-lul khi thúc bò + tiếng cồng báo thắng/chạm bừa
## - Tiếng nước bùn tung toé & tiếng hò reo đám đông theo vận tốc & độ kịch tính khoảng cách 2 đôi bò.

const RATE := 22050.0

var tat_tieng := false
var _player: AudioStreamPlayer
var _pb: AudioStreamGeneratorPlayback
var _phase := 0.0
var _rng := RandomNumberGenerator.new()

var _sfx: Array = []

var _toc_do_n := 0.0
var _nuoc_n := 0.5
var _kich_tinh := 0.0
var _vong_tha := false
var _drum_timer := 0.0
var _lp_splash := 0.0
var _lp_crowd := 0.0
var _bp_crowd := 0.0


func _ready() -> void:
	_rng.seed = 888
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--chup="):
			tat_tieng = true
	for a in OS.get_cmdline_args():
		if a.begins_with("--chup="):
			tat_tieng = true
	if tat_tieng:
		return
	_player = AudioStreamPlayer.new()
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = RATE
	gen.buffer_length = 0.08
	_player.stream = gen
	_player.volume_db = -5.0
	add_child(_player)
	_player.play()
	_pb = _player.get_stream_playback() as AudioStreamGeneratorPlayback


func dat_trang_thai_nen(toc_do_n: float, nuoc_n: float, kich_tinh: float, vong_tha: bool) -> void:
	_toc_do_n = clampf(toc_do_n, 0.0, 1.4)
	_nuoc_n = clampf(nuoc_n, 0.0, 1.0)
	_kich_tinh = clampf(kich_tinh, 0.0, 1.0)
	_vong_tha = vong_tha


func bat_tat_tieng() -> bool:
	tat_tieng = not tat_tieng
	if _player:
		_player.stream_paused = tat_tieng
	return not tat_tieng


func phat_trong(cao := false) -> void:
	if tat_tieng:
		return
	_sfx.append({
		"loai": "trong", "t": 0.0, "dur": 0.36 if cao else 0.28,
		"f0": 155.0 if cao else 112.0, "f1": 62.0 if cao else 48.0, "amp": 0.52 if cao else 0.40,
	})


func phat_xuat_phat() -> void:
	if tat_tieng:
		return
	_sfx.append({"loai": "cong", "t": 0.0, "dur": 1.15, "f0": 265.0, "f1": 258.0, "amp": 0.55})
	phat_trong(true)


func phat_thuc_bo(chuan_nhip := false) -> void:
	if tat_tieng:
		return
	_sfx.append({
		"loai": "vut", "t": 0.0, "dur": 0.16,
		"f0": 1400.0 if chuan_nhip else 950.0, "f1": 280.0, "amp": 0.42 if chuan_nhip else 0.30,
	})
	if chuan_nhip:
		_sfx.append({"loai": "ding", "t": 0.0, "dur": 0.24, "f0": 740.0, "f1": 980.0, "amp": 0.26})


func phat_truot_bua() -> void:
	if tat_tieng:
		return
	_sfx.append({"loai": "trong", "t": 0.0, "dur": 0.42, "f0": 95.0, "f1": 36.0, "amp": 0.48})


func phat_ket_thuc(thang: bool) -> void:
	if tat_tieng:
		return
	if thang:
		_sfx.append({"loai": "cong", "t": 0.0, "dur": 1.6, "f0": 330.0, "f1": 332.0, "amp": 0.58})
		_sfx.append({"loai": "ding", "t": 0.12, "dur": 0.55, "f0": 523.0, "f1": 659.0, "amp": 0.32})
	else:
		_sfx.append({"loai": "cong", "t": 0.0, "dur": 1.2, "f0": 175.0, "f1": 148.0, "amp": 0.45})


func _process(dt: float) -> void:
	if tat_tieng or _pb == null:
		return
	if _vong_tha and _toc_do_n > 0.25:
		_drum_timer -= dt
		if _drum_timer <= 0.0:
			_drum_timer = lerpf(0.46, 0.23, _kich_tinh)
			phat_trong(_kich_tinh > 0.55 and _rng.randf() < 0.45)

	var frames := _pb.get_frames_available()
	if frames <= 0:
		return
	var inv_r := 1.0 / RATE
	var splash_gain := clampf(_toc_do_n * (0.045 + 0.075 * _nuoc_n), 0.0, 0.16)
	var crowd_gain := 0.025 + 0.095 * _kich_tinh + (0.03 if _vong_tha else 0.0)

	for _i in frames:
		_phase += inv_r
		var wn := _rng.randf_range(-1.0, 1.0)
		var lfo_s := 0.65 + 0.35 * sin(_phase * (14.0 + 10.0 * _toc_do_n))
		_lp_splash = lerpf(_lp_splash, wn, 0.14 + 0.12 * _nuoc_n)
		var s_val := _lp_splash * splash_gain * lfo_s

		var wn2 := _rng.randf_range(-1.0, 1.0)
		_lp_crowd = lerpf(_lp_crowd, wn2, 0.18)
		_bp_crowd = lerpf(_bp_crowd, _lp_crowd, 0.05)
		var crowd_wave := 0.72 + 0.28 * sin(_phase * 3.1) * cos(_phase * 1.9)
		s_val += (_lp_crowd - _bp_crowd) * crowd_gain * crowd_wave

		var k := _sfx.size() - 1
		while k >= 0:
			var e: Dictionary = _sfx[k]
			var t: float = float(e.t)
			var dur: float = float(e.dur)
			if t >= dur:
				_sfx.remove_at(k)
				k -= 1
				continue
			var u := t / dur
			var env := (1.0 - u) * (1.0 - u)
			var f := lerpf(float(e.f0), float(e.f1), u)
			var loai: String = e.loai
			if loai == "trong":
				s_val += sin(TAU * f * t) * env * float(e.amp) + wn * exp(-t * 48.0) * 0.22 * float(e.amp)
			elif loai == "cong":
				var g_env := exp(-t * 2.4)
				s_val += (sin(TAU * f * t) * 0.65 + sin(TAU * f * 1.52 * t) * 0.28 + sin(TAU * f * 2.41 * t) * 0.14) * g_env * float(e.amp)
			elif loai == "vut":
				var w_env := sin(u * PI)
				s_val += (wn * 0.6 + sin(TAU * f * t) * 0.4) * w_env * float(e.amp)
			elif loai == "ding":
				s_val += (sin(TAU * f * t) + 0.35 * sin(TAU * f * 2.0 * t)) * env * float(e.amp)
			e.t = t + inv_r
			k -= 1

		s_val = clampf(s_val, -0.92, 0.92)
		_pb.push_frame(Vector2(s_val, s_val))
