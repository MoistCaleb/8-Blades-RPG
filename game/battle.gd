extends Node2D
## Battle prototype: timed 4-hit combos, mid-combo blade switching,
## break shields, blade throw (swipe up, swipe again to recall), parry, and varied enemy attacks
## (strike, feint, flurry, unblockable = swipe sideways).

const W := 720.0
const H := 1280.0

# Player timing ring (seconds)
# Rings land on the music's beats; windows are in beats, so they tighten as tempo rises.
const PERFECT := 0.12
const GOOD := 0.3
const R_START := 300.0
const R_TARGET := 120.0

# Enemy
const P_MAX := 100
const E_MAX := 260
const SHIELD_MAX := 4
const SWIPE_DIST := 40.0
const FLY_TIME := 0.25   # blade flight to / from the enemy
const PARRY := 0.1       # tap this soon after ! to parry
const PARRY_DMG := 8
# kind: [weight, damage, dodge window]
const ATTACKS := {
	"strike": [40, 12, 0.3],
	"feint": [25, 12, 0.3],
	"flurry": [20, 6, 0.22],
	"unblock": [15, 22, 0.4],
}

const BLADES := [
	{"name": "Excalibur", "el": "light", "col": Color(1.0, 0.85, 0.3), "dmg": 10},
	{"name": "Kusanagi", "el": "wind", "col": Color(0.4, 0.9, 0.7), "dmg": 8},
	{"name": "Shamshir", "el": "fire", "col": Color(1.0, 0.45, 0.2), "dmg": 9},
]
const EL_COL := {"light": Color(1.0, 0.85, 0.3), "wind": Color(0.4, 0.9, 0.7), "fire": Color(1.0, 0.45, 0.2)}

enum S { INTRO, P_GAP, P_RING, P_FLY, E_WAIT, E_WINDUP, E_FEINT, E_STRIKE, E_GAP, WIN, LOSE, CALIB }

const ENEMY_POS := Vector2(360, 380)
const ARTHUR_POS := Vector2(360, 820)

var state := S.INTRO
var t := 0.0
var blade := 0
var last_blade := -1
var hit := 0
var p_hp := P_MAX
var e_hp := E_MAX
var shields := SHIELD_MAX
var weak := ["wind", "fire"]
var broken_turns := 0
var attacks_left := 0
var windup := 1.0
var early := false
var dodged_flash := 0.0
var dodge_dir := -1.0
var kind := "strike"
var flurry_left := 0
var feinted := false
var thrown := -1            # blade lodged in the enemy (-1 = none)
var fly_out := true
# touch tracking
var touch_start := Vector2.ZERO
var swipe_done := true
var pending := false        # ring tap waiting to see if it becomes a swipe
var press_t := 0.0          # beat position of the press
var target := 0.0           # beat the current ring lands on
var pend_age := 0.0
var floats: Array = []
var shake := 0.0
# juice
var hitstop := 0.0
var e_flash := 0.0
var e_kb := 0.0
var sparks: Array = []
var rings: Array = []
var streak := 0
var sfx := {}
var players: Array = []
# music: 16th-note sequencer whose tempo follows the combo
const BPM := 112.0
const CHORDS := [0, -4, 3, -2]  # Am F C G, semitones from A
var mus := {}
var mbeat := 0.0            # music clock, in beats (when notes are triggered)
var calib := 0.0            # extra audio delay in seconds, from the sync screen
var cal_taps: Array = []
const SYNC_BTN := Rect2(160, 860, 400, 90)
var step := 0               # absolute 16th-note count
var font: Font


func _ready() -> void:
	font = ThemeDB.fallback_font
	randomize()
	build_sfx()
	var cf := ConfigFile.new()
	if cf.load("user://sync.cfg") == OK:
		calib = cf.get_value("audio", "calib", 0.0)
	for i in 6:
		var pl := AudioStreamPlayer.new()
		add_child(pl)
		players.append(pl)
	for k in ["kick", "snare", "hat", "bass", "lead"]:
		var mp := AudioStreamPlayer.new()
		mp.volume_db = -9.0 if k != "hat" else -15.0
		add_child(mp)
		mus[k] = mp


func origin() -> Vector2:
	var vs := get_viewport_rect().size
	return Vector2((vs.x - W) / 2.0, (vs.y - H) / 2.0)


# ---------- flow ----------

func reset() -> void:
	p_hp = P_MAX
	streak = 0
	e_hp = E_MAX
	shields = SHIELD_MAX
	weak = ["wind", "fire"]
	broken_turns = 0
	blade = 0
	thrown = -1
	floats.clear()
	start_player_turn()


func start_player_turn() -> void:
	hit = 0
	last_blade = -1
	pending = false
	state = S.P_GAP
	target = ceilf(hb()) + 1.0  # first ring lands on the next full beat after a lead-in


func end_player_turn() -> void:
	if broken_turns > 0:
		broken_turns -= 1
		if broken_turns == 0:
			shields = SHIELD_MAX
			weak = ["light", "wind", "fire"]
			weak.shuffle()
			weak.resize(2)
			add_float("Recovered", ENEMY_POS + Vector2(0, 150), Color(0.8, 0.8, 0.9))
	if broken_turns > 0:
		add_float("Stunned!", ENEMY_POS + Vector2(0, -150), Color(0.7, 0.8, 1.0))
		start_player_turn()
	else:
		attacks_left = randi_range(1, 2)
		state = S.E_WAIT
		t = 0.0


func next_attack() -> void:
	attacks_left -= 1
	var total := 0
	for k in ATTACKS:
		total += ATTACKS[k][0]
	var r := randi_range(1, total)
	for k in ATTACKS:
		r -= ATTACKS[k][0]
		if r <= 0:
			kind = k
			break
	flurry_left = 3 if kind == "flurry" else 1
	feinted = false
	if kind == "flurry":
		add_float("Flurry x3!", ENEMY_POS + Vector2(0, -160), Color(1, 0.7, 0.3))
	elif kind == "unblock":
		add_float("UNBLOCKABLE", ENEMY_POS + Vector2(0, -160), Color(1, 0.3, 0.3))
	begin_windup()


func begin_windup() -> void:
	match kind:
		"flurry": windup = randf_range(0.3, 0.55)
		"unblock": windup = randf_range(0.9, 1.3)
		"feint": windup = randf_range(0.5, 1.0)
		_: windup = randf_range(0.5, 1.3)
	early = false
	state = S.E_WINDUP
	t = 0.0


func resolve_attack() -> void:
	flurry_left -= 1
	state = S.E_GAP
	t = 0.0


func _process(delta: float) -> void:
	e_flash = maxf(e_flash - delta, 0.0)
	e_kb = maxf(e_kb - delta * 300.0, 0.0)
	for sp in sparks:
		sp.t += delta
		sp.p += sp.v * delta
		sp.v *= 0.9
	sparks = sparks.filter(func(sp): return sp.t < 0.35)
	for rg in rings:
		rg.t += delta
	rings = rings.filter(func(rg): return rg.t < 0.4)
	music(delta)
	if hitstop > 0.0:
		hitstop -= delta
		queue_redraw()
		return
	t += delta * speed()
	shake = maxf(shake - delta * 40.0, 0.0)
	dodged_flash = maxf(dodged_flash - delta, 0.0)
	for f in floats:
		f.t += delta
	floats = floats.filter(func(f): return f.t < 0.9)

	match state:
		S.P_GAP:
			if hb() >= target - 1.0:  # ring takes one beat to close
				state = S.P_RING
		S.P_RING:
			if pending:
				pend_age += delta
				if pend_age > 0.4:
					pending = false
					tap_attack(press_t)
			elif hb() > target + GOOD:
				add_float("Miss", ENEMY_POS + Vector2(0, -150), Color(0.7, 0.7, 0.7))
				streak = 0
				play("miss")
				end_player_turn()
		S.E_WAIT:
			if t >= 0.6:
				next_attack()
		S.P_FLY:
			if t >= FLY_TIME:
				if hit >= 4:
					end_player_turn()
				else:
					state = S.P_GAP
		S.E_WINDUP:
			if t >= windup:
				if kind == "feint" and not feinted:
					state = S.E_FEINT
				else:
					state = S.E_STRIKE
				t = 0.0
		S.E_FEINT:
			if t >= 0.35:
				feinted = true
				windup = randf_range(0.25, 0.45)
				state = S.E_WINDUP
				t = 0.0
		S.E_STRIKE:
			if t >= ATTACKS[kind][2]:
				take_hit()
		S.E_GAP:
			if t >= (0.12 if flurry_left > 0 else 0.35):
				if flurry_left > 0:
					begin_windup()
				elif attacks_left > 0:
					next_attack()
				else:
					start_player_turn()
	queue_redraw()


# ---------- actions ----------

func tap_attack(tt: float, act := "") -> void:
	var throw := act != ""
	var d := absf(tt - target)
	var q := 0.0
	var label := ""
	if d <= PERFECT:
		q = 1.5
		label = "PERFECT"
	elif d <= GOOD:
		q = 1.0
		label = "Good"
	else:
		add_float("Miss", ENEMY_POS + Vector2(0, -150), Color(0.7, 0.7, 0.7))
		streak = 0
		play("miss")
		end_player_turn()
		return

	if act == "recall":
		blade = thrown
	var b: Dictionary = BLADES[blade]
	var mult := q
	if hit == 3:
		mult *= 1.5  # heavy last hit
	if last_blade != -1 and last_blade != blade:
		mult *= 1.2
		add_float("Switch!", ARTHUR_POS + Vector2(0, -130), b.col)
	if throw:
		mult *= 1.3
	if broken_turns > 0:
		mult *= 2.0
	if label == "PERFECT":
		streak += 1
	mult *= 1.0 + 0.05 * mini(streak, 10)
	var dmg := int(round(b.dmg * mult))
	e_hp -= dmg
	shake = 6.0 if hit == 3 else 3.0
	hitstop = 0.09 if hit == 3 else (0.06 if label == "PERFECT" else 0.035)
	e_flash = 0.1
	e_kb = 30.0 if hit == 3 else 16.0
	burst(ENEMY_POS + Vector2(randf_range(-40, 40), randf_range(-40, 20)), b.col, 14 if label == "PERFECT" else 8)
	play("whoosh" if act == "throw" else "slash", 1.0 + 0.08 * hit + 0.02 * mini(streak, 10))
	add_float("%s%s  %d" % [{"": "", "throw": "Throw ", "recall": "Recall "}[act], label, dmg], ENEMY_POS + Vector2(randf_range(-60, 60), -150), b.col)

	var chip := 0
	if b.el in weak:
		chip = 2 if label == "PERFECT" else 1
	if throw:
		chip += 1  # thrown / ripped-out blades pierce
	if broken_turns == 0 and chip > 0:
		shields -= chip
		if shields <= 0:
			shields = 0
			broken_turns = 2
			shake = 14.0
			hitstop = 0.18
			play("clang", 0.8)
			rings.append({"p": ENEMY_POS, "c": Color(1, 1, 1), "t": 0.0})
			burst(ENEMY_POS, Color(0.8, 0.85, 1), 24)
			add_float("BREAK!", ENEMY_POS + Vector2(0, 40), Color(1, 1, 1))

	last_blade = blade
	hit += 1
	if e_hp <= 0:
		e_hp = 0
		state = S.WIN
		t = 0.0
	elif throw:
		fly_out = act == "throw"
		if fly_out:
			thrown = blade
			blade = first_available()
		else:
			thrown = -1
		state = S.P_FLY
		t = 0.0
		target += 2.0  # skip a beat while the blade flies
	elif hit >= 4:
		end_player_turn()
	else:
		state = S.P_GAP
		target += 1.0


func first_available() -> int:
	for i in BLADES.size():
		if i != thrown:
			return i
	return 0


func can_throw() -> bool:
	return thrown == -1


func dodge(dir: float) -> void:
	dodged_flash = 0.3
	play("whoosh", 1.3)
	dodge_dir = dir
	add_float("Dodge!", ARTHUR_POS + Vector2(0, -130), Color(0.5, 1, 0.6))
	resolve_attack()


func parry() -> void:
	streak += 1
	e_hp -= PARRY_DMG
	shake = 8.0
	hitstop = 0.12
	e_flash = 0.1
	play("clang", 1.2)
	rings.append({"p": ARTHUR_POS + Vector2(0, -40), "c": Color(1, 0.9, 0.3), "t": 0.0})
	burst(ARTHUR_POS + Vector2(0, -80), Color(1, 0.9, 0.3), 16)
	add_float("PARRY!  %d" % PARRY_DMG, ARTHUR_POS + Vector2(0, -130), Color(1, 0.95, 0.4))
	if e_hp <= 0:
		e_hp = 0
		state = S.WIN
		t = 0.0
	else:
		resolve_attack()


func too_early() -> void:
	if not early:
		early = true
		streak = 0
		add_float("Too early!", ARTHUR_POS + Vector2(0, -130), Color(1, 0.6, 0.4))


func take_hit() -> void:
	var dmg: int = ATTACKS[kind][1]
	p_hp -= dmg
	shake = 16.0 if kind == "unblock" else 10.0
	hitstop = 0.08
	streak = 0
	play("hurt")
	burst(ARTHUR_POS + Vector2(0, -20), Color(1, 0.3, 0.3), 10)
	add_float("-%d" % dmg, ARTHUR_POS + Vector2(0, -120), Color(1, 0.35, 0.35))
	if p_hp <= 0:
		p_hp = 0
		state = S.LOSE
		t = 0.0
	else:
		resolve_attack()


func blade_rect(i: int) -> Rect2:
	return Rect2(30 + i * 230, 1070, 200, 150)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenDrag:
		var d: Vector2 = event.position - touch_start
		if not swipe_done and d.length() > SWIPE_DIST:
			swipe_done = true
			on_swipe(d)
		return
	if not event is InputEventScreenTouch:
		return
	if not event.pressed:
		# Fast flicks can skip drag events, so check distance on release too.
		var rd: Vector2 = event.position - touch_start
		if not swipe_done and rd.length() > SWIPE_DIST:
			swipe_done = true
			on_swipe(rd)
		swipe_done = true
		if pending:
			pending = false
			tap_attack(press_t)
		return

	touch_start = event.position
	swipe_done = false
	var p: Vector2 = event.position - origin()

	if state == S.CALIB:
		calib_tap()
		return
	if state in [S.INTRO, S.WIN, S.LOSE] and SYNC_BTN.has_point(p):
		state = S.CALIB
		cal_taps.clear()
		return
	if state == S.INTRO or ((state == S.WIN or state == S.LOSE) and t > 0.8):
		reset()
		return

	if state != S.P_FLY:
		for i in BLADES.size():
			if blade_rect(i).has_point(p):
				if i != thrown:
					blade = i
				swipe_done = true
				return

	match state:
		S.P_RING:
			if not pending:
				pending = true
				press_t = hb()
				pend_age = 0.0
		S.E_WINDUP, S.E_FEINT:
			if kind != "unblock":
				too_early()
		S.E_STRIKE:
			if kind != "unblock" and not early:
				if t <= PARRY:
					parry()
				else:
					dodge(-1.0)


func on_swipe(d: Vector2) -> void:
	if pending and state == S.P_RING:
		pending = false
		if thrown != -1:
			tap_attack(press_t, "recall")  # any swipe pulls the blade back
		elif d.y < 0 and absf(d.y) > absf(d.x):
			tap_attack(press_t, "throw")
		else:
			tap_attack(press_t)
	elif kind == "unblock" and absf(d.x) > absf(d.y):
		if state == S.E_STRIKE and not early:
			dodge(signf(d.x))
		elif state == S.E_WINDUP:
			too_early()


func speed() -> float:
	# Higher combo = slightly faster battle (harder) but more damage per hit.
	return 1.0 + 0.03 * mini(streak, 10)


func calib_tap() -> void:
	var b := hb()
	var off := b - roundf(b)  # beats; + means you tapped after the heard kick
	cal_taps.append(off)
	if cal_taps.size() < 10:
		return
	var v := cal_taps.slice(2)  # ignore the first taps while you find the beat
	v.sort()
	var med: float = (v[3] + v[4]) / 2.0
	calib = clampf(calib + med * 60.0 / BPM, -0.2, 0.5)
	var cf := ConfigFile.new()
	cf.set_value("audio", "calib", calib)
	cf.save("user://sync.cfg")
	add_float("Synced: %+d ms" % int(calib * 1000), Vector2(360, 760), Color(0.6, 1, 0.7))
	state = S.INTRO


func hb() -> float:
	# Beat position as the player HEARS it: trails mbeat by the audio output delay.
	var lat := clampf(AudioServer.get_output_latency(), 0.0, 0.3) + calib
	return mbeat - lat * BPM / 60.0 * speed()


func music(delta: float) -> void:
	mbeat += delta * BPM / 60.0 * speed()
	while step < int(mbeat * 4.0):
		step += 1
		if state in [S.INTRO, S.WIN, S.LOSE]:
			continue
		var s16 := step % 16
		if state == S.CALIB:
			if s16 % 4 == 0:
				note("kick")
			continue
		var root: int = CHORDS[(step / 16) % 4]
		var player_turn := state in [S.P_GAP, S.P_RING, S.P_FLY]
		var hype := streak >= 5 or broken_turns > 0
		var tense := state in [S.E_WINDUP, S.E_FEINT, S.E_STRIKE]
		if s16 % 4 == 0 and (player_turn or s16 % 8 == 0 or tense):
			note("kick")
		if s16 % 8 == 4 and not tense:
			note("snare")
		if (s16 % 2 == 0 or hype) and not tense:
			note("hat")
		if tense:
			if s16 % 2 == 0:
				note("bass", root)  # pulsing pedal during wind-ups
		elif s16 in [0, 3, 6, 10, 12]:
			note("bass", root + (12 if s16 == 6 else 0))
		if hype and player_turn:
			note("lead", root + 12 + ([0, 3, 7, 12] if root == 0 else [0, 4, 7, 12])[s16 % 4])


func note(k: String, semi := 0) -> void:
	var mp: AudioStreamPlayer = mus[k]
	mp.stream = sfx["m_" + k]
	mp.pitch_scale = pow(2.0, semi / 12.0)
	mp.play()


func burst(p: Vector2, c: Color, n: int) -> void:
	for i in n:
		var a := randf() * TAU
		sparks.append({"p": p, "v": Vector2(cos(a), sin(a)) * randf_range(300, 900), "c": c, "t": 0.0})


func play(name: String, pitch := 1.0) -> void:
	for pl in players:
		if not pl.playing:
			pl.stream = sfx[name]
			pl.pitch_scale = pitch * randf_range(0.96, 1.04)
			pl.play()
			return


func build_sfx() -> void:
	# Tiny procedural sounds so no audio files are needed.
	sfx.slash = tone(0.12, func(x, k): return randf_range(-1, 1) * (1 - k) * 0.6 + sin(x * TAU * lerpf(900, 300, k)) * (1 - k) * 0.4)
	sfx.whoosh = tone(0.22, func(x, k): return randf_range(-1, 1) * sin(k * PI) * 0.5)
	sfx.clang = tone(0.4, func(x, k): return (sin(x * TAU * 1250) + sin(x * TAU * 1870) * 0.6 + sin(x * TAU * 2630) * 0.4) * pow(1 - k, 3) * 0.4)
	sfx.hurt = tone(0.2, func(x, k): return signf(sin(x * TAU * lerpf(160, 60, k))) * (1 - k) * 0.5)
	sfx.m_kick = tone(0.18, func(x, k): return sin(TAU * (50 * x + 120 * (1 - exp(-x * 30)) / 30.0)) * pow(1 - k, 2))
	sfx.m_snare = tone(0.14, func(x, k): return (randf_range(-1, 1) * 0.7 + sin(x * TAU * 190) * 0.3) * pow(1 - k, 3))
	sfx.m_hat = tone(0.04, func(x, k): return randf_range(-1, 1) * (1 - k) * 0.5)
	sfx.m_bass = tone(0.2, func(x, k): return (fmod(x * 110.0, 1.0) * 2 - 1) * (1 - k * k) * 0.5)
	sfx.m_lead = tone(0.1, func(x, k): return signf(sin(x * TAU * 440)) * (1 - k) * 0.25)
	sfx.miss = tone(0.12, func(x, k): return sin(x * TAU * lerpf(300, 200, k)) * (1 - k) * 0.35)


func tone(dur: float, f: Callable) -> AudioStreamWAV:
	var rate := 22050
	var n := int(dur * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var x := float(i) / rate
		var v: float = clampf(f.call(x, float(i) / n), -1.0, 1.0)
		data.encode_s16(i * 2, int(v * 32000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w


func sword(p: Vector2, ang: float, col: Color, sc := 1.0) -> void:
	# Blade centered on p, pointing along ang.
	var d := Vector2(cos(ang), sin(ang))
	var n := Vector2(-d.y, d.x)
	var tip := p + d * 60.0 * sc
	var hilt := p - d * 30.0 * sc
	draw_colored_polygon(PackedVector2Array([tip, hilt + n * 9.0 * sc, hilt - n * 9.0 * sc]), col)
	draw_line(hilt + n * 22.0 * sc, hilt - n * 22.0 * sc, Color(0.85, 0.85, 0.9), 7 * sc)
	draw_line(hilt, hilt - d * 22.0 * sc, Color(0.45, 0.3, 0.2), 8 * sc)


func add_float(s: String, p: Vector2, c: Color) -> void:
	floats.append({"s": s, "p": p, "c": c, "t": 0.0})


# ---------- drawing ----------

func txt(s: String, pos: Vector2, size: int, col: Color, w := 0.0) -> void:
	# Centered on pos.x when w is 0.
	var width := w if w > 0.0 else 600.0
	draw_string(font, Vector2(pos.x - width / 2.0, pos.y), s, HORIZONTAL_ALIGNMENT_CENTER, width, size, col)


func bar(r: Rect2, frac: float, col: Color) -> void:
	draw_rect(r, Color(0, 0, 0, 0.5))
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(frac, 0, 1), r.size.y)), col)


func _draw() -> void:
	var vs := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.08, 0.09, 0.13))
	var o := origin() + Vector2(randf_range(-shake, shake), randf_range(-shake, shake))
	draw_set_transform(o)
	draw_rect(Rect2(0, 600, W, 380), Color(0.11, 0.14, 0.12))

	# Enemy
	var ep := ENEMY_POS
	var ec := Color(0.17, 0.17, 0.22)
	if broken_turns > 0:
		ec = Color(0.35, 0.35, 0.45)
	elif state == S.E_WINDUP:
		ec = ec.lerp(Color(0.6, 0.1, 0.1), clampf(t / windup, 0, 1))
		ep.x += sin(t * 60.0) * 3.0
	elif state == S.E_FEINT:
		ec = Color(0.8, 0.45, 0.2)
		ep.y += 25
	elif state == S.E_STRIKE:
		ec = Color(0.9, 0.2, 0.2)
		ep.y += 40
	ep.y -= e_kb
	if e_flash > 0.0:
		ec = ec.lerp(Color(1, 1, 1), e_flash / 0.1)
	if kind == "unblock" and state in [S.E_WINDUP, S.E_STRIKE]:
		draw_arc(ep, 140 + sin(t * 20.0) * 8.0, 0, TAU, 48, Color(1, 0.15, 0.15, 0.8), 10)
	draw_circle(ep, 110, ec)
	draw_circle(ep + Vector2(-60, -90), 30, ec)
	draw_circle(ep + Vector2(60, -90), 30, ec)
	var eye := Color(0.5, 0.5, 0.6) if broken_turns > 0 else Color(1, 0.25, 0.1)
	draw_circle(ep + Vector2(-38, -20), 12, eye)
	draw_circle(ep + Vector2(38, -20), 12, eye)
	txt("Black Shuck", Vector2(360, 196), 30, Color(0.9, 0.9, 0.95))
	bar(Rect2(160, 212, 400, 16), float(e_hp) / E_MAX, Color(0.85, 0.25, 0.25))

	# Break shields: count + weakness icons
	var sy := 540.0
	if broken_turns > 0:
		txt("BROKEN  x2 damage", Vector2(360, sy + 10), 30, Color(1, 1, 1))
	else:
		var dia := PackedVector2Array([Vector2(250, sy - 26), Vector2(276, sy), Vector2(250, sy + 26), Vector2(224, sy)])
		draw_colored_polygon(dia, Color(0.75, 0.78, 0.85))
		txt(str(shields), Vector2(250, sy + 11), 30, Color(0.1, 0.1, 0.15), 60)
		for i in weak.size():
			var c := Vector2(330 + i * 70, sy)
			draw_circle(c, 24, EL_COL[weak[i]])
			txt(String(weak[i]).substr(0, 1).to_upper(), c + Vector2(0, 10), 26, Color(0.1, 0.1, 0.15), 50)

	# Timing ring
	if state == S.P_RING:
		var r := lerpf(R_START, R_TARGET, hb() - (target - 1.0))
		var pulse := pow(1.0 - fmod(hb() + 10.0, 1.0), 3)  # thumps on each beat
		draw_arc(ENEMY_POS, R_TARGET, 0, TAU, 64, Color(1, 1, 1, 0.45 + 0.4 * pulse), 4 + 5 * pulse)
		draw_arc(ENEMY_POS, maxf(r, 8.0), 0, TAU, 64, BLADES[blade].col, 8)
	if state == S.E_STRIKE and not early:
		if kind == "unblock":
			txt("<  SWIPE  >", Vector2(360, ARTHUR_POS.y - 170), 64, Color(1, 0.3, 0.3))
		else:
			txt("!", Vector2(360, ARTHUR_POS.y - 150), 110, Color(1, 0.9, 0.2))
	var lodge := ENEMY_POS + Vector2(45, -30)
	if state == S.P_FLY:
		var k := clampf(t / FLY_TIME, 0, 1)
		var fb := thrown if fly_out else blade
		var a := ARTHUR_POS + Vector2(60, -60)
		var bp := a.lerp(lodge, k) if fly_out else lodge.lerp(a, k)
		for j in 4:  # trail
			var tk := clampf(k - j * 0.08, 0, 1)
			var tp := a.lerp(lodge, tk) if fly_out else lodge.lerp(a, tk)
			draw_circle(tp, 18 - j * 4, Color(BLADES[fb].col, 0.5 - j * 0.12))
		sword(bp, t * 40.0, BLADES[fb].col, 1.3)
	elif thrown != -1:
		draw_circle(lodge, 34 + sin(t * 8.0) * 4.0, Color(BLADES[thrown].col, 0.35))
		sword(lodge, -2.2, BLADES[thrown].col, 1.3)

	# Arthur
	var ap := ARTHUR_POS
	if dodged_flash > 0.0:
		ap.x += dodge_dir * 80.0 * (dodged_flash / 0.3)
	var bc: Color = BLADES[blade].col
	draw_rect(Rect2(ap + Vector2(-32, -40), Vector2(64, 90)), Color(0.25, 0.4, 0.8))
	draw_circle(ap + Vector2(0, -66), 28, Color(0.95, 0.8, 0.65))
	draw_line(ap + Vector2(34, 0), ap + Vector2(80, -90), bc, 8)
	txt("Arthur", Vector2(360, 920), 26, Color(0.9, 0.9, 0.95))
	bar(Rect2(210, 934, 300, 14), float(p_hp) / P_MAX, Color(0.35, 0.8, 0.45))

	# Combo pips
	for i in 4:
		var filled := i < hit and (state == S.P_RING or state == S.P_GAP)
		draw_circle(Vector2(300 + i * 40, 980), 10, Color(1, 1, 1) if filled else Color(1, 1, 1, 0.2))

	# Hint line
	var hint := ""
	match state:
		S.P_GAP, S.P_RING:
			if thrown != -1:
				hint = "Tap the ring  /  SWIPE on it to recall your blade"
			else:
				hint = "Tap the ring  /  swipe UP on it to throw"
		S.E_WAIT, S.E_WINDUP, S.E_FEINT, S.E_STRIKE, S.E_GAP:
			if kind == "unblock" and state != S.E_WAIT:
				hint = "Unblockable: SWIPE sideways when it strikes"
			else:
				hint = "Tap on  !  to dodge  (instantly = PARRY)"
	txt(hint, Vector2(360, 1040), 24, Color(0.7, 0.72, 0.8))

	# Blade bar
	for i in BLADES.size():
		var b: Dictionary = BLADES[i]
		var r := blade_rect(i)
		draw_rect(r, Color(0.16, 0.17, 0.22))
		if i == thrown:
			txt(b.name, Vector2(r.position.x + r.size.x / 2.0, r.position.y + 55), 28, Color(0.5, 0.5, 0.55), r.size.x)
			txt("IN ENEMY", Vector2(r.position.x + r.size.x / 2.0, r.position.y + 100), 22, Color(1, 0.5, 0.4), r.size.x)
			continue
		if i == blade:
			draw_rect(r, b.col, false, 5)
		draw_rect(Rect2(r.position + Vector2(0, r.size.y - 10), Vector2(r.size.x, 10)), b.col)
		var cx := r.position.x + r.size.x / 2.0
		txt(b.name, Vector2(cx, r.position.y + 55), 28, Color(0.95, 0.95, 1), r.size.x)
		txt(b.el, Vector2(cx, r.position.y + 92), 22, b.col, r.size.x)
		if broken_turns == 0 and b.el in weak:
			txt("WEAK", Vector2(cx, r.position.y + 124), 20, Color(1, 1, 1), r.size.x)

	# Sparks, rings, combo
	for sp in sparks:
		var a: float = 1.0 - sp.t / 0.35
		draw_line(sp.p, sp.p - sp.v * 0.03, Color(sp.c, a), 5)
	for rg in rings:
		var k: float = rg.t / 0.4
		draw_arc(rg.p, 40 + k * 220, 0, TAU, 48, Color(rg.c, 1 - k), 10 * (1 - k) + 2)
	if streak >= 2:
		txt("x%d COMBO" % streak, Vector2(600, 300), 34, Color(1, 0.9, 0.4))
		txt("+%d%% dmg" % (5 * mini(streak, 10)), Vector2(600, 334), 22, Color(1, 0.9, 0.4, 0.8))

	# Floating text
	for f in floats:
		var a: float = 1.0 - f.t / 0.9
		var c: Color = f.c
		c.a = a
		txt(f.s, f.p + Vector2(0, -60.0 * f.t), 34, c)

	# Overlays
	var msg := ""
	match state:
		S.INTRO:
			msg = "8 BLADES\nbattle prototype\n\nTap to start"
		S.CALIB:
			msg = "Audio sync\n\nListen, then tap along\nwith the kick drum\n\n%d / 10" % cal_taps.size()
		S.WIN:
			msg = "Victory!\n\nTap to fight again"
		S.LOSE:
			msg = "Defeated\n\nTap to retry"
	if msg != "":
		draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.7))
		var lines := msg.split("\n")
		for i in lines.size():
			txt(lines[i], Vector2(360, 520 + i * 56), 44 if i == 0 else 30, Color(1, 1, 1))
		if state in [S.INTRO, S.WIN, S.LOSE]:
			draw_rect(SYNC_BTN, Color(0.2, 0.22, 0.3))
			draw_rect(SYNC_BTN, Color(0.6, 0.65, 0.8), false, 3)
			txt("Sync audio  (%+d ms)" % int(calib * 1000), SYNC_BTN.get_center() + Vector2(0, 10), 28, Color(1, 1, 1))
