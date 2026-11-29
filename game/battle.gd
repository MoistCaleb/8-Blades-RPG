extends Node2D
## Battle prototype: timed 4-hit combos, mid-combo blade switching,
## break shields, and timed dodges on the enemy turn.

const W := 720.0
const H := 1280.0

# Player timing ring (seconds)
const RING_TIME := 0.75
const RING_TARGET := 0.55
const PERFECT := 0.06
const GOOD := 0.15
const R_START := 300.0
const R_TARGET := 120.0
const HIT_GAP := 0.12

# Enemy
const DODGE_WIN := 0.3
const E_DMG := 12
const P_MAX := 100
const E_MAX := 260
const SHIELD_MAX := 4

const BLADES := [
	{"name": "Excalibur", "el": "light", "col": Color(1.0, 0.85, 0.3), "dmg": 10},
	{"name": "Kusanagi", "el": "wind", "col": Color(0.4, 0.9, 0.7), "dmg": 8},
	{"name": "Shamshir", "el": "fire", "col": Color(1.0, 0.45, 0.2), "dmg": 9},
]
const EL_COL := {"light": Color(1.0, 0.85, 0.3), "wind": Color(0.4, 0.9, 0.7), "fire": Color(1.0, 0.45, 0.2)}

enum S { INTRO, P_GAP, P_RING, E_WAIT, E_WINDUP, E_STRIKE, E_GAP, WIN, LOSE }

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
var floats: Array = []
var shake := 0.0
var font: Font


func _ready() -> void:
	font = ThemeDB.fallback_font
	randomize()


func origin() -> Vector2:
	var vs := get_viewport_rect().size
	return Vector2((vs.x - W) / 2.0, (vs.y - H) / 2.0)


# ---------- flow ----------

func reset() -> void:
	p_hp = P_MAX
	e_hp = E_MAX
	shields = SHIELD_MAX
	weak = ["wind", "fire"]
	broken_turns = 0
	blade = 0
	floats.clear()
	start_player_turn()


func start_player_turn() -> void:
	hit = 0
	last_blade = -1
	state = S.P_GAP
	t = -0.4  # short lead-in before the first ring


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
	windup = randf_range(0.5, 1.3)
	early = false
	state = S.E_WINDUP
	t = 0.0


func _process(delta: float) -> void:
	t += delta
	shake = maxf(shake - delta * 40.0, 0.0)
	dodged_flash = maxf(dodged_flash - delta, 0.0)
	for f in floats:
		f.t += delta
	floats = floats.filter(func(f): return f.t < 0.9)

	match state:
		S.P_GAP:
			if t >= HIT_GAP:
				state = S.P_RING
				t = 0.0
		S.P_RING:
			if t > RING_TIME:
				add_float("Miss", ENEMY_POS + Vector2(0, -150), Color(0.7, 0.7, 0.7))
				end_player_turn()
		S.E_WAIT:
			if t >= 0.6:
				next_attack()
		S.E_WINDUP:
			if t >= windup:
				state = S.E_STRIKE
				t = 0.0
		S.E_STRIKE:
			if t >= DODGE_WIN:
				take_hit()
		S.E_GAP:
			if t >= 0.35:
				if attacks_left > 0:
					next_attack()
				else:
					start_player_turn()
	queue_redraw()


# ---------- actions ----------

func tap_attack() -> void:
	var d := absf(t - RING_TARGET)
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
		end_player_turn()
		return

	var b: Dictionary = BLADES[blade]
	var mult := q
	if hit == 3:
		mult *= 1.5  # heavy last hit
	if last_blade != -1 and last_blade != blade:
		mult *= 1.2
		add_float("Switch!", ARTHUR_POS + Vector2(0, -130), b.col)
	if broken_turns > 0:
		mult *= 2.0
	var dmg := int(round(b.dmg * mult))
	e_hp -= dmg
	shake = 6.0 if hit == 3 else 3.0
	add_float("%s  %d" % [label, dmg], ENEMY_POS + Vector2(randf_range(-60, 60), -150), b.col)

	if broken_turns == 0 and b.el in weak:
		shields -= 2 if label == "PERFECT" else 1
		if shields <= 0:
			shields = 0
			broken_turns = 2
			shake = 14.0
			add_float("BREAK!", ENEMY_POS + Vector2(0, 40), Color(1, 1, 1))

	last_blade = blade
	hit += 1
	if e_hp <= 0:
		e_hp = 0
		state = S.WIN
		t = 0.0
	elif hit >= 4:
		end_player_turn()
	else:
		state = S.P_GAP
		t = 0.0


func take_hit() -> void:
	p_hp -= E_DMG
	shake = 10.0
	add_float("-%d" % E_DMG, ARTHUR_POS + Vector2(0, -120), Color(1, 0.35, 0.35))
	if p_hp <= 0:
		p_hp = 0
		state = S.LOSE
	else:
		state = S.E_GAP
	t = 0.0


func blade_rect(i: int) -> Rect2:
	return Rect2(30 + i * 230, 1070, 200, 150)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventScreenTouch and event.pressed):
		return
	var p: Vector2 = event.position - origin()

	if state == S.INTRO or ((state == S.WIN or state == S.LOSE) and t > 0.8):
		reset()
		return

	for i in BLADES.size():
		if blade_rect(i).has_point(p):
			blade = i
			return

	match state:
		S.P_RING:
			tap_attack()
		S.E_WINDUP:
			if not early:
				early = true
				add_float("Too early!", ARTHUR_POS + Vector2(0, -130), Color(1, 0.6, 0.4))
		S.E_STRIKE:
			if not early:
				dodged_flash = 0.3
				add_float("Dodge!", ARTHUR_POS + Vector2(0, -130), Color(0.5, 1, 0.6))
				state = S.E_GAP
				t = 0.0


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
	elif state == S.E_STRIKE:
		ec = Color(0.9, 0.2, 0.2)
		ep.y += 40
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
		var r := lerpf(R_START, R_TARGET, t / RING_TARGET)
		draw_arc(ENEMY_POS, R_TARGET, 0, TAU, 64, Color(1, 1, 1, 0.55), 4)
		draw_arc(ENEMY_POS, maxf(r, 8.0), 0, TAU, 64, BLADES[blade].col, 8)
	if state == S.E_STRIKE and not early:
		txt("!", Vector2(360, ARTHUR_POS.y - 150), 110, Color(1, 0.9, 0.2))

	# Arthur
	var ap := ARTHUR_POS
	if dodged_flash > 0.0:
		ap.x -= 80.0 * (dodged_flash / 0.3)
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
			hint = "Tap when the ring meets the circle"
		S.E_WAIT, S.E_WINDUP, S.E_STRIKE, S.E_GAP:
			hint = "Enemy turn: tap on  !  to dodge"
	txt(hint, Vector2(360, 1040), 24, Color(0.7, 0.72, 0.8))

	# Blade bar
	for i in BLADES.size():
		var b: Dictionary = BLADES[i]
		var r := blade_rect(i)
		draw_rect(r, Color(0.16, 0.17, 0.22))
		if i == blade:
			draw_rect(r, b.col, false, 5)
		draw_rect(Rect2(r.position + Vector2(0, r.size.y - 10), Vector2(r.size.x, 10)), b.col)
		var cx := r.position.x + r.size.x / 2.0
		txt(b.name, Vector2(cx, r.position.y + 55), 28, Color(0.95, 0.95, 1), r.size.x)
		txt(b.el, Vector2(cx, r.position.y + 92), 22, b.col, r.size.x)
		if broken_turns == 0 and b.el in weak:
			txt("WEAK", Vector2(cx, r.position.y + 124), 20, Color(1, 1, 1), r.size.x)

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
		S.WIN:
			msg = "Victory!\n\nTap to fight again"
		S.LOSE:
			msg = "Defeated\n\nTap to retry"
	if msg != "":
		draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.7))
		var lines := msg.split("\n")
		for i in lines.size():
			txt(lines[i], Vector2(360, 520 + i * 56), 44 if i == 0 else 30, Color(1, 1, 1))
