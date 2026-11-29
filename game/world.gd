extends Node2D
# Overworld: grid movement, NPCs, scripted scenes and dialogue (data in story.json).
# Sprite sheets load from res://art/world/<id>.png: 3 columns (walk frames) x 4 rows (down, left, right, up).

const TS := 64.0          # 16 px tiles drawn at 4x
const STEP_T := 0.2       # seconds per tile
const MAP_Y := 60.0
const DIRS := {"down": Vector2i(0, 1), "up": Vector2i(0, -1), "left": Vector2i(-1, 0), "right": Vector2i(1, 0)}
const LET := {"U": "up", "D": "down", "L": "left", "R": "right"}
const ROW := {"down": 0, "left": 1, "right": 2, "up": 3}
const SOLID := "#TH~wGXBFOLK=CRAQ+^YDZt"

var data := {}
var mdata := {}           # current map entry from story.json maps
var map: Array = []
var actors := {}
var dlg: Dialogue
var font: Font
var clock := 0.0
var menu := ""            # "" | "first" (first-launch sync offer) | "settings" | "restart" (confirm)
var sync_ms := 0          # saved audio delay
var synced := false
var boot_cold := false
const GEAR := Rect2(636, 20, 64, 64)
const BTN_A := Rect2(160, 640, 400, 90)
const BTN_B := Rect2(160, 760, 400, 90)
const BTN_C := Rect2(160, 880, 400, 90)

# On-screen controls (design coords, 720x1280): d-pad bottom left, A/B bottom right.
const PAD_C := Vector2(150, 1110)
const PAD_R := 120.0
const A_C := Vector2(620, 1060)
const B_C := Vector2(505, 1150)
const AB_R := 55.0
var touches := {}         # touch index -> "pad" | "a" | "b"
var pad_dir := ""
var running := false

var scene_id := ""
var step := -1
var wait_t := 0.0
var wait_for := ""
var emotes := {}   # id -> [icon, time left]
var tex_cache := {}
var cam := Vector2.ZERO   # map point shown at FOCUS
var cam_id := "player"
var cam_pt = null         # Vector2 tile focus when a cam step gives [x, y]
var zoom := 1.0
var zoom_to := 1.0
const FOCUS := Vector2(360, 580)
var fade := 0.0           # black overlay alpha
var fade_to := 0.0
var fade_spd := 1.0
var caption := ""
var caption_big := false
var flash := 0.0
var flash_col := Color.WHITE
var hint := ""
var hint_t := 0.0
var warp := 0.0           # vision distortion, eases toward warp_to
var warp_to := 0.0
var shake := 0.0
var tint_ov = null        # scene override of the map tint ("" = none)
var weather = null        # scene override: "rain" | "snow" | ""
var loc := ""             # location banner text, shown over the scene
var loc_t := 0.0
var mem := ""             # memory vignette id drawn over the screen ("" = none)
var mem_t := 0.0
var mem_dur := 0.0        # 0 = held until {"memory": ""}
var smoke_at = null       # tile with a rising smoke plume (per map)
var portal_id := ""       # actor opening a time portal (sends the carried baby away)
var portal_t := 0.0
var portal_dur := 1.0
var bolts: Array = []     # magic bolts in flight: {a, b, t, dur, deflect}
var bursts: Array = []    # spark bursts: {p, t}
var pocket_id := ""       # actor folding the map's buildings into a pocket dimension
var pocket_set := ""
var pocket_t := 0.0
var pocket_dur := 1.0
static var SFX := {}      # procedural sounds, built once
var sfx_pl: Array = []
var amb_pl: AudioStreamPlayer
var amb_id := ""
var region := -1          # index into the map's "regions" (big maps: banner, tint, weather, ambience per band of rows)
var enc_grace := 1.2      # seconds before map enemies can start a fight
var enc_id := ""          # enemy that just caught the player
var enc_t := 0.0
var bmap = null            # map the building cache was made for
var bld := {}              # tile -> {"r": Rect2i, "k": "house"/"stilt"/"church"}
var tree_ui: TreeUI = null # Merlin's tree, open at a campfire
var res_pop := 0.0         # glow on the Resonance counter after a pickup


func _ready() -> void:
	font = ThemeDB.fallback_font
	setup_audio()
	Game.load_save()
	data = JSON.parse_string(FileAccess.get_file_as_string("res://story.json"))
	var started: bool = Game.flags.get("started", false)
	var cold := Game.npc_pos.is_empty()
	var resume_map: bool = started and data.maps.has(Game.map)
	load_map(Game.map if resume_map else data.start_map, Game.spawn if resume_map and cold and Game.spawn.size() == 2 else null)
	for id in Game.npc_pos:
		if actors.has(id):
			actors[id].tile = Game.npc_pos[id][0]
			actors[id].from = actors[id].tile
			actors[id].dir = Game.npc_pos[id][1]
			actors[id].hidden = Game.npc_pos[id][2]
	Game.npc_pos = {}
	for id in actors:
		if actors[id].foe >= 0 and Game.defeated.has(id):
			actors[id].hidden = true
	region = -1
	update_region()
	snap_cam()
	if not started:
		fade = 1.0
		fade_to = 1.0
	dlg = Dialogue.new()
	add_child(dlg)
	dlg.done.connect(next_step)
	var cf := ConfigFile.new()
	cf.load("user://sync.cfg")
	if cf.has_section_key("audio", "lat2"):
		sync_ms = int(cf.get_value("audio", "lat2") * 1000)
		synced = true
	boot_cold = cold
	if not Game.booted:
		menu = "title"   # first tap also unlocks web audio
		return
	boot()


func boot() -> void:
	var cold := boot_cold
	var started: bool = Game.flags.get("started", false)
	var cf := ConfigFile.new()
	cf.load("user://sync.cfg")
	if not cf.get_value("game", "sync_offered", false):
		cf.set_value("game", "sync_offered", true)
		cf.save("user://sync.cfg")
		if not synced:
			menu = "first"
			return   # intro runs after the offer (Later) or on return from sync
	if not Game.resume.is_empty():
		var r: Dictionary = Game.resume
		Game.resume = {}
		run_scene(r.scene, r.i + 1)
	elif not started:
		begin()
	elif cold and mdata.has("restart"):
		# App reopened: replay this map's entry scene (or the first whose "if" holds).
		var rs = mdata.restart
		if rs is String:
			run_scene(rs)
		else:
			for e in rs:
				if cond(e.get("if", "")):
					run_scene(e.scene)
					break


func begin() -> void:
	Game.flags["started"] = true
	run_scene(data.start_scene)


func load_map(id: String, at = null, dir := "") -> void:
	# Replace the map and its actors. The controlled character comes from the map's "player".
	mdata = data.maps[id]
	Game.map = id
	map = mdata.tiles
	actors = {}
	var start := Vector2i(1, 1)
	for y in map.size():
		var x: int = map[y].find("P")
		if x >= 0:
			start = Vector2i(x, y)
	if mdata.has("start"):
		start = Vector2i(mdata.start[0], mdata.start[1])
	if at != null:
		start = Vector2i(at[0], at[1])
	add_actor("player", mdata.get("player", "arthur"), {}, start, dir if dir != "" else mdata.get("dir", "up"))
	for id_ in mdata.get("npcs", {}):
		var n: Dictionary = mdata.npcs[id_]
		add_actor(id_, n.get("char", id_), n, Vector2i(n.at[0], n.at[1]), n.get("dir", "down"))
	emotes = {}
	cam_id = "player"
	tint_ov = null
	weather = null
	smoke_at = null
	bolts.clear()
	pocket_id = ""
	warp = 0.0
	warp_to = 0.0
	set_amb(mdata.get("amb", ""))
	snap_cam()


func add_actor(id: String, cid: String, n: Dictionary, tile: Vector2i, dir: String) -> void:
	var d: Dictionary = data.chars.get(cid, {})
	actors[id] = {"id": id, "cid": cid, "name": d.get("name", cid), "col": Color(d.get("col", "#888888")),
		"glow": d.get("glow", ""), "kind": d.get("kind", ""),
		"tile": tile, "from": tile, "mv": 1.0, "dir": dir, "path": [], "show": n.get("show", ""),
		"talk": n.get("talk", ""), "steps": 0, "spd": 1.0, "hidden": n.get("hidden", false),
		"down": false, "fall": 0.0, "carry": n.get("carry", false),
		"item": n.get("item", ""), "swing": 0.0,
		"foe": int(n.get("foe", -1)), "pat": n.get("patrol", ""), "pi": 0, "amb": int(n.get("ambush", 0)),
		"chase": false, "home": tile}
	if n.get("down", false):
		actors[id].down = true
		actors[id].fall = 1.0


func cond(c: String) -> bool:
	if c == "":
		return true
	if c.begins_with("!"):
		return not Game.flags.get(c.substr(1), false)
	return Game.flags.get(c, false)


func visible_actor(a: Dictionary) -> bool:
	return not a.hidden and cond(a.show)


func solid(t: Vector2i, ignore := "") -> bool:
	if t.y < 0 or t.y >= map.size() or t.x < 0 or t.x >= map[t.y].length():
		return true
	if SOLID.contains(map[t.y][t.x]):
		return true
	for id in actors:
		var a: Dictionary = actors[id]
		if id != ignore and visible_actor(a) and (a.tile == t or (a.mv < 1.0 and a.from == t)):
			return true
	return false


func try_move(a: Dictionary, dir: String, forced := false) -> bool:
	a.dir = dir
	var t: Vector2i = a.tile + DIRS[dir]
	if not forced and solid(t, a.id):
		return false
	a.from = a.tile
	a.tile = t
	a.mv = 0.0
	a.steps += 1
	if visible_actor(a) and (a.id == "player" or scene_id != ""):
		play("step", -20.0)
	return true


func busy() -> bool:
	return scene_id != "" or dlg.active or menu != ""


# ---------- scenes ----------

func run_scene(id: String, i := 0) -> void:
	scene_id = id
	step = i - 1
	next_step()


func next_step() -> void:
	if scene_id == "":
		return
	step += 1
	var steps: Array = data.scenes[scene_id]
	caption = ""
	if step >= steps.size():
		scene_id = ""
		mem = ""
		cam_id = "player"
		cam_pt = null
		zoom_to = 1.0
		Game.save()
		return
	var c: Dictionary = steps[step]
	if not cond(c.get("if", "")):
		next_step()
		return
	if c.has("say"):
		play("blip", -6.0)
		var id: String = c.say
		var a = actors.get(id)
		dlg.show_line(c.get("name", a.name if a else ""), a.cid if a else "", c.get("face", "neutral"), c.text,
			a.col if a else Color(c.get("col", "#666666")))
	elif c.has("walk"):
		var a: Dictionary = actors[c.walk]
		for ch in String(c.path):
			a.path.append(LET[ch])
		a.spd = float(c.get("spd", 1.0))
		wait_for = c.walk
	elif c.has("turn"):
		var a: Dictionary = actors[c.turn]
		a.dir = face_toward(a, actors[c.dir]) if actors.has(c.dir) else c.dir
		next_step()
	elif c.has("emote"):
		emotes[c.emote] = [c.icon, 0.9]
		play({"!": "pop", "?": "query"}.get(c.icon, "dots"), -4.0)
		wait_t = 0.9
	elif c.has("wait"):
		wait_t = float(c.wait)
	elif c.has("set"):
		Game.flags[c.set] = true
		next_step()
	elif c.has("unset"):
		Game.flags.erase(c.unset)
		next_step()
	elif c.has("goto"):
		run_scene(c.goto)
	elif c.has("battle"):
		start_battle(c)
	elif c.has("map"):
		Game.spawn = []
		load_map(c.map, c.get("at"), c.get("dir", ""))
		region = -1
		update_region()
		next_step()
	elif c.has("rest"):
		# Campfire: enemies return, the game saves here.
		Game.defeated = {}
		for id in actors:
			var a: Dictionary = actors[id]
			if a.foe >= 0:
				a.tile = a.home
				a.from = a.home
				a.path = []
				a.chase = false
				a.pi = 0
				a.hidden = a.amb > 0
		Game.spawn = [actors.player.tile.x, actors.player.tile.y]
		Game.bank += Game.res   # the jar at camp holds it safe
		Game.res = 0
		Game.sw_used = false
		Game.save()
		flash = 0.5
		flash_col = Color(1, 0.7, 0.3)
		play("pop")
		next_step()
	elif c.has("fade"):
		fade_to = 1.0 if c.fade == "out" else 0.0
		var t := float(c.get("t", 0.8))
		if t <= 0.0:
			fade = fade_to
			next_step()
		else:
			fade_spd = 1.0 / t
			wait_t = t
	elif c.has("caption"):
		caption = c.caption
		caption_big = c.get("big", false)
		wait_t = float(c.get("t", 2.0))
	elif c.has("flash"):
		flash = 1.0
		flash_col = Color(c.get("col", "#ffffff"))
		if c.get("snd", "zap") != "":
			play(c.get("snd", "zap"))
		if c.has("shake"):
			shake = float(c.shake)
		wait_t = float(c.flash)
	elif c.has("place"):
		var a: Dictionary = actors[c.place]
		var t: Vector2i = actors[c.near].tile + Vector2i(c.off[0], c.off[1]) if c.has("near") else Vector2i(c.at[0], c.at[1])
		a.tile = t
		a.from = t
		a.mv = 1.0
		a.hidden = false
		if c.has("dir"):
			a.dir = face_toward(a, actors[c.dir]) if actors.has(c.dir) else c.dir
		next_step()
	elif c.has("hide"):
		actors[c.hide].hidden = true
		next_step()
	elif c.has("approach"):
		# Walk toward another actor until next to it.
		var a: Dictionary = actors[c.approach]
		var t: Vector2i = actors[c.to].tile
		var at: Vector2i = a.tile
		while absi(t.x - at.x) + absi(t.y - at.y) > 1:
			var d := Vector2i(signi(t.x - at.x), 0) if at.x != t.x and (absi(t.x - at.x) >= absi(t.y - at.y) or at.y == t.y) else Vector2i(0, signi(t.y - at.y))
			at += d
			a.path.append(DIRS.find_key(d))
		a.spd = float(c.get("spd", 1.0))
		wait_for = c.approach
	elif c.has("back"):
		# Step one tile away from another actor (if free), still facing it.
		var a: Dictionary = actors[c.back]
		var dir := face_toward(a, actors[c.from])
		var away: String = {"up": "down", "down": "up", "left": "right", "right": "left"}[dir]
		if not solid(a.tile + DIRS[away], a.id):
			try_move(a, away, true)
		a.dir = dir
		a.spd = float(c.get("spd", 1.0))
		wait_t = STEP_T / a.spd + 0.05
	elif c.has("cam"):
		if c.cam is Array:
			cam_pt = Vector2(c.cam[0], c.cam[1])
		else:
			cam_id = c.cam
			cam_pt = null
		next_step()
	elif c.has("zoom"):
		zoom_to = float(c.zoom)
		if c.get("snap", false):
			zoom = zoom_to
		next_step()
	elif c.has("fall"):
		actors[c.fall].down = true
		play("thud")
		wait_t = 0.7
	elif c.has("rise"):
		actors[c.rise].down = false
		wait_t = 0.4
	elif c.has("carry"):
		actors[c.carry].carry = c.get("v", true)
		next_step()
	elif c.has("loc"):
		loc = c.loc
		loc_t = float(c.get("t", 3.5))
		next_step()
	elif c.has("smoke"):
		smoke_at = Vector2(c.smoke[0], c.smoke[1])
		next_step()
	elif c.has("bolt"):
		# Magic bolt from caster to target; "deflect" has the target bat it away.
		var a: Dictionary = actors[c.bolt]
		var b: Dictionary = actors[c.at]
		var dur := float(c.get("t", 0.7))
		bolts.append({"a": apos(a) + Vector2(TS / 2.0, 24), "b": apos(b) + Vector2(TS / 2.0, 30),
			"t": 0.0, "dur": dur, "deflect": c.get("deflect", false), "hit": c.at})
		play("zap", -8.0)
		wait_t = dur + 0.25
	elif c.has("pocket"):
		pocket_id = c.pocket
		pocket_set = c.get("tiles", "HCFK")
		pocket_t = 0.0
		pocket_dur = float(c.get("t", 3.5))
		wait_t = pocket_dur + 0.3
		play("hum")
		play("whoosh", -4.0)
	elif c.has("portal"):
		portal_id = c.portal
		portal_t = 0.0
		portal_dur = float(c.get("t", 2.2))
		wait_t = portal_dur
		play("hum")
	elif c.has("sfx"):
		play(c.sfx, float(c.get("db", 0.0)))
		next_step()
	elif c.has("shake"):
		shake = float(c.shake)
		next_step()
	elif c.has("give"):
		actors[c.give].item = c.get("item", "")
		next_step()
	elif c.has("swing"):
		actors[c.swing].swing = 1.0
		play(c.get("snd", "whoosh"))
		wait_t = float(c.get("t", 0.45))
	elif c.has("warp"):
		warp_to = float(c.warp)
		next_step()
	elif c.has("memory"):
		# Placeholder animated memory/vision vignette. "t" blocks for that long; "hold" keeps it up behind dialogue.
		if c.memory == "":
			mem_dur = mem_t + 0.35
			next_step()
		else:
			mem = c.memory
			mem_t = 0.0
			caption = c.get("text", "")
			caption_big = false
			mem_dur = 0.0 if c.get("hold", false) else float(c.get("t", 1.5))
			if mem_dur == 0.0:
				next_step()
			else:
				wait_t = mem_dur
	elif c.has("tint"):
		tint_ov = c.tint
		next_step()
	elif c.has("weather"):
		weather = c.weather
		next_step()
	elif c.has("save"):
		Game.save()
		next_step()
	elif c.has("camp"):
		if Game.flags.get("merlin_away", false):
			# The tree is Merlin's: locked while he's away. Resonance still goes into the jar.
			hint = "Merlin's place by the fire is empty. His tree waits for him."
			hint_t = 4.0
			next_step()
			return
		tree_ui = TreeUI.new()
		add_child(tree_ui)
		tree_ui.closed.connect(func():
			tree_ui = null
			next_step())
	elif c.has("hint"):
		hint = c.hint
		hint_t = 7.0
		next_step()
	else:
		next_step()


func face_toward(a: Dictionary, b: Dictionary) -> String:
	var d: Vector2i = b.tile - a.tile
	if absi(d.x) > absi(d.y):
		return "right" if d.x > 0 else "left"
	return "down" if d.y > 0 else "up"


func start_battle(c: Dictionary) -> void:
	Game.foe = -1 if str(c.battle) == "training" else int(c.battle)
	if c.has("flag"):
		Game.flags[c.flag] = true   # applied now; the battle can't be lost, only retried
	Game.resume = {"scene": scene_id, "i": step}
	leave()


func leave() -> void:
	Game.npc_pos = {}
	for id in actors:
		Game.npc_pos[id] = [actors[id].tile, actors[id].dir, actors[id].hidden]
	Game.save()
	get_tree().change_scene_to_file("res://main.tscn")


func open_sync() -> void:
	Game.foe = -3
	leave()


func restart_story() -> void:
	Game.flags = {}
	Game.map = ""
	Game.res = 0
	Game.bank = 0
	Game.life = 0
	Game.spent = 0
	Game.owned = {}
	Game.sides = []
	Game.drop = {}
	Game.sw_used = false
	Game.defeated = {}
	Game.spawn = []
	Game.npc_pos = {}
	Game.resume = {}
	Game.save()
	get_tree().reload_current_scene()


func menu_tap(p: Vector2) -> void:
	if menu == "title":
		Game.booted = true
		menu = ""
		play("chime", -6.0)
		boot()
		queue_redraw()
		return
	if menu == "restart" and BTN_A.has_point(p):
		restart_story()
	elif BTN_A.has_point(p) and menu != "restart":
		open_sync()
	elif menu == "restart":
		if BTN_B.has_point(p):
			menu = "settings"
		return
	elif BTN_C.has_point(p) and menu == "settings":
		menu = "restart"
	elif BTN_B.has_point(p):
		var was := menu
		menu = ""
		if was == "first" and not Game.flags.get("started", false):
			begin()
	queue_redraw()


# ---------- loop ----------

func _process(delta: float) -> void:
	clock += delta
	for id in actors:
		var a: Dictionary = actors[id]
		if a.mv < 1.0:
			var sp: float = a.spd * (2.0 if id == "player" and running and scene_id == "" else 1.0)
			a.mv = minf(a.mv + delta * sp / STEP_T, 1.0)
			if a.mv >= 1.0 and id == "player" and not busy():
				check_triggers()
		if a.mv >= 1.0 and not a.path.is_empty():
			try_move(a, a.path.pop_front(), true)
		elif a.mv >= 1.0 and wait_for != id:
			a.spd = 1.0
	if wait_for != "":
		var w: Dictionary = actors[wait_for]
		if w.mv >= 1.0 and w.path.is_empty():
			wait_for = ""
			next_step()
	if wait_t > 0.0:
		wait_t -= delta
		if wait_t <= 0.0:
			next_step()
	for id in emotes.keys():
		emotes[id][1] -= delta
		if emotes[id][1] <= 0.0:
			emotes.erase(id)
	fade = move_toward(fade, fade_to, delta * fade_spd)
	amb_pl.volume_db = -10.0 + linear_to_db(maxf(1.0 - fade, 0.001))   # ambience fades with the screen
	flash = maxf(flash - delta * 2.0, 0.0)
	res_pop = maxf(res_pop - delta, 0.0)
	loc_t = maxf(loc_t - delta, 0.0)
	if mem != "":
		mem_t += delta
		if mem_dur > 0.0 and mem_t >= mem_dur:
			mem = ""
	for bl in bolts.duplicate():
		bl.t += delta
		if bl.t >= bl.dur:
			bolts.erase(bl)
			bursts.append({"p": bl.b, "t": 0.0})
			if bl.get("deflect", false):
				play("clang", -4.0)
				actors[bl.hit].swing = 1.0
				bolts.append({"a": bl.b, "b": bl.b + Vector2(320, -620), "t": 0.0, "dur": 0.45})
			elif bl.has("hit"):
				play("thud")
				shake = maxf(shake, 0.25)
	for bu in bursts.duplicate():
		bu.t += delta
		if bu.t > 0.5:
			bursts.erase(bu)
	if pocket_id != "":
		pocket_t += delta
		if pocket_t >= pocket_dur:
			var m2: Array = []
			for row in map:
				var r2 := ""
				for ch in row:
					r2 += "." if pocket_set.contains(ch) else ch
				m2.append(r2)
			map = m2
			pocket_id = ""
			play("pop")
	if portal_id != "":
		portal_t += delta
		if portal_t >= portal_dur * 0.35 and actors.has(portal_id):
			actors[portal_id].carry = false
		if portal_t >= portal_dur:
			portal_id = ""
	if not busy():
		hint_t -= delta
	for id in actors:
		var a: Dictionary = actors[id]
		a.fall = move_toward(a.fall, 1.0 if a.down else 0.0, delta * 3.0)
		a.swing = maxf(a.swing - delta * 3.0, 0.0)
	warp = move_toward(warp, warp_to, delta * 1.5)
	shake = maxf(shake - delta * 1.5, 0.0)
	zoom = lerpf(zoom, zoom_to, minf(delta * 3.0, 1.0))
	cam = cam.lerp(cam_target(), minf(delta * 6.0, 1.0))
	var p: Dictionary = actors.player
	running = touches.values().has("b")
	if pad_dir != "" and not busy() and enc_id == "" and p.mv >= 1.0:
		try_move(p, pad_dir)
	enemies(delta)
	queue_redraw()


func update_region() -> void:
	var rs: Array = mdata.get("regions", [])
	var y: int = actors.player.tile.y
	for i in rs.size():
		if y >= int(rs[i].y[0]) and y <= int(rs[i].y[1]):
			if i == region:
				return
			region = i
			var r: Dictionary = rs[i]
			tint_ov = r.get("tint", "")
			weather = r.get("weather", "")
			set_amb(r.get("amb", mdata.get("amb", "")))
			if r.has("name") and scene_id == "":
				loc = r.name
				loc_t = 3.5
			return


func enemies(delta: float) -> void:
	# Map enemies: patrol a looped path or wait hidden in ambush; both give chase when close, and touching one starts a battle.
	var p: Dictionary = actors.player
	if enc_id != "":
		enc_t -= delta
		if enc_t <= 0.0:
			var e: Dictionary = actors[enc_id]
			Game.defeated[enc_id] = true   # battles can't be lost, only retried
			e.hidden = true
			Game.foe = e.foe
			Game.resume = {}
			enc_id = ""
			leave()
		return
	if busy():
		return
	enc_grace = maxf(enc_grace - delta, 0.0)
	for id in actors:
		var e: Dictionary = actors[id]
		if e.foe < 0 or e.down:
			continue
		var d: Vector2i = p.tile - e.tile
		var dist := absi(d.x) + absi(d.y)
		if dist > 14:
			continue
		if e.hidden:
			if e.amb > 0 and dist <= e.amb and not Game.defeated.has(id):
				e.hidden = false
				e.chase = true
				e.spd = 1.3
				e.dir = face_toward(e, p)
				emotes[id] = ["!", 0.8]
				play("clang", -6.0)
			continue
		if enc_grace <= 0.0 and dist <= 1 and p.mv >= 0.5:
			enc_id = id
			enc_t = 0.6
			e.dir = face_toward(e, p)
			p.dir = face_toward(p, e)
			emotes[id] = ["!", 0.8]
			flash = 0.6
			flash_col = Color(1, 1, 1)
			play("clang")
			return
		if e.mv < 1.0:
			continue
		if not e.chase and dist <= 3:
			e.chase = true
			e.spd = 1.2
			emotes[id] = ["!", 0.8]
		if e.chase:
			var first := "right" if d.x > 0 else "left"
			var second := "down" if d.y > 0 else "up"
			if absi(d.y) > absi(d.x):
				var sw := first
				first = second
				second = sw
			if not try_move(e, first) and d.x != 0 and d.y != 0:
				try_move(e, second)
		elif e.pat != "":
			if not try_move(e, LET[e.pat[e.pi]]):
				e.dir = LET[e.pat[e.pi]]
			else:
				e.pi = (e.pi + 1) % e.pat.length()


func check_triggers() -> void:
	update_region()
	var t: Vector2i = actors.player.tile
	var dr := Game.drop
	if not dr.is_empty() and dr.map == Game.map and Vector2i(dr.x, dr.y) == t:
		Game.res += int(dr.amt)
		Game.drop = {}
		Game.save()
		res_pop = 1.5
		flash = 0.35
		flash_col = Color(0.6, 0.8, 1.0)
		play("pop")
		hint = "Recovered %d Resonance" % int(dr.amt)
		hint_t = 2.5
	for tr in mdata.get("triggers", []):
		var hit: bool = (tr.has("y") and int(tr.y) == t.y) or (tr.has("at") and Vector2i(tr.at[0], tr.at[1]) == t)
		if hit and cond(tr.get("if", "")):
			run_scene(tr.scene)
			return


func interact() -> void:
	var p: Dictionary = actors.player
	var t: Vector2i = p.tile + DIRS[p.dir]
	for id in actors:
		var a: Dictionary = actors[id]
		if id != "player" and visible_actor(a) and a.tile == t and a.talk != "":
			a.dir = face_toward(a, p)
			run_scene(a.talk)
			return


func origin() -> Vector2:
	var vs := get_viewport_rect().size
	return Vector2((vs.x - 720.0) / 2.0, (vs.y - 1280.0) / 2.0)


func dir_from(p: Vector2) -> String:
	var d := p - PAD_C
	if d.length() < 18.0:
		return ""
	if absf(d.x) > absf(d.y):
		return "right" if d.x > 0 else "left"
	return "down" if d.y > 0 else "up"


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventScreenTouch or event is InputEventScreenDrag):
		return
	var p: Vector2 = event.position - origin()
	var idx: int = event.index
	if event is InputEventScreenDrag:
		if touches.get(idx, "") == "pad":
			pad_dir = dir_from(p)
		return
	if not event.pressed:
		if touches.get(idx, "") == "pad":
			pad_dir = ""
		touches.erase(idx)
		return
	if tree_ui != null:
		tree_ui.tap(p)
	elif menu != "":
		menu_tap(p)
	elif dlg.active:
		dlg.tap()   # any tap (A, B or anywhere) advances text
	elif scene_id == "" and GEAR.has_point(p):
		menu = "settings"
		queue_redraw()
	elif p.distance_to(PAD_C) < PAD_R + 40:
		touches[idx] = "pad"
		pad_dir = dir_from(p)
	elif p.distance_to(A_C) < AB_R + 20:
		touches[idx] = "a"
		if not busy():
			interact()
	elif p.distance_to(B_C) < AB_R + 20:
		touches[idx] = "b"


# ---------- drawing ----------

func cam_target() -> Vector2:
	# Focus point in map pixels, kept inside the map (centred when the map is narrower than the view).
	var f: Vector2
	if cam_pt != null:
		f = cam_pt * TS + Vector2(TS, TS) / 2.0
	else:
		f = apos(actors.get(cam_id, actors.player)) + Vector2(TS, TS) / 2.0
	var mw: float = map[0].length() * TS
	var mh: float = map.size() * TS
	var hw := 360.0 / zoom
	f.x = mw / 2.0 if mw <= hw * 2.0 else clampf(f.x, hw, mw - hw)
	var lo := FOCUS.y / zoom - MAP_Y
	var hi := mh + MAP_Y - (1280.0 - FOCUS.y) / zoom
	f.y = maxf(minf(f.y, hi), lo)
	return f


func snap_cam() -> void:
	zoom = zoom_to
	cam = cam_target()


func map_x() -> float:
	return (720.0 - map[0].length() * TS) / 2.0


func _draw() -> void:
	var vs := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vs), Color(mdata.get("bg", "#21382a")))
	var jit := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake * 18.0
	var base := Transform2D(0.0, Vector2(zoom, zoom), 0.0, origin() + FOCUS - cam * zoom + jit)
	draw_set_transform_matrix(base)
	# Only the tiles on screen (big maps).
	var tl: Vector2 = (cam - (FOCUS + origin()) / zoom) / TS
	var y0 := maxi(int(tl.y) - 10, 0)
	var y1 := mini(int(tl.y + vs.y / zoom / TS) + 3, map.size())
	var x0 := maxi(int(tl.x) - 8, 0)
	var x1 := int(tl.x + vs.x / zoom / TS) + 3
	for y in range(y0, y1):
		if warp > 0.0:
			draw_set_transform_matrix(base * Transform2D(0.0, Vector2(wob(y), 0)))
		for x in range(x0, mini(x1, map[y].length())):
			if pocket_id != "" and pocket_set.contains(map[y][x]):
				draw_tile(".", x, y)
			else:
				draw_tile(map[y][x], x, y)
	if pocket_id != "" and actors.has(pocket_id):
		draw_pocket(base)
	draw_set_transform_matrix(base)
	var dr := Game.drop
	if not dr.is_empty() and dr.map == Game.map:
		var dp := Vector2(dr.x, dr.y) * TS + Vector2(TS / 2.0, TS / 2.0)
		for k in 3:
			var f := fmod(clock * 0.6 + k / 3.0, 1.0)
			draw_circle(dp + Vector2(sin(clock * 2.0 + k * 2.1) * 8.0, -f * 40.0), 10.0 * (1.0 - f), Color(0.55, 0.8, 1.0, 0.7 * (1.0 - f)))
		draw_circle(dp, 14.0 + 3.0 * sin(clock * 4.0), Color(0.5, 0.75, 1.0, 0.35))
		draw_circle(dp, 7.0, Color(0.85, 0.95, 1.0, 0.9))
	var order: Array = actors.values().filter(visible_actor)
	order.sort_custom(func(a, b): return a.tile.y < b.tile.y)
	for a in order:
		var ab: Transform2D = base * Transform2D(0.0, Vector2(wob(a.tile.y), 0)) if warp > 0.0 else base
		if a.fall > 0.0:
			var piv := apos(a) + Vector2(TS / 2.0, TS - 6.0)
			draw_set_transform_matrix(ab * Transform2D(0.0, piv) * Transform2D(a.fall * PI / 2.0, Vector2.ZERO) * Transform2D(0.0, -piv))
		else:
			draw_set_transform_matrix(ab)
		draw_actor(a)
		if a.swing > 0.0:
			var sc := apos(a) + Vector2(TS / 2.0, TS / 2.0 - 16.0)
			var ang := Vector2(DIRS[a.dir]).angle()
			draw_arc(sc, 58.0, ang - 1.1, ang + 1.1, 16, Color(1, 1, 1, a.swing * 0.85), 6.0)
	draw_set_transform_matrix(base)
	var tn = tint_ov if tint_ov != null else mdata.get("tint", "")
	if tn != "":
		draw_rect(Rect2(-2000, -2000, 5000, 8000), Color(tn))
	if warp > 0.0:
		draw_rect(Rect2(-2000, -2000, 5000, 8000), Color(0.55, 0.2, 0.85, warp * (0.18 + 0.08 * sin(clock * 11.0))))
	for a in order:
		if a.glow != "" and a.fall == 0.0:
			var b := apos(a) + Vector2(0, -32)
			var g := Color(a.glow)
			match a.dir:
				"down": p4(5, 6, 1, 2, g, b); p4(10, 6, 1, 2, g, b)
				"left": p4(4, 6, 1, 2, g, b)
				"right": p4(11, 6, 1, 2, g, b)
	if smoke_at != null:
		draw_smoke(smoke_at * TS + Vector2(TS / 2.0, TS / 2.0))
	for bl in bolts:
		var k: float = bl.t / bl.dur
		var p: Vector2 = bl.a.lerp(bl.b, k * k * (3.0 - 2.0 * k))
		for j in 5:
			var q: Vector2 = bl.a.lerp(bl.b, maxf(0.0, k - j * 0.05))
			draw_circle(q, 10.0 - j * 1.6, Color(0.55, 0.9, 1.0, 0.5 - j * 0.09))
		draw_circle(p, 12.0, Color(0.55, 0.9, 1.0, 0.6))
		draw_circle(p, 6.0, Color(1, 1, 1))
	for bu in bursts:
		var k2: float = bu.t / 0.5
		draw_arc(bu.p, 8.0 + k2 * 40.0, 0, TAU, 20, Color(0.7, 0.95, 1.0, 1.0 - k2), 4.0)
		for j in 8:
			var d := Vector2.from_angle(j * TAU / 8.0 + 0.4)
			draw_rect(Rect2(bu.p + d * (10.0 + k2 * 46.0) - Vector2(3, 3), Vector2(6, 6)), Color(1, 1, 1, 1.0 - k2))
	if portal_id != "" and actors.has(portal_id):
		draw_portal(actors[portal_id])
	var wx = weather if weather != null else ("rain" if mdata.get("rain", false) else "")
	if wx == "fog":   # low drifting banks: ambushes hide in it
		for i in 14:
			var fx := fmod(i * 173.1 + clock * (18.0 + i % 4 * 6.0), 1400.0) + cam.x - 700.0
			var fy := fmod(i * 97.7, 1500.0) + cam.y - 750.0
			for j in 3:
				draw_circle(Vector2(fx + j * 70.0, fy + sin(clock * 0.5 + i + j) * 10.0), 90.0 - j * 15.0, Color(0.85, 0.88, 0.9, 0.13))
	if wx == "snow":
		for i in 70:
			var sx := fmod(i * 97.3 + sin(clock * 0.8 + i) * 30.0 + 2000.0, map[0].length() * TS)
			var sy := fmod(i * 211.7 + clock * 90.0, 1400.0) + cam.y - 700
			draw_rect(Rect2(sx, sy, 6, 6), Color(1, 1, 1, 0.8))
	if wx == "rain":
		for i in 60:
			var rx := fmod(i * 97.3 + clock * 60.0, map[0].length() * TS)
			var ry := fmod(i * 211.7 + clock * 900.0, 1400.0) + cam.y - 700
			draw_line(Vector2(rx, ry), Vector2(rx - 6, ry + 26), Color(0.7, 0.8, 1.0, 0.35), 2)
	for id in emotes:
		var a: Dictionary = actors[id]
		var c := apos(a) + Vector2(TS / 2.0, -48)
		draw_rect(Rect2(c - Vector2(22, 26), Vector2(44, 48)), Color(0.12, 0.1, 0.14))
		draw_rect(Rect2(c - Vector2(18, 22), Vector2(36, 40)), Color(1, 1, 1))
		draw_string(font, c + Vector2(-9, 13), emotes[id][0], HORIZONTAL_ALIGNMENT_CENTER, 18, 34, Color(0.8, 0.15, 0.15))
	draw_set_transform(origin())
	if fade > 0.0:
		draw_rect(Rect2(-2000, -2000, 5000, 5000), Color(0, 0, 0, fade))
	if mem != "":
		draw_memory()
	if caption != "":
		var lines := caption.split("\n")
		var sz := 72 if caption_big else 32
		var cy := 1110.0 if mem != "" else 600.0
		for i in lines.size():
			draw_string(font, Vector2(40, cy + (i - lines.size() / 2.0) * sz * 1.4), lines[i],
				HORIZONTAL_ALIGNMENT_CENTER, 640, sz, Color(1, 1, 1, 0.92))
	if loc_t > 0.0:
		var la := minf(1.0, minf((3.5 - loc_t) * 2.5, loc_t * 1.6))
		draw_rect(Rect2(110, 170, 500, 70), Color(0.04, 0.04, 0.08, 0.6 * la))
		draw_rect(Rect2(150, 176, 420, 2), Color(0.95, 0.85, 0.5, la))
		draw_rect(Rect2(150, 232, 420, 2), Color(0.95, 0.85, 0.5, la))
		draw_string(font, Vector2(110, 218), loc, HORIZONTAL_ALIGNMENT_CENTER, 500, 34, Color(1, 0.97, 0.88, la))
	if flash > 0.0:
		draw_rect(Rect2(-2000, -2000, 5000, 5000), Color(flash_col, flash))
	if not busy() and hint_t > 0.0:
		draw_rect(Rect2(20, 92, 680, 56), Color(0, 0, 0, 0.45))
		draw_string(font, Vector2(20, 130), hint, HORIZONTAL_ALIGNMENT_CENTER, 680, 26, Color(1, 1, 1, 0.9))
	if scene_id == "" and menu == "":
		draw_gear()
		draw_controls()
		if Game.res > 0 or Game.bank > 0 or res_pop > 0.0:
			var rc := Color(0.75, 0.88, 1.0).lerp(Color(1, 1, 1), minf(res_pop, 1.0))
			draw_rect(Rect2(20, 26, 250, 52), Color(0, 0, 0, 0.35))
			draw_circle(Vector2(46, 52), 11, rc)
			draw_string(font, Vector2(66, 64), "%d" % Game.res, HORIZONTAL_ALIGNMENT_LEFT, 200, 30, rc)
	if menu != "":
		draw_menu()


func draw_controls() -> void:
	var c := Color(1, 1, 1, 0.22)
	var on := Color(1, 1, 1, 0.45)
	var arm := 44.0
	draw_rect(Rect2(PAD_C - Vector2(arm, PAD_R), Vector2(arm * 2, PAD_R * 2)), c)
	draw_rect(Rect2(PAD_C - Vector2(PAD_R, arm), Vector2(PAD_R, arm * 2)), on if pad_dir == "left" else c)
	draw_rect(Rect2(PAD_C - Vector2(0, arm), Vector2(PAD_R, arm * 2)), on if pad_dir == "right" else c)
	if pad_dir == "up":
		draw_rect(Rect2(PAD_C - Vector2(arm, PAD_R), Vector2(arm * 2, PAD_R)), on)
	elif pad_dir == "down":
		draw_rect(Rect2(PAD_C - Vector2(arm, 0), Vector2(arm * 2, PAD_R)), on)
	for b in [[A_C, "A", "a"], [B_C, "B", "b"]]:
		draw_circle(b[0], AB_R, on if touches.values().has(b[2]) else c)
		draw_string(font, b[0] + Vector2(-AB_R, 14), b[1], HORIZONTAL_ALIGNMENT_CENTER, AB_R * 2, 40, Color(1, 1, 1, 0.7))


func draw_gear() -> void:
	var c := GEAR.get_center()
	draw_rect(GEAR, Color(0, 0, 0, 0.35))
	for i in 8:
		var a := TAU * i / 8.0
		draw_line(c + Vector2.from_angle(a) * 12, c + Vector2.from_angle(a) * 24, Color(1, 1, 1), 8)
	draw_circle(c, 15, Color(1, 1, 1))
	draw_circle(c, 7, Color(0.13, 0.22, 0.14))


func button(r: Rect2, label: String) -> void:
	draw_rect(r, Color(0.2, 0.22, 0.3))
	draw_rect(r, Color(0.6, 0.65, 0.8), false, 3)
	draw_string(font, r.position + Vector2(0, 58), label, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 30, Color(1, 1, 1))


func draw_menu() -> void:
	if menu == "title":
		draw_rect(Rect2(-2000, -2000, 5000, 5000), Color(0.05, 0.05, 0.1))
		draw_string(font, Vector2(0, 520), "8 BLADES", HORIZONTAL_ALIGNMENT_CENTER, 720, 96, Color(0.95, 0.85, 0.5))
		draw_string(font, Vector2(0, 590), "(placeholder title)", HORIZONTAL_ALIGNMENT_CENTER, 720, 24, Color(0.5, 0.5, 0.6))
		var a := 0.5 + 0.5 * sin(clock * 3.0)
		draw_string(font, Vector2(0, 860), "Tap to start", HORIZONTAL_ALIGNMENT_CENTER, 720, 36, Color(1, 1, 1, a))
		return
	draw_rect(Rect2(-2000, -2000, 5000, 5000), Color(0, 0, 0, 0.75))
	var title := "Settings"
	var body := "Audio sync: " + (("%d ms" % sync_ms) if synced else "not set") + "\nProgress saves automatically."
	if menu == "restart":
		title = "Restart the story?"
		body = "Your progress will be erased.\n(Audio sync is kept.)"
	elif menu == "first":
		title = "Welcome to 8 Blades"
		body = "Battles are played to the beat.\nSync the music to your device first?\n(About 30 seconds. You can redo it\nany time from the gear icon.)"
	draw_string(font, Vector2(0, 380), title, HORIZONTAL_ALIGNMENT_CENTER, 720, 44, Color(1, 1, 1))
	var lines := body.split("\n")
	for i in lines.size():
		draw_string(font, Vector2(0, 450 + i * 40), lines[i], HORIZONTAL_ALIGNMENT_CENTER, 720, 28, Color(0.85, 0.85, 0.9))
	if menu == "restart":
		button(BTN_A, "Restart")
		button(BTN_B, "Cancel")
		return
	button(BTN_A, "Sync now" if menu == "first" else "Sync audio")
	button(BTN_B, "Later" if menu == "first" else "Close")
	if menu == "settings":
		button(BTN_C, "Restart story")


func p4(x: float, y: float, w: float, h: float, c: Color, o := Vector2.ZERO) -> void:
	# One "pixel" = 4 screen px.
	draw_rect(Rect2(o + Vector2(x, y) * 4.0, Vector2(w, h) * 4.0), c)


func buildings() -> Dictionary:
	# Joined blocks of house tiles become one big building (drawn from the top-left tile).
	if is_same(bmap, map):
		return bld
	bmap = map
	bld = {}
	for y in map.size():
		for x in map[y].length():
			var ch: String = map[y][x]
			if not ch in ["H", "G", "X"] or bld.has(Vector2i(x, y)):
				continue
			var cells := [Vector2i(x, y)]
			var seen := {Vector2i(x, y): true}
			var i := 0
			while i < cells.size():
				for d in DIRS.values():
					var n: Vector2i = cells[i] + d
					if not seen.has(n) and n.y >= 0 and n.y < map.size() and n.x >= 0 and n.x < map[n.y].length() and map[n.y][n.x] == ch:
						seen[n] = true
						cells.append(n)
				i += 1
			var r := Rect2i(cells[0], Vector2i.ONE)
			for c in cells:
				r = r.expand(c).expand(c + Vector2i.ONE)
			var k: String = {"H": "house", "G": "stilt", "X": "church"}[ch]
			if r.get_area() != cells.size() or (k == "church" and mini(r.size.x, r.size.y) < 4):
				for c in cells:
					seen.erase(c)
				continue   # not a solid block: plain tiles (walls, ruins)
			for c in cells:
				bld[c] = {"r": r, "k": k}
	return bld


func ground_near(r: Rect2i) -> String:
	for c in [r.position + Vector2i(-1, r.size.y - 1), r.position + Vector2i(r.size.x, r.size.y - 1), r.position + Vector2i(0, r.size.y)]:
		if c.y >= 0 and c.y < map.size() and c.x >= 0 and c.x < map[c.y].length():
			var g: String = map[c.y][c.x]
			if g in [".", ",", ";", "m", "_"]:
				return g
	return "."


func draw_building(b: Dictionary) -> void:
	var r: Rect2i = b.r
	var o := Vector2(r.position) * TS
	var w := r.size.x * 16
	var h := r.size.y * 16
	for yy in r.size.y:
		for xx in r.size.x:
			draw_tile(ground_near(r), r.position.x + xx, r.position.y + yy)
	var dark := Color(0.12, 0.1, 0.1, 0.35)
	match b.k:
		"house", "stilt":
			var base := h if b.k == "house" else h - 5
			var eave := int(base * 0.35)
			var wall := Color(0.86, 0.8, 0.66) if b.k == "house" else Color(0.5, 0.34, 0.2)
			var beam := Color(0.36, 0.24, 0.15)
			p4(1, base - 1, w - 2, 2, dark, o)                       # shadow
			p4(2, eave, w - 4, base - eave, wall, o)                  # walls
			p4(2, eave, 2, base - eave, beam, o)
			p4(w - 4, eave, 2, base - eave, beam, o)
			p4(2, eave + int((base - eave) * 0.45), w - 4, 1, beam, o)
			var cx: int = w / 2
			p4(cx - 4, base - 12, 8, 12, beam, o)                     # door
			p4(cx - 3, base - 11, 6, 11, Color(0.45, 0.28, 0.16), o)
			p4(cx + 1, base - 6, 1, 1, Color(0.9, 0.75, 0.3), o)
			var nwin := maxi((w - 16) / 14, 1)
			for i in nwin:
				for side in [-1, 1]:
					var wx: int = cx + side * (9 + i * 14) - (5 if side < 0 else 0)
					if wx < 5 or wx + 5 > w - 5:
						continue
					p4(wx - 1, base - 15, 7, 7, beam, o)
					p4(wx, base - 14, 5, 5, Color(1.0, 0.82, 0.4) if (x_hash(r) + i) % 3 else Color(0.3, 0.3, 0.38), o)
			# Thatch roof rising above the footprint, row by row.
			var top := -14
			var roof := Color(0.72, 0.56, 0.28) if b.k == "house" else Color(0.55, 0.38, 0.18)
			var rows := eave - top + 3
			for j in rows:
				var inset := int(float(rows - j) / rows * w * 0.22)
				var c := roof.darkened(0.12) if (j / 3) % 2 else roof
				p4(inset - 2, top + j, w + 4 - inset * 2, 1, c, o)
			p4(-2, eave + 2, w + 4, 2, roof.darkened(0.3), o)       # eave edge
			p4(w - 12, top - 6, 5, 9, Color(0.45, 0.42, 0.42), o)    # chimney
			if b.k == "stilt":
				for px in [3, w - 5, cx - 1]:
					p4(px, base, 2, h - base, beam, o)
		"church":
			var stone := Color(0.6, 0.58, 0.56)
			var eave := 30
			p4(1, h - 1, w - 2, 2, dark, o)
			p4(2, eave, w - 4, h - eave, stone, o)
			for j in range(eave + 6, h, 8):
				p4(2, j, w - 4, 1, stone.darkened(0.2), o)
			var rows := eave + 22
			for j in rows:
				var inset := int(float(rows - j) / rows * w * 0.3)
				p4(inset - 2, j - 22, w + 4 - inset * 2, 1, Color(0.3, 0.32, 0.4).darkened(0.1 if (j / 4) % 2 else 0.0), o)
			# Bell tower with a cross.
			var tx := 4
			p4(tx, -40, 22, eave + 40, stone.darkened(0.08), o)
			for j in 24:
				p4(tx + 10 - j * 0.5, -64 + j, j + 2, 1, Color(0.26, 0.28, 0.36), o)
			p4(tx + 10, -76, 2, 14, Color(0.85, 0.75, 0.4), o)
			p4(tx + 6, -72, 10, 2, Color(0.85, 0.75, 0.4), o)
			p4(tx + 7, -28, 8, 10, Color(0.15, 0.13, 0.15), o)
			# Arched door and a stained-glass window.
			var cx: int = w / 2 + 6
			p4(cx - 7, h - 20, 14, 20, Color(0.3, 0.2, 0.14), o)
			p4(cx - 5, h - 23, 10, 3, Color(0.3, 0.2, 0.14), o)
			p4(cx - 1, h - 20, 1, 20, Color(0.18, 0.12, 0.1), o)
			for i in 2:
				var wx: int = cx - 22 + i * 38
				p4(wx, eave + 12, 8, 16, Color(0.2, 0.2, 0.25), o)
				p4(wx + 1, eave + 13, 3, 7, Color(0.75, 0.3, 0.3), o)
				p4(wx + 4, eave + 13, 3, 7, Color(0.3, 0.45, 0.8), o)
				p4(wx + 1, eave + 20, 6, 7, Color(0.9, 0.75, 0.35), o)


func x_hash(r: Rect2i) -> int:
	return r.position.x * 7 + r.position.y * 3


func draw_tile(ch: String, x: int, y: int) -> void:
	var o := Vector2(x, y) * TS
	if ch in ["H", "G", "X"]:
		var bl := buildings()
		var b = bl.get(Vector2i(x, y))
		if b != null:
			if Vector2i(x, y) == b.r.position:
				draw_building(b)
			return
	var grass := Color(0.36, 0.62, 0.3)
	var h := (x * 7 + y * 13) % 5
	match ch:
		",":
			p4(0, 0, 16, 16, Color(0.78, 0.66, 0.45), o)
			p4(3 + h, 5, 1, 1, Color(0.66, 0.54, 0.36), o)
			p4(10, 11 - h, 1, 1, Color(0.66, 0.54, 0.36), o)
		"~":
			p4(0, 0, 16, 16, Color(0.25, 0.45, 0.8), o)
			var s := int(clock * 4.0 + x * 3 + y) % 12
			p4(s, 4 + h, 4, 1, Color(0.55, 0.72, 0.95), o)
		"#":
			p4(0, 0, 16, 16, Color(0.15, 0.32, 0.18), o)
			p4(2, 2, 6, 6, Color(0.2, 0.42, 0.22), o)
			p4(9, 8, 5, 5, Color(0.2, 0.42, 0.22), o)
		"T":
			p4(0, 0, 16, 16, grass, o)
			p4(7, 11, 2, 4, Color(0.45, 0.3, 0.18), o)
			p4(3, 2, 10, 9, Color(0.18, 0.4, 0.2), o)
			p4(4, 3, 4, 3, Color(0.28, 0.55, 0.28), o)
		"H":
			p4(0, 0, 16, 16, Color(0.55, 0.3, 0.22), o)
			p4(0, 0, 16, 2, Color(0.4, 0.2, 0.15), o)
			p4(6, 9, 4, 7, Color(0.3, 0.18, 0.12), o)
		"w":   # flooded rice paddy
			p4(0, 0, 16, 16, Color(0.22, 0.36, 0.42), o)
			for i in 3:
				p4(2 + i * 5, 3 + (i + h) % 3 * 4, 1, 3, Color(0.4, 0.62, 0.3), o)
			p4((int(clock * 3.0) + x * 5) % 14, 13, 2, 1, Color(0.5, 0.62, 0.7), o)
		"=":   # terrace wall
			p4(0, 0, 16, 16, Color(0.42, 0.3, 0.2), o)
			p4(0, 0, 16, 3, Color(0.35, 0.55, 0.28), o)
			p4(h * 3, 8, 4, 1, Color(0.32, 0.22, 0.14), o)
		"S":   # stone stairs
			p4(0, 0, 16, 16, Color(0.5, 0.5, 0.52), o)
			for i in 4:
				p4(0, i * 4 + 3, 16, 1, Color(0.35, 0.35, 0.38), o)
		"X":   # temple stone
			p4(0, 0, 16, 16, Color(0.32, 0.31, 0.34), o)
			p4(0, 7, 16, 1, Color(0.2, 0.2, 0.22), o)
			p4(5 + h, 0, 1, 7, Color(0.2, 0.2, 0.22), o)
			p4(11 - h, 8, 1, 8, Color(0.2, 0.2, 0.22), o)
		"B":   # banyan
			p4(0, 0, 16, 16, grass, o)
			p4(1, 0, 14, 11, Color(0.12, 0.3, 0.16), o)
			for i in 4:
				p4(2 + i * 4, 9, 1, 7, Color(0.38, 0.27, 0.18), o)
		"G":   # house on stilts
			p4(0, 0, 16, 16, grass, o)
			p4(0, 1, 16, 5, Color(0.55, 0.42, 0.22), o)
			p4(1, 6, 14, 6, Color(0.45, 0.3, 0.18), o)
			p4(2, 12, 1, 4, Color(0.3, 0.2, 0.12), o)
			p4(13, 12, 1, 4, Color(0.3, 0.2, 0.12), o)
			p4(7, 8, 3, 4, Color(0.95, 0.75, 0.35), o)
		"F":   # fence
			p4(0, 0, 16, 16, grass, o)
			p4(0, 6, 16, 2, Color(0.55, 0.4, 0.25), o)
			p4(0, 11, 16, 2, Color(0.55, 0.4, 0.25), o)
			p4(2, 4, 2, 11, Color(0.45, 0.32, 0.2), o)
			p4(11, 4, 2, 11, Color(0.45, 0.32, 0.2), o)
		"C":   # crops
			p4(0, 0, 16, 16, Color(0.45, 0.32, 0.2), o)
			for i in 3:
				p4(1, 2 + i * 5, 14, 2, Color(0.3, 0.55, 0.25), o)
		"O":   # rock, on whatever ground is beside it
			var nb: String = map[y][x - 1] if x > 0 else "."
			if nb == "O" and x < map[y].length() - 1:
				nb = map[y][x + 1]
			if nb in ["m", ";", "_", ","]:
				draw_tile(nb, x, y)
			else:
				p4(0, 0, 16, 16, grass, o)
			p4(2, 5, 12, 9, Color(0.48, 0.48, 0.5), o)
			p4(4, 4, 7, 3, Color(0.6, 0.6, 0.62), o)
		"L":   # fallen log
			p4(0, 0, 16, 16, grass, o)
			p4(0, 6, 16, 6, Color(0.42, 0.28, 0.16), o)
			p4(0, 6, 16, 1, Color(0.55, 0.38, 0.22), o)
		"A":   # anvil
			p4(0, 0, 16, 16, grass, o)
			p4(5, 9, 6, 6, Color(0.3, 0.3, 0.34), o)
			p4(2, 5, 12, 4, Color(0.45, 0.46, 0.52), o)
			p4(2, 5, 12, 1, Color(0.7, 0.72, 0.78), o)
		"Q":   # forge
			p4(0, 0, 16, 16, grass, o)
			p4(1, 3, 14, 12, Color(0.4, 0.3, 0.28), o)
			p4(3, 6, 10, 6, Color(0.15, 0.08, 0.06), o)
			var fl := int(clock * 8.0) % 3
			p4(4 + fl, 8, 6, 4, Color(1.0, 0.45, 0.1), o)
			p4(6, 9 - fl % 2, 3, 3, Color(1.0, 0.85, 0.3), o)
		"v":   # vision void
			p4(0, 0, 16, 16, Color(0.08, 0.05, 0.12), o)
			if (x * 5 + y * 3) % 7 == 0:
				p4((x * 3) % 14, (y * 5) % 14, 1, 1, Color(0.75, 0.6, 1.0, 0.5 + 0.5 * sin(clock * 3.0 + x)), o)
		"K":   # stump
			p4(0, 0, 16, 16, grass, o)
			p4(4, 6, 8, 8, Color(0.42, 0.28, 0.16), o)
			p4(4, 6, 8, 2, Color(0.75, 0.6, 0.4), o)
		"d":   # crypt flagstones
			p4(0, 0, 16, 16, Color(0.2, 0.19, 0.22), o)
			p4(0, 7, 16, 1, Color(0.14, 0.13, 0.16), o)
			p4(7 if (x + y) % 2 == 0 else 3, 0, 1, 7, Color(0.14, 0.13, 0.16), o)
			p4(11 if (x + y) % 2 == 0 else 13, 8, 1, 8, Color(0.14, 0.13, 0.16), o)
			if h == 3:
				p4(4, 10, 2, 1, Color(0.3, 0.28, 0.3), o)
		"D":   # crypt wall
			p4(0, 0, 16, 16, Color(0.09, 0.08, 0.11), o)
			if y + 1 < map.size() and map[y + 1][x] != "D":
				p4(0, 6, 16, 10, Color(0.26, 0.24, 0.28), o)
				p4(0, 10, 16, 1, Color(0.18, 0.16, 0.2), o)
				p4(5 + h, 6, 1, 4, Color(0.18, 0.16, 0.2), o)
				if (x * 5 + y) % 7 == 0:   # wall torch
					p4(7, 6, 2, 4, Color(0.4, 0.25, 0.1), o)
					p4(6, 3 + sin(clock * 9.0 + x) * 0.6, 4, 3, Color(1, 0.6, 0.15), o)
		"Z":   # stone coffin
			p4(0, 0, 16, 16, Color(0.2, 0.19, 0.22), o)
			p4(3, 1, 10, 14, Color(0.36, 0.35, 0.38), o)
			p4(4, 2, 8, 12, Color(0.44, 0.43, 0.46), o)
			p4(7, 4, 2, 7, Color(0.3, 0.29, 0.32), o)
			p4(5, 6, 6, 2, Color(0.3, 0.29, 0.32), o)
		"+":   # gravestone
			p4(0, 0, 16, 16, Color(0.2, 0.3, 0.22), o)
			p4(4, 3, 8, 11, Color(0.5, 0.5, 0.54), o)
			p4(5, 2, 6, 1, Color(0.5, 0.5, 0.54), o)
			p4(7, 5, 2, 5, Color(0.36, 0.36, 0.4), o)
			p4(5, 6, 6, 1, Color(0.36, 0.36, 0.4), o)
		";":   # churchyard grass
			p4(0, 0, 16, 16, Color(0.2, 0.3, 0.22), o)
			if h == 2:
				p4(6, 9, 1, 2, Color(0.15, 0.22, 0.16), o)
		"m":   # moor heather
			p4(0, 0, 16, 16, Color(0.42, 0.45, 0.3), o)
			if h % 2 == 0:
				p4(3 + h, 4, 2, 2, Color(0.55, 0.35, 0.5), o)
				p4(11 - h, 11, 2, 1, Color(0.55, 0.35, 0.5), o)
		"^":   # cliff rock
			p4(0, 0, 16, 16, Color(0.36, 0.34, 0.33), o)
			p4(2 + h, 3, 6, 4, Color(0.45, 0.43, 0.41), o)
			p4(9, 9 - h, 5, 5, Color(0.28, 0.26, 0.26), o)
		"Y":   # palisade stakes
			p4(0, 0, 16, 16, grass, o)
			for i in 4:
				p4(i * 4, 1, 3, 15, Color(0.5, 0.36, 0.2), o)
				p4(i * 4 + 1, 0, 1, 1, Color(0.5, 0.36, 0.2), o)
		"s":   # shallows
			p4(0, 0, 16, 16, Color(0.4, 0.58, 0.72), o)
			p4(int(clock * 2.0 + x * 5) % 14, 6 + h, 3, 1, Color(0.7, 0.82, 0.9), o)
		"_":   # pebble shore
			p4(0, 0, 16, 16, Color(0.6, 0.58, 0.52), o)
			p4(3 + h, 4, 2, 2, Color(0.48, 0.46, 0.42), o)
			p4(11 - h, 10, 2, 2, Color(0.7, 0.68, 0.62), o)
		"r":   # red carpet on flagstones
			p4(0, 0, 16, 16, Color(0.55, 0.1, 0.12), o)
			p4(0, 0, 2, 16, Color(0.8, 0.65, 0.25), o)
			p4(14, 0, 2, 16, Color(0.8, 0.65, 0.25), o)
		"t":   # the throne
			p4(0, 0, 16, 16, Color(0.2, 0.19, 0.22), o)
			p4(3, 0, 10, 14, Color(0.75, 0.6, 0.2), o)
			p4(5, 2, 6, 7, Color(0.55, 0.1, 0.12), o)
			p4(2, 9, 12, 5, Color(0.65, 0.5, 0.15), o)
		"p":   # pier planks
			p4(0, 0, 16, 16, Color(0.48, 0.34, 0.2), o)
			for i in 4:
				p4(0, i * 4 + 3, 16, 1, Color(0.32, 0.22, 0.12), o)
		"R":   # reeds in water
			p4(0, 0, 16, 16, Color(0.25, 0.45, 0.8), o)
			for i in 4:
				p4(2 + i * 4, 3 + (i % 2) * 3, 1, 10, Color(0.45, 0.6, 0.3), o)
		_:
			p4(0, 0, 16, 16, grass, o)
			if h == 1 or h == 3:
				p4(4 + h, 6, 1, 2, Color(0.3, 0.52, 0.25), o)
				p4(11 - h, 12, 1, 2, Color(0.3, 0.52, 0.25), o)


func apos(a: Dictionary) -> Vector2:
	return Vector2(a.from).lerp(Vector2(a.tile), a.mv) * TS


func sheet(id: String) -> Texture2D:
	if not tex_cache.has(id):
		var p := "res://art/world/%s.png" % id
		tex_cache[id] = load(p) if ResourceLoader.exists(p) else null
	return tex_cache[id]


func draw_actor(a: Dictionary) -> void:
	var o := apos(a) + Vector2(DIRS[a.dir]) * sin(a.swing * PI) * 14.0
	var walking: bool = a.mv < 1.0
	var frame := 0
	if walking:
		frame = 1 + (a.steps % 2)   # alternate feet each step
	p4(3, 13, 10, 3, Color(0, 0, 0, 0.25), o)   # shadow
	var tex := sheet(a.id)
	if tex:
		var fw := tex.get_width() / 3.0
		var fh := tex.get_height() / 4.0
		var src := Rect2(frame * fw, ROW[a.dir] * fh, fw, fh)
		draw_texture_rect_region(tex, Rect2(o + Vector2(TS / 2.0 - fw * 2.0, TS - fh * 4.0), Vector2(fw, fh) * 4.0), src)
		draw_bundle(a, o + Vector2(0, -32))
		draw_item(a, o + Vector2(0, -32))
		return
	# Placeholder 16x24 figure, standing on its tile.
	var b := o + Vector2(0, -32 - (4 if walking and a.mv < 0.5 else 0))
	var col: Color = a.col
	if a.kind == "sword":   # blade lying flat
		p4(2, 10, 10, 2, col, o)
		p4(12, 8, 1, 6, Color(0.6, 0.1, 0.15), o)
		p4(13, 10, 2, 2, Color(0.4, 0.25, 0.15), o)
		return
	if a.kind == "gem":
		p4(6, 9, 4, 4, col, o)
		p4(7, 9, 2, 1, col.lightened(0.5), o)
		return
	if a.kind == "fire":   # campfire: stone ring
		for i in 6:
			var ang := i * TAU / 6.0
			p4(7 + cos(ang) * 6.0, 10 + sin(ang) * 3.5, 3, 2, Color(0.5, 0.5, 0.52), o)
		var fl := int(clock * 8.0 + a.tile.x) % 3
		p4(6, 6 - fl, 4, 5 + fl, Color(1.0, 0.45, 0.1), o)
		p4(7, 8 - fl % 2, 2, 3, Color(1.0, 0.85, 0.3), o)
		return
	if a.kind == "hat":   # a pointed hat, peeking out
		p4(4, 11, 9, 2, col, o)
		p4(6, 7, 5, 4, col, o)
		p4(8, 3, 2, 4, col, o)
		p4(10, 2, 2, 2, col, o)
		return
	if a.kind == "scabbard":
		p4(3, 10, 11, 2, col, o)
		p4(3, 9, 2, 4, col.darkened(0.3), o)
		return
	if a.kind == "dog":   # Black Shuck: a huge black hound
		var hb := o + Vector2(0, -8)
		p4(1, 6, 14, 7, col, hb)
		p4(1, 13, 2, 4, col, hb); p4(12, 13, 2, 4, col, hb)
		var hx := 12 if a.dir != "left" else -1
		p4(hx, 2, 5, 6, col, hb)
		p4(hx + (3 if a.dir != "left" else 1), 4, 1, 1, Color(1, 0.3, 0.1), hb)
		return
	if a.kind == "giant":   # Gogmagog: three tiles wide, standing over his tile
		var gb := o + Vector2(-TS, -TS * 3.5)
		var k := Color(0.95, 0.78, 0.62).darkened(0.35)
		var dk := col.darkened(0.3)
		p4(8, 24, 32, 30, col, gb)               # body
		p4(2, 26, 6, 24, dk, gb); p4(40, 26, 6, 24, dk, gb)   # arms
		p4(12, 54, 9, 18, dk, gb); p4(27, 54, 9, 18, dk, gb)  # legs
		p4(14, 4, 20, 20, k, gb)                 # head
		p4(14, 2, 20, 6, col.darkened(0.5), gb)  # hair
		var ey := Color(1, 0.25, 0.1)
		var blind := Color(0.25, 0.05, 0.05)
		p4(18, 12, 4, 4, blind if Game.flags.get("gog_eye1", false) else ey, gb)
		p4(26, 12, 4, 4, blind if Game.flags.get("gog_eye2", false) else ey, gb)
		p4(42, 10, 6, 44, Color(0.35, 0.24, 0.14), gb)   # club
		return
	if a.kind == "boat":   # a small sailing boat, three tiles long
		var bb := o + Vector2(-TS, -TS * 2)
		p4(4, 40, 40, 10, col, bb)
		p4(8, 50, 32, 4, col.darkened(0.3), bb)
		p4(23, 6, 2, 34, Color(0.35, 0.24, 0.14), bb)
		p4(10, 8, 13, 28, Color(0.9, 0.88, 0.8), bb)
		return
	if a.kind == "prop":
		p4(3, 9, 10, 6, col, o)
		p4(3, 9, 10, 2, col.lightened(0.25), o)
		return
	var skin := Color(0.95, 0.78, 0.62)
	var ink := Color(0.1, 0.08, 0.12)
	# Ten-year-old Arthur (prologue): shorter body and legs, same head, feet on the same spot.
	var kid: bool = a.cid == "arthur" and Game.flags.get("young", false)
	var bh := 5 if kid else 9
	var lh := 3 if kid else 4
	if kid:
		b.y += 20
	p4(4, 10, 8, bh, col, b)                   # body
	p4(4, 10 + bh, 3, lh - (1 if frame == 1 else 0), ink, b)   # legs
	p4(9, 10 + bh, 3, lh - (1 if frame == 2 else 0), ink, b)
	p4(4, 2, 8, 8, skin, b)                    # head
	p4(4, 1, 8, 3, col.darkened(0.3), b)       # hair
	match a.dir:
		"down":
			p4(5, 6, 1, 2, ink, b); p4(10, 6, 1, 2, ink, b)
		"left":
			p4(4, 6, 1, 2, ink, b); p4(9, 3, 3, 6, col.darkened(0.3), b)
		"right":
			p4(11, 6, 1, 2, ink, b); p4(4, 3, 3, 6, col.darkened(0.3), b)
		"up":
			p4(4, 3, 8, 6, col.darkened(0.3), b)
	draw_bundle(a, b)
	draw_item(a, b)


func draw_bundle(a: Dictionary, b: Vector2) -> void:
	# Swaddled baby held at the chest (hidden behind the body when facing up).
	if not a.carry or a.dir == "up":
		return
	var x := 5 if a.dir == "down" else (2 if a.dir == "left" else 8)
	p4(x, 11, 6, 5, Color(0.93, 0.9, 0.8), b)
	p4(x + 1, 11, 3, 3, Color(0.95, 0.78, 0.62), b)


func draw_item(a: Dictionary, b: Vector2) -> void:
	# Held item: "blade" (Clarent, at the hip) or "trinket" (in hand).
	if a.item == "blade":
		var x: int = {"down": 12, "up": 3, "left": 7, "right": 8}[a.dir]
		p4(x, 13, 1, 9, Color(0.82, 0.84, 0.9), b)
		p4(x - 1, 12, 3, 1, Color(0.6, 0.1, 0.15), b)
		p4(x, 10, 1, 2, Color(0.4, 0.25, 0.15), b)
	elif a.item == "trinket" and a.dir != "up":
		var x2 := 11 if a.dir != "left" else 2
		p4(x2, 15, 3, 3, Color(0.85, 0.69, 0.29), b)


func draw_smoke(o: Vector2) -> void:
	# Distant fires beyond the edge of the map: glow on the horizon, smoke columns
	# rising and blown back across the sky so they read from on screen.
	for g in 4:
		draw_circle(o + Vector2(0, 10), 150.0 - g * 30.0, Color(1.0, 0.4, 0.1, 0.07 + g * 0.03))
	for src in 3:
		var s0 := o + Vector2(src * 50.0, src * 70.0 - 60.0)
		for i in 16:
			var k := fmod(clock * (0.07 + src * 0.015) + i / 16.0, 1.0)
			var p := s0 + Vector2(-k * 560.0, -k * 260.0 - k * k * 120.0 + sin(clock * 0.7 + i * 1.9) * 18.0 * k)
			var r := 24.0 + k * 80.0
			var c := lerpf(0.13, 0.3, k)
			draw_circle(p, r, Color(c, c * 0.95, c * 0.92, 0.3 * (1.0 - k) * minf(1.0, k * 8.0)))


func draw_pocket(base: Transform2D) -> void:
	# Buildings spin, shrink and pour into the caster's pocket, nearest first.
	var k := pocket_t / pocket_dur
	var a: Dictionary = actors[pocket_id]
	var tgt := apos(a) + Vector2(TS / 2.0 + 14, 40)
	for y in map.size():
		for x in map[y].length():
			if not pocket_set.contains(map[y][x]):
				continue
			var c := Vector2(x + 0.5, y + 0.5) * TS
			var d := clampf(c.distance_to(tgt) / 600.0, 0.0, 1.0)
			var ki := clampf((k - 0.1 - d * 0.35) / 0.5, 0.0, 1.0)
			if ki >= 1.0:
				continue
			var e := ki * ki
			var tr := Transform2D(0.0, c.lerp(tgt, e)) * Transform2D(e * 7.0, Vector2.ZERO) \
				* Transform2D(0.0, Vector2(1.0 - e, 1.0 - e), 0.0, Vector2.ZERO) * Transform2D(0.0, -c)
			draw_set_transform_matrix(base * tr)
			draw_tile(map[y][x], x, y)
	draw_set_transform_matrix(base)
	var sz := minf(k / 0.1, 1.0) * (1.0 - smoothstep(0.9, 1.0, k))
	for i in 3:
		var a0 := clock * (6.0 - i * 2.0) + i * 2.0
		draw_arc(tgt, (10.0 + i * 9.0) * sz, a0, a0 + 4.0, 20, Color(0.75, 0.6, 1.0, 0.9 - i * 0.25), 4.0)
	draw_circle(tgt, 6.0 * sz, Color(1, 0.95, 1))


func draw_portal(a: Dictionary) -> void:
	# Swirling rift above the holder; the bundle floats up into it and vanishes.
	var k := portal_t / portal_dur
	var c := apos(a) + Vector2(TS / 2.0, -70)
	var size := minf(k / 0.25, 1.0) * (1.0 - smoothstep(0.8, 1.0, k))
	for i in 4:
		var rr := (20.0 + i * 12.0) * size
		var a0 := clock * (5.0 - i) + i
		draw_arc(c, rr, a0, a0 + 4.2, 24, Color(0.62, 0.94, 1.0, 0.9 - i * 0.18), 5.0)
	draw_circle(c, 14.0 * size, Color(0.9, 1.0, 1.0, 0.9))
	var m := clampf((k - 0.35) / 0.4, 0.0, 1.0)
	if k >= 0.35 and m < 1.0:
		var chest := apos(a) + Vector2(TS / 2.0, 20)
		var bp := chest.lerp(c, m)
		var sc := 1.0 - m * 0.8
		draw_rect(Rect2(bp - Vector2(12, 10) * sc, Vector2(24, 20) * sc), Color(0.93, 0.9, 0.8))
		draw_rect(Rect2(bp - Vector2(8, 8) * sc, Vector2(12, 12) * sc), Color(0.95, 0.78, 0.62))


func wob(y: float) -> float:
	return sin(clock * 3.0 + y * 0.8) * warp * 26.0


# ---------- sound (procedural, no files) ----------

func setup_audio() -> void:
	for i in 5:
		var pl := AudioStreamPlayer.new()
		add_child(pl)
		sfx_pl.append(pl)
	amb_pl = AudioStreamPlayer.new()
	amb_pl.volume_db = -10.0
	add_child(amb_pl)
	if not SFX.is_empty():
		return
	var lens := {"boom": 1.8, "zap": 0.7, "crack": 0.9, "thud": 0.35, "pop": 0.09, "query": 0.18, "dots": 0.3,
		"blip": 0.05, "step": 0.05, "whoosh": 0.25, "clang": 0.6, "chime": 1.4, "hum": 1.6}
	for id in lens:
		SFX[id] = synth(id, lens[id], false)
	for id in ["rain", "water", "wind", "void"]:
		SFX[id] = synth(id, 4.0 if id in ["water", "wind"] else 2.0, true)


func synth(id: String, dur: float, loop: bool) -> AudioStreamWAV:
	var rate := 22050
	var n := int(dur * rate)
	var data_ := PackedByteArray()
	data_.resize(n * 2)
	var st := [0.0, 0.0, 0.0, 0.0]
	for i in n:
		var v := clampf(sample(id, float(i) / rate, float(i) / n, st), -1.0, 1.0)
		data_.encode_s16(i * 2, int(v * 32000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data_
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = n
	return w


func sample(id: String, t: float, k: float, st: Array) -> float:
	var n := randf_range(-1.0, 1.0)
	match id:
		"boom":
			st[0] += (n - st[0]) * 0.08
			return st[0] * 4.0 * exp(-k * 4.0) + sin(TAU * 45.0 * t * (1.0 - k * 0.4)) * exp(-k * 3.0) * 0.7
		"zap":
			return sin(TAU * (500.0 * t + 900.0 * t * t)) * (0.6 + 0.4 * sin(TAU * 18.0 * t)) * pow(1.0 - k, 2.0) * 0.4 + n * 0.06 * (1.0 - k)
		"crack":
			st[0] = n if randf() < 0.015 else st[0] * 0.996
			return (st[0] * 0.8 + (sin(TAU * 2200.0 * t) + sin(TAU * 3100.0 * t)) * 0.15) * pow(1.0 - k, 2.0)
		"thud":
			st[0] += (n - st[0]) * 0.1
			return (st[0] * 2.5 + sin(TAU * 70.0 * t)) * pow(1.0 - k, 3.0) * 0.8
		"pop":
			return sin(TAU * lerpf(700.0, 1300.0, k) * t) * (1.0 - k) * 0.35
		"query":
			return sin(TAU * (500.0 if k < 0.5 else 750.0) * t) * (1.0 - fmod(k * 2.0, 1.0)) * 0.3
		"dots":
			return sin(TAU * 260.0 * t) * sin(k * PI) * 0.25
		"blip":
			return signf(sin(TAU * 440.0 * t)) * (1.0 - k) * 0.1
		"step":
			st[0] += (n - st[0]) * 0.3
			return st[0] * (1.0 - k) * 0.6
		"whoosh":
			st[0] += (n - st[0]) * 0.25
			st[1] += (st[0] - st[1]) * 0.25
			return (st[0] - st[1]) * sin(k * PI) * 2.5
		"clang":
			return (sin(TAU * 1250.0 * t) + sin(TAU * 1870.0 * t) * 0.6 + sin(TAU * 2630.0 * t) * 0.4) * pow(1.0 - k, 3.0) * 0.35 + n * 0.3 * pow(1.0 - k, 12.0)
		"chime":
			return (sin(TAU * 880.0 * t) + sin(TAU * 1320.0 * t) * 0.5 + sin(TAU * 1760.0 * t) * 0.25) * exp(-k * 4.0) * 0.3
		"hum", "void":
			var e := sin(k * PI) if id == "hum" else 1.0
			return (sin(TAU * 110.0 * t) + sin(TAU * 113.0 * t) + sin(TAU * 55.0 * t) * 0.8) * 0.18 * e * (0.8 + 0.2 * sin(TAU * 0.5 * t))
		"rain":
			st[0] += (n - st[0]) * 0.5
			st[1] += ((n - st[0]) - st[1]) * 0.4
			return st[1] * 0.12
		"water":
			# Low wash plus bright lapping splashes, three per loop.
			st[0] += (n - st[0]) * 0.03
			st[1] += (n - st[1]) * 0.35
			var lap := pow(maxf(0.0, sin(TAU * 3.0 * k)), 6.0)
			return st[0] * 2.4 + (n - st[1]) * 0.35 * lap
		"wind":
			# Whistling resonance that sweeps in pitch, in two gusts per loop.
			var f := 420.0 + 180.0 * sin(TAU * k) + 70.0 * sin(TAU * 3.0 * k)
			var r := 0.996
			var y: float = 2.0 * r * cos(TAU * f / 22050.0) * st[2] - r * r * st[3] + (1.0 - r) * n
			st[3] = st[2]
			st[2] = y
			st[0] += (n - st[0]) * 0.01
			var gust := 0.5 + 0.5 * sin(TAU * 2.0 * k - 1.0)
			return y * 1.2 * (0.25 + 0.75 * gust) + st[0] * 0.55 * gust
	return 0.0


func play(id: String, db := 0.0) -> void:
	if not SFX.has(id):
		return
	var pl: AudioStreamPlayer = sfx_pl[0]
	for p_ in sfx_pl:
		if not p_.playing:
			pl = p_
			break
	pl.stream = SFX[id]
	pl.volume_db = db
	pl.play()


func set_amb(id: String) -> void:
	if id == amb_id:
		return
	amb_id = id
	amb_pl.stop()
	if SFX.has(id):
		amb_pl.stream = SFX[id]
		amb_pl.play()


# ---------- memory vignettes (placeholder animation) ----------
var mem_a := 1.0

func mc(c: Color, a := 1.0) -> Color:
	return Color(c.r, c.g, c.b, c.a * a * mem_a)


func mpoly(pts: Array, c: Color) -> void:
	draw_colored_polygon(PackedVector2Array(pts), mc(c))


func mfig(p: Vector2, s: float, c: Color, ph := 0.0, hood := false) -> void:
	# A plain silhouette: head, body, legs that stride with ph.
	draw_circle(p + Vector2(0, -150) * s, 22 * s, mc(c))
	if hood:
		mpoly([p + Vector2(-30, -140) * s, p + Vector2(0, -190) * s, p + Vector2(30, -140) * s], c)
	mpoly([p + Vector2(-26, -126) * s, p + Vector2(26, -126) * s, p + Vector2(34, -40) * s, p + Vector2(-34, -40) * s], c)
	draw_line(p + Vector2(-12, -44) * s, p + Vector2(-12 + sin(ph) * 22, 0) * s, mc(c), 14 * s)
	draw_line(p + Vector2(12, -44) * s, p + Vector2(12 - sin(ph) * 22, 0) * s, mc(c), 14 * s)


func draw_memory() -> void:
	var t := mem_t
	mem_a = minf(t / 0.3, 1.0)
	if mem_dur > 0.0:
		mem_a = minf(mem_a, (mem_dur - t) / 0.3)
	mem_a = clampf(mem_a, 0.0, 1.0) * (0.93 + 0.07 * sin(clock * 37.0))   # old-film flicker
	var o := origin()
	var C := Vector2(360, 640)
	draw_rect(Rect2(-2000, -2000, 5000, 5000), mc(Color(0.03, 0.02, 0.03)))
	match mem:
		"temple", "flight":   # a hillside temple on fire (and someone fleeing it)
			for i in 12:
				draw_rect(Rect2(0, 260 + i * 50, 720, 50), mc(Color(0.04, 0.02, 0.05).lerp(Color(0.55, 0.16, 0.05), i / 11.0)))
			var hy := 780.0 if mem == "temple" else 700.0
			var ts := 1.0 if mem == "temple" else 0.5
			mpoly([Vector2(0, 1020), Vector2(0, hy + 140), Vector2(220, hy + 40), Vector2(360, hy), Vector2(500, hy + 40), Vector2(720, hy + 140), Vector2(720, 1020)], Color(0.06, 0.04, 0.05))
			for i in 4:
				var w := (260.0 - i * 55.0) * ts
				draw_rect(Rect2(360 - w / 2, hy - (i + 1) * 40 * ts, w, 40 * ts), mc(Color(0.02, 0.01, 0.02)))
			mpoly([Vector2(360 - 40 * ts, hy - 160 * ts), Vector2(360, hy - 230 * ts), Vector2(360 + 40 * ts, hy - 160 * ts) ], Color(0.02, 0.01, 0.02))
			draw_circle(Vector2(360, hy - 100 * ts), 180 * ts * (1.0 + 0.06 * sin(t * 9.0)), mc(Color(1, 0.4, 0.1, 0.12)))
			for i in 46:
				var k := fmod(t * 0.9 + i * 0.137, 1.0)
				var fx := 360 + sin(i * 12.9) * 130 * ts + sin(t * 3 + i) * 12 * ts
				var fy := hy - k * 330 * ts
				draw_circle(Vector2(fx, fy), (14 - k * 11) * ts, mc(Color(1, 0.75, 0.2).lerp(Color(0.9, 0.1, 0.05), k), 1.0 - k))
			if mem == "flight":
				for i in 60:   # rain
					var rx := fmod(i * 97.0 + t * 260.0, 760.0) - 20
					var ry := 260 + fmod(i * 53.0 + t * 900.0, 760.0)
					draw_line(Vector2(rx, ry), Vector2(rx - 8, ry + 26), mc(Color(0.6, 0.65, 0.8, 0.35)), 2)
				var px := 120.0 + fmod(t * 70.0, 520.0)
				mfig(Vector2(px, 960), 0.9, Color(0, 0, 0), t * 11.0)
				draw_circle(Vector2(px + 26, 870), 20, mc(Color(0.85, 0.8, 0.7)))   # the bundle
		"scale":   # a great scale, tipping
			var ang := sin(t * 1.7) * 0.08 + minf(t * 0.35, 1.0) * 0.42
			draw_circle(C, 300, mc(Color(0.9, 0.75, 0.3, 0.06)))
			draw_rect(Rect2(350, 470, 20, 420), mc(Color(0.75, 0.6, 0.25)))
			mpoly([Vector2(270, 900), Vector2(450, 900), Vector2(400, 870), Vector2(320, 870)], Color(0.75, 0.6, 0.25))
			for sd in [-1.0, 1.0]:
				var tip: Vector2 = Vector2(360, 480) + Vector2(cos(ang), sin(ang)) * 230 * sd
				var pan: Vector2 = tip + Vector2(0, 220)
				draw_line(tip, pan + Vector2(-60, 0), mc(Color(0.6, 0.5, 0.25)), 3)
				draw_line(tip, pan + Vector2(60, 0), mc(Color(0.6, 0.5, 0.25)), 3)
				mpoly([pan + Vector2(-70, 0), pan + Vector2(70, 0), pan + Vector2(40, 34), pan + Vector2(-40, 34)], Color(0.8, 0.65, 0.3))
				if sd < 0:
					draw_circle(pan + Vector2(0, -22), 22, mc(Color(1, 0.95, 0.7)))
				else:
					draw_circle(pan + Vector2(0, -30), 32, mc(Color(0.2, 0.05, 0.1)))
					draw_circle(pan + Vector2(0, -30), 38, mc(Color(0.8, 0.1, 0.1, 0.2)))
			draw_set_transform(o + Vector2(360, 480), ang)
			draw_rect(Rect2(-240, -8, 480, 16), mc(Color(0.85, 0.7, 0.3)))
			draw_set_transform(o)
			draw_circle(Vector2(360, 480), 16, mc(Color(0.95, 0.8, 0.35)))
		"thrones":   # a ring of empty thrones, turning
			mpoly([Vector2(320, 240), Vector2(400, 240), Vector2(560, 860), Vector2(160, 860)], Color(0.9, 0.9, 1, 0.07))
			var order: Array = []
			for i in 8:
				var a := t * 0.35 + i * TAU / 8.0
				order.append([sin(a), a])
			order.sort_custom(func(x, y): return x[0] < y[0])
			for e in order:
				var a: float = e[1]
				var dep := (sin(a) + 1.0) / 2.0
				var sc := 0.55 + 0.45 * dep
				var p := Vector2(360 + cos(a) * 250, 700 + sin(a) * 110)
				var c := Color(0.18, 0.17, 0.22).lerp(Color(0.5, 0.48, 0.56), dep)
				draw_rect(Rect2(p + Vector2(-36, -150) * sc, Vector2(72, 150) * sc), mc(c))
				draw_rect(Rect2(p + Vector2(-50, -50) * sc, Vector2(100, 22) * sc), mc(c.darkened(0.2)))
				draw_rect(Rect2(p + Vector2(-50, -28) * sc, Vector2(14, 28) * sc), mc(c))
				draw_rect(Rect2(p + Vector2(36, -28) * sc, Vector2(14, 28) * sc), mc(c))
				draw_circle(p + Vector2(0, -150) * sc, 14 * sc, mc(Color(0.9, 0.75, 0.3, 0.5 + 0.5 * dep)))
			for i in 18:
				draw_circle(Vector2(300 + fmod(i * 41.0, 140.0) + sin(t + i) * 10, 860 - fmod(t * 30.0 + i * 61.0, 600.0)), 2, mc(Color(1, 1, 0.9, 0.5)))
		"hand":   # an armoured hand, closing
			for i in 30:
				var k := fmod(t * 0.5 + i * 0.21, 1.0)
				draw_circle(Vector2(fmod(i * 131.0, 720.0), 1000 - k * 700), 3, mc(Color(1, 0.4, 0.1), 1.0 - k))
			var curl := clampf(t / 1.2, 0.0, 1.0) * 1.2
			var steel := Color(0.42, 0.44, 0.5)
			mpoly([Vector2(270, 1000), Vector2(450, 1000), Vector2(470, 740), Vector2(250, 740)], steel.darkened(0.3))
			for f in 4:
				var b := Vector2(268 + f * 56, 740)
				var p := b
				var a := -PI / 2
				for seg in 3:
					a += curl * (0.5 + seg * 0.15)
					var q := p + Vector2(cos(a), sin(a)) * (62 - seg * 10)
					draw_line(p, q, mc(steel.lightened(0.1 * seg)), 40 - seg * 5)
					draw_circle(q, 18 - seg * 2, mc(steel.darkened(0.15)))
					p = q
			draw_line(Vector2(250, 840), Vector2(200 + 60 * curl, 700), mc(steel), 44)
			draw_circle(Vector2(360, 880), 20, mc(Color(0.9, 0.1, 0.1)))
			draw_circle(Vector2(360, 880), 34 + 6 * sin(t * 6.0), mc(Color(1, 0.1, 0.1, 0.25)))
		"three":   # three of him, all saying your name
			for i in 3:
				var g := Vector2(sin(t * 23.0 + i * 4.0), 0) * (6.0 if fmod(t + i * 0.3, 0.7) < 0.1 else 0.0)
				var p := Vector2(180 + i * 180, 940 - (40 if i == 1 else 0)) + g * 3.0
				var s := 1.2 if i == 1 else 1.0
				mfig(p, s * 2.2, Color(0.12, 0.08, 0.16), 0.0, true)
				for ex in [-14.0, 14.0]:
					draw_circle(p + Vector2(ex, -330) * s, 7 * s, mc(Color(0.8, 0.55, 1, 0.6 + 0.4 * sin(t * 5.0 + i))))
		"whisper":   # the scabbard speaks
			for i in 6:
				var r := fmod(t * 120.0 + i * 70.0, 420.0)
				draw_arc(C, r, 0, TAU, 64, mc(Color(0.8, 0.1, 0.15), 1.0 - r / 420.0), 4)
			var open := clampf(t - 0.6, 0.0, 0.4) / 0.4
			for ex in [-90.0, 90.0]:
				draw_rect(Rect2(C + Vector2(ex - 40, -180 - 12 * open), Vector2(80, 24 * open + 2)), mc(Color(1, 0.15, 0.15)))
			draw_set_transform(o + C + Vector2(0, 120), 0.1 * sin(t * 2.0))
			draw_rect(Rect2(-230, -22, 460, 44), mc(Color(0.45, 0.28, 0.16)))
			for i in 7:
				draw_rect(Rect2(-200 + i * 60, -22, 18, 44), mc(Color(0.6, 0.3, 0.12)))
			draw_set_transform(o)
		"king":   # a crowned man falls
			for i in 12:
				draw_rect(Rect2(0, 260 + i * 63, 720, 63), mc(Color(0.4, 0.06, 0.05).lerp(Color(0.08, 0.02, 0.03), i / 11.0)))
			draw_rect(Rect2(0, 940, 720, 80), mc(Color(0.05, 0.02, 0.02)))
			var fa := clampf((t - 0.3) / 0.9, 0.0, 1.0)
			fa = fa * fa * PI / 2.0 * 0.95
			draw_set_transform(o + Vector2(330, 940), -fa)
			mfig(Vector2.ZERO, 2.4, Color(0.02, 0.01, 0.01))
			if t < 0.5:
				mpoly([Vector2(-34, -400), Vector2(-34, -440), Vector2(-17, -420), Vector2(0, -450), Vector2(17, -420), Vector2(34, -440), Vector2(34, -400)], Color(0.95, 0.8, 0.3))
			draw_set_transform(o)
			if t >= 0.5:
				var k := minf(t - 0.5, 1.0)
				var cp := Vector2(330 + 260 * k, 520 + 420 * k * k)
				draw_set_transform(o + cp, k * 9.0)
				mpoly([Vector2(-34, 20), Vector2(-34, -20), Vector2(-17, 0), Vector2(0, -30), Vector2(17, 0), Vector2(34, -20), Vector2(34, 20)], Color(0.95, 0.8, 0.3))
				draw_set_transform(o)
		"bind":   # Clarent will not let go
			draw_circle(C, 260, mc(Color(0.8, 0.05, 0.05, 0.08 + 0.05 * sin(t * 8.0))))
			draw_rect(Rect2(346, 260, 28, 440), mc(Color(0.85, 0.88, 0.97)))
			mpoly([Vector2(346, 260), Vector2(360, 220), Vector2(374, 260)], Color(0.85, 0.88, 0.97))
			draw_rect(Rect2(280, 700, 160, 24), mc(Color(0.55, 0.5, 0.6)))
			draw_rect(Rect2(347, 724, 26, 110), mc(Color(0.3, 0.2, 0.2)))
			draw_rect(Rect2(300, 730, 120, 90), mc(Color(0.16, 0.1, 0.14)))   # the hand around the grip
			draw_rect(Rect2(310, 820, 100, 200), mc(Color(0.16, 0.1, 0.14)))
			var tight := clampf(t / 1.5, 0.0, 1.0)
			for i in 5:
				var pts := PackedVector2Array()
				for j in 25:
					var y := 560.0 + j * 18.0 + i * 8.0
					pts.append(Vector2(360 + sin(j * 0.6 + t * 6.0 + i * 1.3) * lerpf(200.0, 70.0, tight), y))
				draw_polyline(pts, mc(Color(1, 0.15, 0.15, 0.7)), 4)
			draw_rect(Rect2(354, 300, 12, 380), mc(Color(1, 0.2, 0.2, tight * 0.8)))
		_:
			pass
	# Memory frame: dark bands top and bottom, soft vignette, grain.
	for i in 8:
		var a := 1.0 - i / 8.0
		draw_rect(Rect2(0, 240 + i * 12, 720, 12), mc(Color(0.03, 0.02, 0.03), a))
		draw_rect(Rect2(0, 1028 - i * 12, 720, 12), mc(Color(0.03, 0.02, 0.03), a))
	draw_rect(Rect2(-2000, -2000, 5000, 2240), mc(Color(0.03, 0.02, 0.03)))
	draw_rect(Rect2(-2000, 1040, 5000, 2000), mc(Color(0.03, 0.02, 0.03)))
	var seed := int(clock * 24.0)
	for i in 40:
		var h := (seed * 7919 + i * 104729) % 100003
		draw_rect(Rect2(h % 720, 240 + (h / 720) % 800, 3, 3), mc(Color(1, 0.95, 0.85, 0.12)))
	draw_rect(Rect2(0, 240, 720, 800), mc(Color(0.55, 0.4, 0.2, 0.08)))   # sepia wash
