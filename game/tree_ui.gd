class_name TreeUI
extends Node2D
# Merlin's tree at a campfire: the wheel on top, the selected node's details below, buy / open side / respec / leave.

signal closed

const C := Vector2(360, 480)
const R := [72.0, 112.0, 152.0, 192.0, 232.0]
const CAP_R := 272.0
const COL_SKILL := Color(0.2, 0.66, 0.52)
const COL_CAP := Color(0.6, 0.52, 0.94)
const COL_STAT := Color(0.62, 0.64, 0.68)
const BTN_BUY := Rect2(40, 1110, 300, 90)
const BTN_OUT := Rect2(380, 1110, 300, 90)
const BTN_RESPEC := Rect2(520, 30, 170, 60)

var font: Font
var sel := -1
var confirm_respec := false
var t := 0.0
var msg := ""
var msg_t := 0.0


func _ready() -> void:
	font = ThemeDB.fallback_font
	z_index = 30


func _process(delta: float) -> void:
	t += delta
	msg_t = maxf(msg_t - delta, 0.0)
	var vs := get_viewport_rect().size
	position = Vector2((vs.x - 720.0) / 2.0, (vs.y - 1280.0) / 2.0)
	queue_redraw()


func ang(deg: float) -> Vector2:
	var a := deg_to_rad(deg)
	return Vector2(sin(a), -cos(a))


func pos(id: int) -> Vector2:
	if id < 40:
		return C + ang(22.5 + 45.0 * (id / 5)) * R[id % 5]
	if id < 48:
		return C + ang(22.5 + 45.0 * (id - 40)) * CAP_R
	var g := (id - 48) / 6
	var j := (id - 48) % 6
	var a := 22.5 + 45.0 * g
	var r: float = R[PTree.ring_of(id)]
	if j < 2:
		return C + ang(a + 22.5) * r
	return C + ang(a + (15.0 if j % 2 == 0 else 30.0)) * r


func rad(id: int) -> float:
	return 13.0 if id < 40 else (24.0 if id < 48 else 8.0)


func tap(p: Vector2) -> void:
	if BTN_OUT.has_point(p):
		if confirm_respec:
			confirm_respec = false
		else:
			closed.emit()
			queue_free()
		return
	if BTN_RESPEC.has_point(p):
		confirm_respec = true
		return
	if BTN_BUY.has_point(p):
		if confirm_respec:
			PTree.respec()
			confirm_respec = false
			say("All Resonance returned to the jar.")
		elif sel >= 0:
			var why := PTree.why_locked(sel)
			if why.begins_with("Side closed") and PTree.dirs_free() > 0:
				PTree.open_side(sel)
				say("Side opened.")
			elif PTree.can_buy(sel):
				PTree.buy(sel)
				say("Learned: " + PTree.node_name(sel))
		return
	var best := -1
	var bd := 40.0
	for id in 96:
		var d := p.distance_to(pos(id))
		if d < maxf(rad(id) + 14.0, 22.0) and d < bd:
			bd = d
			best = id
	if best >= 0:
		sel = best


func say(s: String) -> void:
	msg = s
	msg_t = 2.0


func txt(s: String, p: Vector2, size: int, col: Color, w := 720.0, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	draw_string(font, p, s, align, w, size, col)


func wrapt(s: String, p: Vector2, size: int, col: Color, w: float) -> float:
	# Word-wrapped left-aligned text; returns the y after the last line.
	var line := ""
	var y := p.y
	for word in s.split(" "):
		var tryl := word if line == "" else line + " " + word
		if font.get_string_size(tryl, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > w and line != "":
			draw_string(font, Vector2(p.x, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
			y += size * 1.35
			line = word
		else:
			line = tryl
	draw_string(font, Vector2(p.x, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
	return y + size * 1.35


func button(r: Rect2, label: String, on := true) -> void:
	draw_rect(r, Color(0.2, 0.22, 0.3) if on else Color(0.14, 0.14, 0.17))
	draw_rect(r, Color(0.6, 0.65, 0.8) if on else Color(0.3, 0.3, 0.35), false, 3)
	draw_string(font, r.position + Vector2(0, r.size.y / 2 + 10), label, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 28, Color(1, 1, 1) if on else Color(0.5, 0.5, 0.55))


func _draw() -> void:
	draw_rect(Rect2(-2000, -2000, 5000, 5000), Color(0.06, 0.06, 0.1, 0.94))
	txt("Merlin's Tree", Vector2(0, 62), 40, Color(0.95, 0.85, 0.5))
	txt("Carried %d   Jar %d   (spend %d)" % [Game.res, Game.bank, Game.res + Game.bank], Vector2(0, 104), 22, Color(0.75, 0.85, 1))
	txt("Directions %d free   Paths %d / %d" % [PTree.dirs_free(), PTree.paths(), 1 + PTree.capstones()], Vector2(0, 134), 20, Color(0.65, 0.7, 0.8))
	button(BTN_RESPEC, "Respec", true)
	# Rings, spokes, region labels.
	for r in R:
		draw_arc(C, r, 0, TAU, 96, Color(1, 1, 1, 0.08), 2)
	for s in 8:
		var col := Color(1, 1, 1, 0.08)
		if PTree.path_open(s):
			col = Color(0.4, 0.9, 0.7, 0.35)
		draw_line(C + ang(22.5 + 45 * s) * 36, C + ang(22.5 + 45 * s) * (R[4] + 10), col, 3)
		var lp := C + ang(22.5 + 45 * s) * (CAP_R + 2) + Vector2(-60, 46 if ang(22.5 + 45 * s).y > 0 else -32)
		txt(PTree.STATS[s], lp, 17, Color(0.7, 0.72, 0.8), 120)
		for side in ["L", "R"]:
			if Game.sides.has("%d:%s" % [s, side]):
				var off := -14.0 if side == "L" else 14.0
				draw_arc(C, R[4] + 16, deg_to_rad(22.5 + 45 * s + off - 90 - 9), deg_to_rad(22.5 + 45 * s + off - 90 + 9), 8, Color(1, 0.85, 0.4), 4)
	draw_circle(C, 32, Color(0.3, 0.3, 0.36))
	txt("Hub", C + Vector2(-40, 8), 20, Color(1, 1, 1), 80)
	for id in 96:
		var p := pos(id)
		var col := COL_SKILL if id < 40 else (COL_CAP if id < 48 else COL_STAT)
		var own := Game.owned.has(id)
		var ready := PTree.why_locked(id) == ""
		if own:
			draw_circle(p, rad(id), col)
		else:
			draw_circle(p, rad(id), Color(col, 0.22 if not ready else 0.45))
			draw_arc(p, rad(id), 0, TAU, 24, Color(col, 0.6 if ready else 0.3), 2)
		if ready and not own:
			draw_arc(p, rad(id) + 5 + 2 * sin(t * 4), 0, TAU, 24, Color(1, 0.9, 0.5, 0.6), 2)
		if id >= 40 and id < 48:
			txt(PTree.STATS[id - 40].left(2), p + Vector2(-30, 7), 18, Color(1, 1, 1) if own else Color(1, 1, 1, 0.6), 60)
	if sel >= 0:
		draw_arc(pos(sel), rad(sel) + 7, 0, TAU, 28, Color(1, 1, 1), 3)
	# Details panel.
	var py := 872.0
	draw_rect(Rect2(24, py - 44, 672, 262), Color(0.12, 0.13, 0.18))
	var vals := PTree.stats()
	if confirm_respec:
		txt("Respec?", Vector2(0, py + 10), 34, Color(1, 1, 1))
		txt("Every node is refunded to the jar.", Vector2(0, py + 60), 24, Color(0.8, 0.8, 0.9))
	elif sel < 0:
		txt("Tap a node to read it.", Vector2(0, py), 28, Color(0.85, 0.85, 0.9))
		for i in 8:
			txt("%s %d" % [PTree.STATS[i], vals[i]], Vector2(40 + (i % 2) * 330, py + 40 + (i / 2) * 32), 22, Color(0.8, 0.82, 0.9), 320, HORIZONTAL_ALIGNMENT_LEFT)
		wrapt("Resonance is banked in the jar when you rest. If you fall, what you carry drops where you fell.", Vector2(44, py + 176), 20, Color(0.6, 0.62, 0.7), 630)
	else:
		var kind := "Special skill" if sel < 40 else ("Capstone" if sel < 48 else "Stat bonus")
		var where := ""
		if sel < 48:
			var s := sel / 5 if sel < 40 else sel - 40
			where = "%s · %s · %s" % [PTree.STATS[s], PTree.REGION[s], ("ring %d" % (sel % 5 + 1)) if sel < 40 else "rim"]
		else:
			where = "Ring %d, between %s and %s" % [PTree.ring_of(sel) + 1, PTree.STATS[(sel - 48) / 6], PTree.STATS[((sel - 48) / 6 + 1) % 8]]
		txt(kind + " · " + where, Vector2(44, py - 12), 20, Color(0.6, 0.65, 0.75), 640, HORIZONTAL_ALIGNMENT_LEFT)
		txt(PTree.node_name(sel), Vector2(44, py + 30), 34, Color(1, 1, 1), 640, HORIZONTAL_ALIGNMENT_LEFT)
		var y := wrapt(PTree.node_desc(sel), Vector2(44, py + 76), 24, Color(0.85, 0.87, 0.92), 630)
		var why := PTree.why_locked(sel)
		var line := "" if Game.owned.has(sel) else "Cost %d" % PTree.cost(sel)
		if why != "" and why != "Owned":
			line += "   (" + why + ")"
		txt("Owned" if Game.owned.has(sel) else line, Vector2(44, maxf(y + 4, py + 196)), 22, Color(1, 0.85, 0.5) if why == "" else Color(0.75, 0.6, 0.55), 640, HORIZONTAL_ALIGNMENT_LEFT)
	# Buttons.
	if confirm_respec:
		button(BTN_BUY, "Respec", true)
		button(BTN_OUT, "Cancel", true)
	else:
		var lbl := "Learn"
		var on := sel >= 0 and PTree.can_buy(sel)
		if sel >= 0 and PTree.why_locked(sel).begins_with("Side closed"):
			lbl = "Open side"
			on = PTree.dirs_free() > 0
		button(BTN_BUY, lbl, on)
		button(BTN_OUT, "Leave", true)
	if msg_t > 0.0:
		txt(msg, Vector2(0, 1250), 26, Color(1, 0.9, 0.5, minf(msg_t, 1.0)))
