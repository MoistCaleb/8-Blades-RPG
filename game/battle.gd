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
const R_START := 260.0
const R_TARGET := 100.0
const LANE_PX := 140.0   # lane notes travel this far per beat

# Enemy
var P_MAX := 100   # raised by Vitality from the player tree
const E_MAX := 260
const SHIELD_MAX := 4
const SWIPE_DIST := 40.0
const FLY_TIME := 0.25   # blade flight to / from the enemy
const PARRY_DMG := 8      # dodge within PERFECT of the beat = parry
# kind: [weight, damage, dodge window in beats]
const ATTACKS := {
	"strike": [40, 18, 0.3],
	"feint": [25, 18, 0.3],
	"flurry": [20, 9, 0.22],
	"unblock": [15, 32, 0.4],
	"pincer": [15, 20, 0.3],  # both sides at once: tap to block
	"delay": [0, 18, 0.3],    # note stalls before landing
	"ghost": [0, 18, 0.3],    # note vanishes halfway: count the beat
	"hold": [0, 24, 0.35],    # press on the beat, hold until the bar ends
}
const ENEMIES := [
	{"name": "Black Shuck", "hp": 200, "col": Color(0.17, 0.17, 0.22), "boss": false, "song": "moor",
		"atk": {"strike": 40, "feint": 25, "ghost": 20, "delay": 15}},
	{"name": "Twin Fang", "hp": 240, "col": Color(0.24, 0.14, 0.28), "boss": false, "song": "fang",
		"atk": {"strike": 25, "flurry": 25, "pincer": 25, "delay": 25}},
	{"name": "Green Knight", "hp": 340, "col": Color(0.12, 0.24, 0.15), "boss": true, "song": "knight",
		"atk": {"strike": 20, "feint": 15, "flurry": 15, "unblock": 15, "pincer": 10, "hold": 15, "ghost": 10}},
	# Story-only foes (chapter 1, Britannia). Free play stops at ARENA.
	{"name": "Rebel Spearman", "hp": 120, "col": Color(0.45, 0.22, 0.18), "boss": false, "atk": {"strike": 60, "delay": 40}},
	{"name": "Rebel Archer", "hp": 100, "col": Color(0.38, 0.32, 0.2), "boss": false, "atk": {"strike": 40, "ghost": 30, "flurry": 30}},
	{"name": "Rebel Brigand", "hp": 140, "col": Color(0.3, 0.2, 0.25), "boss": false, "atk": {"strike": 40, "feint": 40, "pincer": 20}},
	{"name": "Rebel Captain", "hp": 220, "col": Color(0.55, 0.12, 0.12), "boss": false, "elite": true,
		"atk": {"strike": 30, "feint": 20, "unblock": 20, "hold": 15, "pincer": 15}},
	{"name": "Redcap", "hp": 230, "col": Color(0.55, 0.08, 0.1), "boss": true, "cap": true, "song": "fang",
		"atk": {"strike": 30, "flurry": 30, "feint": 20, "delay": 20}},
	{"name": "Gogmagog", "hp": 260, "col": Color(0.42, 0.38, 0.3), "boss": true, "sc": 1.35, "song": "knight",
		"atk": {"strike": 35, "pincer": 25, "hold": 20, "delay": 20}},
	{"name": "Gogmagog, kneeling", "hp": 200, "col": Color(0.42, 0.38, 0.3), "boss": true, "sc": 1.25, "eyes": 2, "song": "knight",
		"atk": {"strike": 30, "hold": 30, "pincer": 20, "unblock": 20}},
	{"name": "Gogmagog, half-blind", "hp": 200, "col": Color(0.42, 0.38, 0.3), "boss": true, "sc": 1.25, "eyes": 1, "song": "knight",
		"atk": {"flurry": 35, "unblock": 25, "delay": 20, "strike": 20}},
	# The crypt under St. Aldhelm's
	{"name": "Restless Dead", "hp": 130, "col": Color(0.45, 0.5, 0.42), "boss": false, "song": "moor", "atk": {"ghost": 40, "delay": 35, "strike": 25}},
	{"name": "Grave Rat Swarm", "hp": 90, "col": Color(0.3, 0.26, 0.22), "boss": false, "song": "fang", "atk": {"flurry": 60, "pincer": 20, "strike": 20}},
	{"name": "The Hollow Priest", "hp": 280, "col": Color(0.3, 0.32, 0.4), "boss": true, "song": "moor",
		"atk": {"ghost": 25, "hold": 20, "feint": 20, "delay": 20, "unblock": 15}},
	# Camelot
	{"name": "Royal Guard", "hp": 160, "col": Color(0.29, 0.35, 0.47), "boss": false,
		"atk": {"strike": 30, "unblock": 25, "feint": 25, "hold": 20}},
	{"name": "The Black Knight", "hp": 320, "col": Color(0.08, 0.08, 0.1), "boss": true, "song": "knight",
		"atk": {"strike": 25, "feint": 20, "unblock": 20, "hold": 20, "pincer": 15}},
	{"name": "Vortigern, the False King", "hp": 420, "col": Color(0.35, 0.12, 0.29), "boss": true, "sc": 1.15, "song": "knight",
		"atk": {"strike": 20, "feint": 15, "flurry": 15, "unblock": 15, "pincer": 10, "hold": 10, "ghost": 10, "delay": 5}},
]
const ARENA := 3   # free-play foes (the rest are story fights)
# Resonance each foe drops (design doc tiers: regular 40, tough 80, elite 300, mini boss 3,000, chapter boss 9,000).
const RES := [3000, 3000, 3000, 40, 40, 80, 300, 3000, 0, 0, 9000, 80, 40, 3000, 80, 3000, 9000]
const DUMMY := {"name": "Training Dummy", "hp": 999, "col": Color(0.35, 0.28, 0.2), "boss": false, "atk": {"strike": 1}}
# Tutorial steps: [counted action, goal, instruction]
const TUT := [
	["hit", 4, "Tap when the ring closes\non the circle (on the kick)"],
	["chain", 2, "Land all 4 hits in a row.\nThe 4th is a heavy hit"],
	["switch", 3, "Tap another blade below,\nthen hit: switching = combo"],
	["dodge", 3, "Enemy turn! Swipe TOWARD the\nside the red note comes from"],
	["parry", 3, "Tap exactly on the beat\nto PARRY and hit back"],
]
const SKIP_BTN := Rect2(590, 40, 110, 70)
const TUT_BTN := Rect2(160, 970, 400, 90)
const COMBOS := {"light+wind": "Radiant Gale", "fire+wind": "Firestorm", "fire+light": "Solar Flare"}
const PERKS := ["parry x2", "wide dodge", "parry burns"]
const HEAT_MAX := 5

const DEMO_BLADES := [
	{"name": "Excalibur", "el": "light", "col": Color(1.0, 0.85, 0.3), "dmg": 10},
	{"name": "Kusanagi", "el": "wind", "col": Color(0.4, 0.9, 0.7), "dmg": 8},
	{"name": "Shamshir", "el": "fire", "col": Color(1.0, 0.45, 0.2), "dmg": 9},
]
const CLARENT := {"name": "Clarent", "el": "steel", "col": Color(0.85, 0.88, 0.97), "dmg": 9}
const STICK := {"name": "Wooden Stick", "el": "wood", "col": Color(0.62, 0.44, 0.26), "dmg": 9}
const EL_COL := {"wood": Color(0.62, 0.44, 0.26), "steel": Color(0.85, 0.88, 0.97), "light": Color(1.0, 0.85, 0.3), "wind": Color(0.4, 0.9, 0.7), "fire": Color(1.0, 0.45, 0.2)}

enum S { INTRO, P_GAP, P_RING, P_FLY, E_TURN, WIN, LOSE, CALIB }

const ENEMY_POS := Vector2(360, 380)
const ARTHUR_POS := Vector2(360, 820)
const HIT := Vector2(360, 800)   # shared timing circle + lane hit point

var state := S.INTRO
var t := 0.0
var blade := 0
var last_blade := -1
var blades: Array = DEMO_BLADES
var hit := 0
var p_hp := P_MAX
var e_max := E_MAX
var e_hp := E_MAX
var foe := 0
var from_world := false   # started by a world scene: return there afterwards
var enraged := false
var heat := [0, 0, 0]
var burn := 0
var stun_next := false
var parried := 0
var shields := SHIELD_MAX
var weak := ["wind"]
var cap_dry := 0          # Redcap: clean enemy turns dry his cap (more damage taken)
var turn_hit := false
var hits_taken := 0         # hits taken this enemy turn
var was_hit := false        # hit during the last enemy turn (Grudge)
var clean_turn := false     # dodged everything last enemy turn (Read the blade)
var first_hit := true       # first player hit of this turn
var chain_used := {}        # blades used in this 4-hit chain (Eightfold)
var rallied := false
var got_res := -1
var bounty := 0             # extra Resonance from Bounty this fight           # Resonance from this win (-1 = not yet awarded)
var ST := [0, 0, 0, 0, 0, 0, 0, 0]   # player tree stats (PTree.STATS order)
var broken_turns := 0
var strikes: Array = []     # enemy turn: {b, kind, fake, done, locked, ann}
var lunge := 0.0            # enemy lunge pose timer
var lunge_fake := false
var build_id := "dev"
var lunge_side := 0.0       # side the attack came from
var dodged_flash := 0.0
var dodge_dir := -1.0
var thrown := -1            # blade lodged in the enemy (-1 = none)
var fly_out := true
# touch tracking
var touch_start := Vector2.ZERO
var swipe_done := true
var pending := false        # ring tap waiting to see if it becomes a swipe
var press_t := 0.0          # beat position of the press
var touch_b := 0.0          # beat position of the latest touch-down
var e_pending := false      # enemy-turn touch waiting to become a swipe or a tap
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
var BPM := 112.0              # set per song at the start of each fight
const CAL_N := 16
# Songs: key (semitones from A), scale, chords (scale degrees, one per bar).
# Parts: i instrument, p 16th pattern (. rest, x hit, digits = scale steps above the
# chord root, or above the key with abs), o octave, g gain,
# w when: "" always, "!e" not on enemy turns, "e" enemy turns, "h" hyped player turns.
const SONGS := {
	"camelot": {"bpm": 100, "key": 5, "scale": [0, 2, 3, 5, 7, 9, 10], "chords": [0, 6, 3, 4], "parts": [
		{"i": "bodhran", "p": "x..xx...x..xx...", "g": 0.55},
		{"i": "shaker", "p": "..x...x...x...x.", "w": "!e", "g": 0.2},
		{"i": "drone", "p": "x...............", "o": -1, "g": 0.22},
		{"i": "harp", "p": "0.2.4.7.4.2.0.4.", "w": "!e", "g": 0.4},
		{"i": "harp", "p": "0...........4...", "w": "e", "g": 0.35},
		{"i": "flute", "p": "4...5.4.2...0...7...6.5.4...2...", "w": "h", "abs": true, "g": 0.3}]},
	"java": {"bpm": 96, "key": 0, "scale": [0, 1, 3, 7, 8], "chords": [0, 0, 3, 2], "parts": [
		{"i": "gong", "p": "x...............................", "g": 0.6},
		{"i": "kendang", "p": "x...x..xx...x.x.", "g": 0.5},
		{"i": "tak", "p": "..x...x...x...x.", "w": "!e", "g": 0.3},
		{"i": "saron", "p": "0.1.2.1.3.2.1.0.", "w": "!e", "g": 0.35},
		{"i": "saron", "p": "0...2...1...0...", "w": "e", "g": 0.3},
		{"i": "bonang", "p": "0213021302130213", "w": "h", "g": 0.22}]},
	"moor": {"bpm": 104, "key": 7, "scale": [0, 2, 3, 5, 7, 8, 10], "chords": [0, 5, 3, 6], "parts": [
		{"i": "taiko", "p": "x.......x.......", "g": 0.6},
		{"i": "bodhran", "p": "....x..x....x.x.", "g": 0.45},
		{"i": "drone", "p": "x...............", "o": -1, "g": 0.25},
		{"i": "pluck", "p": "0..0..0.0..0..2.", "w": "!e", "o": -1, "g": 0.4},
		{"i": "flute", "p": "7.......6.......5.......4.......", "w": "e", "abs": true, "g": 0.22},
		{"i": "flute", "p": "0.2.3.4...3.2.0.4.5.7...5.4.3.2.", "w": "h", "abs": true, "g": 0.3},
		{"i": "shaker", "p": "x.x.x.x.x.x.x.x.", "w": "h", "g": 0.18}]},
	"fang": {"bpm": 112, "key": 2, "scale": [0, 1, 3, 5, 7, 8, 10], "chords": [0, 1, 0, 6], "parts": [
		{"i": "bodhran", "p": "x..xx..xx..xx.x.", "g": 0.5},
		{"i": "tak", "p": "..x...x...x...x.", "w": "!e", "g": 0.28},
		{"i": "drone", "p": "x...............", "o": -1, "g": 0.22},
		{"i": "pluck", "p": "0.0.1.0.0.0.1.0.", "w": "!e", "o": -1, "g": 0.4},
		{"i": "pluck", "p": "0...0...0...0...", "w": "e", "o": -1, "g": 0.35},
		{"i": "flute", "p": "7.6.5.4.5...3.4.1.3.4.5.4.3.1.0.", "w": "h", "abs": true, "g": 0.28}]},
	"knight": {"bpm": 120, "key": 5, "scale": [0, 2, 3, 5, 7, 8, 11], "chords": [0, 5, 3, 4], "parts": [
		{"i": "taiko", "p": "x.....x.x.......", "g": 0.7},
		{"i": "bodhran", "p": "....x.......x.x.", "g": 0.45},
		{"i": "drone", "p": "x...............", "o": -1, "g": 0.22},
		{"i": "pluck", "p": "0.4.0.4.0.4.0.4.", "o": -1, "g": 0.32},
		{"i": "brass", "p": "0.....0.....0.0.", "w": "!e", "g": 0.3},
		{"i": "brass", "p": "0...............", "w": "e", "g": 0.3},
		{"i": "flute", "p": "7...6.5.4...2.3.4.5.6...5.4.3.2.", "w": "h", "abs": true, "g": 0.3},
		{"i": "shaker", "p": "x.xxx.xxx.xxx.xx", "w": "h", "g": 0.16}]},
}
const MAP_SONG := {"britannia": "camelot", "homestead": "camelot", "java": "java", "river": "java", "forest": "moor", "vision": "moor"}
var song: Dictionary = SONGS.camelot
var song0 := 0              # step the current song started on
const RATE := 22050.0       # music is mixed here, sample-accurately
var gen_pb: AudioStreamGeneratorPlayback
var gen_len := 0            # generator ring size in frames
var voices := {}            # instrument -> [samples, pos, step, gain]
var stall := 0.0            # seconds the audio device hasn't pulled (blocked/headless)
var mbeat := 0.0            # music clock, in beats, at the mixer's write head
var calib := 0.0            # extra audio delay in seconds, from the sync screen
var cal_taps: Array = []
var vis := 0.0              # tap-to-screen delay (input + display), from the visual sync step
var cal_phase := 0          # sync screen: 0 = tap to sound, 1 = nudge the picture onto the sound
const EARLY_BTN := Rect2(40, 900, 300, 100)
const LATE_BTN := Rect2(380, 900, 300, 100)
const DONE_BTN := Rect2(210, 1040, 300, 90)
var calibrated := false     # once synced, calib is the WHOLE audio delay
var step := 0               # absolute 16th-note count
var font: Font
var tut := -1               # tutorial step (-1 = off)
var tut_n := 0
var tut_done := false


func _ready() -> void:
	font = ThemeDB.fallback_font
	randomize()
	build_sfx()
	if FileAccess.file_exists("res://version.txt"):
		build_id = FileAccess.get_file_as_string("res://version.txt").strip_edges().left(7)
	var cf := ConfigFile.new()
	if cf.load("user://sync.cfg") == OK:
		if cf.has_section_key("audio", "lat2"):
			calib = cf.get_value("audio", "lat2")
			vis = cf.get_value("audio", "vis", 0.0)
			calibrated = true
		tut_done = cf.get_value("game", "tut", false)
	from_world = Game.foe != -2
	ST = PTree.stats()
	P_MAX = int(round(100.0 * (1.0 + 0.05 * ST[2])))
	p_hp = P_MAX
	if from_world:
		# Story fights: only the blades Arthur has earned (each one's story flag is its lowercase name)
		blades = DEMO_BLADES.filter(func(b): return Game.flags.has(String(b.name).to_lower()))
		if blades.is_empty():
			blades = [CLARENT] if Game.flags.has("clarent") else [STICK]  # before Clarent: a wooden stick
		if blades.size() == 1:
			weak = []  # one blade: no elemental weakness, only PERFECT hits wear down shields
	if Game.foe == -3:   # opened from world settings: go straight to the sync screen
		state = S.CALIB
	for i in 6:
		var pl := AudioStreamPlayer.new()
		add_child(pl)
		players.append(pl)
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = RATE
	gen.buffer_length = 0.5
	var mp := AudioStreamPlayer.new()
	mp.stream = gen
	add_child(mp)
	mp.play()
	gen_pb = mp.get_stream_playback()
	gen_len = gen_pb.get_frames_available()


func fd() -> Dictionary:
	return DUMMY if tut >= 0 else ENEMIES[foe]


func start_tut() -> void:
	tut = 0
	tut_n = 0
	foe = 0
	p_hp = P_MAX
	start_fight()


func tut_count(k: String) -> void:
	if tut < 0 or tut >= TUT.size() or TUT[tut][0] != k:
		return
	tut_n += 1
	if tut_n >= TUT[tut][1]:
		tut += 1
		tut_n = 0
		if tut < TUT.size() and TUT[tut][0] == "switch" and blades.size() == 1:
			tut += 1  # nothing to switch to with Clarent alone
		add_float("Nice!", Vector2(360, 300), Color(0.6, 1, 0.7))
		if tut >= TUT.size():
			tut_done = true
			save_cfg()


func end_tut() -> void:
	tut = -1
	tut_done = true
	save_cfg()
	if from_world:
		back_to_world()
		return
	reset()


func fall() -> void:
	# Lost to a roaming foe: Resonance drops where Arthur fell, he wakes at his last campfire and foes return.
	var at := Vector2i(-1, -1)
	if Game.npc_pos.has("player"):
		at = Game.npc_pos.player[0]
	PTree.die(Game.map, at)
	Game.npc_pos = {}
	Game.defeated = {}
	Game.save()
	back_to_world()


func back_to_world() -> void:
	Game.foe = -2
	get_tree().change_scene_to_file("res://world.tscn")


func origin() -> Vector2:
	var vs := get_viewport_rect().size
	return Vector2((vs.x - W) / 2.0, (vs.y - H) / 2.0)


# ---------- flow ----------

func reset() -> void:
	foe = 0
	p_hp = P_MAX
	start_fight()


func start_fight() -> void:
	song = SONGS[fd().get("song", MAP_SONG.get(Game.map, "camelot"))]
	BPM = song.bpm
	song0 = step + 1
	voices.clear()
	streak = 0
	cap_dry = 0
	e_max = fd().hp
	e_hp = e_max
	shields = smax()
	new_weak()
	broken_turns = 0
	rallied = false
	got_res = -1
	bounty = 0
	was_hit = false
	clean_turn = false
	heat = [0, 0, 0]
	burn = 0
	stun_next = false
	enraged = false
	blade = 0
	thrown = -1
	floats.clear()
	start_player_turn()


func new_weak() -> void:
	var opts: Array = blades.map(func(b): return b.el)
	if opts.size() < 2:
		weak = []
		return
	if not weak.is_empty():
		opts.erase(weak[0])
	weak = [opts.pick_random()]


func start_player_turn() -> void:
	for i in heat.size():
		heat[i] = maxi(heat[i] - 1, 0)
	if burn > 0:
		burn -= 1
		hurt_enemy(5)
		add_float("Burn 5", ENEMY_POS + Vector2(0, -190), Color(1, 0.5, 0.2))
		if state == S.WIN:
			return
	hit = 0
	last_blade = -1
	first_hit = true
	chain_used = {}
	if PTree.skill("Deep breath") and tut < 0:
		heal(3)
	pending = false
	state = S.P_GAP
	target = ceilf(hb()) + 1.0  # first ring lands on the next full beat after a lead-in


func end_player_turn() -> void:
	if broken_turns > 0:
		broken_turns -= 1
		if broken_turns == 0:
			shields = smax()
			new_weak()
			add_float("Recovered", ENEMY_POS + Vector2(0, 150), Color(0.8, 0.8, 0.9))
	if stun_next:
		stun_next = false
		add_float("Stunned!", ENEMY_POS + Vector2(0, -150), Color(0.7, 0.8, 1.0))
		start_player_turn()
	elif broken_turns > 0:
		add_float("Stunned!", ENEMY_POS + Vector2(0, -150), Color(0.7, 0.8, 1.0))
		start_player_turn()
	elif tut >= 0 and tut < 3:
		start_player_turn()  # tutorial: attack lessons skip the enemy turn
	else:
		plan_enemy_turn()
		state = S.E_TURN


func pick_attack() -> String:
	var atk: Dictionary = fd().atk
	var total := 0
	for k in atk:
		total += atk[k]
	var r := randi_range(1, total)
	for k in atk:
		r -= atk[k]
		if r <= 0:
			return k
	return "strike"


func mk(b: float, k: String, fake := false, ann := false) -> Dictionary:
	var dir := -1.0 if randf() < 0.5 else 1.0  # side the attack comes from = way you swipe
	return {"b": b, "kind": k, "fake": fake, "done": false, "locked": false, "ann": ann, "dir": dir, "held": false, "len": 0.0}


func plan_enemy_turn() -> void:
	# Every enemy strike lands on the beat; notes show up on the lane ahead of time.
	strikes.clear()
	parried = 0
	turn_hit = false
	hits_taken = 0
	if fd().boss and not enraged and e_hp < e_max * 0.3:
		enraged = true  # bosses only: faster, denser attacks
		shake = 12.0
		add_float("ENRAGED!", ENEMY_POS + Vector2(0, -190), Color(1, 0.2, 0.2))
	var b := ceilf(hb()) + 2.0
	var tight := 0.5 if enraged else 0.0
	for n in (randi_range(3, 4) if enraged else randi_range(2, 3)):
		b -= tight
		match pick_attack():
			"delay":
				strikes.append(mk(b + 1.0, "delay"))
				b += 3.0
			"ghost":
				strikes.append(mk(b, "ghost"))
				b += 2.0
			"hold":
				strikes.append(mk(b + 1.0, "hold", false, true))
				strikes[-1].dir = 0.0
				strikes[-1].len = 1.5
				b += 4.0
			"flurry":
				for j in 3:
					strikes.append(mk(b + j * 0.5, "flurry", false, j == 0))
					if j > 0:
						strikes[-1].dir = -strikes[-2].dir  # flurries zig-zag
				b += 3.0
			"feint":
				strikes.append(mk(b, "strike", true))
				strikes.append(mk(b + 1.0, "strike"))
				b += 3.0
			"unblock":
				strikes.append(mk(b + 1.0, "unblock", false, true))
				b += 3.0
			"pincer":
				strikes.append(mk(b + 1.0, "pincer", false, true))
				strikes[-1].dir = 0.0  # comes from both sides
				b += 3.0
			_:
				strikes.append(mk(b, "strike"))
				b += 2.0


func next_strike():
	for s in strikes:
		if not s.done:
			return s
	return null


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
	if tut >= 0:
		e_hp = e_max if e_hp < e_max / 4 else e_hp
		if tut >= TUT.size() and state != S.WIN:
			state = S.WIN
			t = 0.0
	if hitstop > 0.0:
		hitstop -= delta
		queue_redraw()
		return
	t += delta * speed()
	shake = maxf(shake - delta * 40.0, 0.0)
	dodged_flash = maxf(dodged_flash - delta, 0.0)
	lunge = maxf(lunge - delta, 0.0)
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
		S.P_FLY:
			if t >= FLY_TIME:
				if hit >= 4:
					end_player_turn()
				else:
					state = S.P_GAP
		S.E_TURN:
			var h := hb()
			if e_pending:
				pend_age += delta
				if pend_age > 0.4:
					e_pending = false
					enemy_input(0.0)
			for s in strikes:
				if s.done:
					continue
				if s.held:
					if h > s.b + s.len + 0.3:
						hold_ok(s)
					continue
				if s.ann and h > s.b - 1.5:
					s.ann = false
					add_float({"flurry": "Flurry x3!", "unblock": "UNBLOCKABLE", "pincer": "PINCER - TAP!", "hold": "HOLD!"}[s.kind], ENEMY_POS + Vector2(0, -160), Color(1, 0.3, 0.3) if s.kind == "unblock" else Color(1, 0.7, 0.3))
				if s.fake and h > s.b - 0.3:
					s.done = true  # the fake pulls back just before the beat
					lunge = 0.3
					lunge_fake = true
					lunge_side = s.dir
				elif not s.fake and not e_pending and h > s.b + win(s):
					s.done = true
					take_hit(s.kind)
					lunge_side = s.dir
					if state != S.E_TURN:
						break
			if state == S.E_TURN and next_strike() == null and h > strikes[-1].b + strikes[-1].len + 0.7:
				end_enemy_turn()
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
	elif d <= GOOD * (1.1 if PTree.skill("Light feet") else 1.0):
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
	var b: Dictionary = blades[blade]
	var mult := q
	if hit == 3:
		mult *= 1.5 * (1.0 + 0.04 * ST[0]) * (1.15 if PTree.skill("Heavy hand") else 1.0)  # heavy last hit
	else:
		mult *= 1.0 + 0.02 * ST[7]
	if first_hit and was_hit and PTree.skill("Grudge"):
		mult *= 1.2
	if first_hit and clean_turn and PTree.skill("Read the blade"):
		mult *= 1.3
	first_hit = false
	var combo_chip := 0
	var tree_chip := 0
	if act == "recall":
		mult *= (1.4 if PTree.skill("Hard return") else 1.0) * (1.15 if PTree.skill("Third blade") else 1.0)
		tree_chip += 1 if PTree.skill("Blade dash") else 0
		if PTree.skill("Catch your breath"):
			heal(5)
	elif act == "throw":
		mult *= (1.2 if PTree.skill("Short leash") else 1.0) * (1.25 if PTree.skill("Long arm") else 1.0)
		tree_chip += (1 if PTree.skill("Rending throw") else 0) + (1 if PTree.skill("Second blade") else 0)
	if last_blade != -1 and last_blade != blade:
		mult *= 1.3 * (1.0 + 0.015 * ST[6]) * (1.15 if PTree.skill("Quick hands") else 1.0)
		tree_chip += 1 if PTree.skill("Hand-off") else 0
		if PTree.skill("Cutting path"):
			heal(2)
		var pair: Array = [blades[last_blade].el, b.el]
		pair.sort()
		var cname: String = COMBOS[pair[0] + "+" + pair[1]]
		tut_count("switch")
		add_float(cname + "!", ARTHUR_POS + Vector2(0, -130), b.col)
		match cname:
			"Firestorm":
				combo_chip = 1
			"Solar Flare":
				p_hp = mini(p_hp + 6, P_MAX)
			"Radiant Gale":
				streak += 2
	if b.el in weak:
		mult *= 2.0
	if heat[blade] >= HEAT_MAX and blades.size() > 1:
		mult *= 0.5
		add_float("Dull blade", ARTHUR_POS + Vector2(0, -170), Color(0.7, 0.7, 0.7))
	if throw:
		mult *= 1.3
	if broken_turns > 0:
		mult *= 2.0 * (1.25 if PTree.skill("Crushing blow") else 1.0)
	var quake := hit == 3 and label == "PERFECT" and PTree.skill("Earthshaker")
	if quake:
		mult *= 1.5
		tree_chip += 1
		add_float("Earthshaker!", ENEMY_POS + Vector2(0, 60), Color(0.9, 0.75, 0.5))
	if hit == 3 and label == "PERFECT" and tut < 0:
		if PTree.skill("Mend"):
			heal(int(P_MAX * 0.05))
		if PTree.skill("Overflow"):
			streak += 1
		if PTree.skill("Bounty") and from_world and foe < RES.size():
			bounty += int(RES[foe] * 0.03)
	if label == "PERFECT" and PTree.skill("Momentum") and tut < 0:
		heal(1)
	tut_count("hit")
	if hit == 3:
		tut_count("chain")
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
	elif weak.is_empty() and label == "PERFECT":
		chip = 1
	chip += combo_chip + tree_chip
	if throw:
		chip += 1  # thrown / ripped-out blades pierce
	if broken_turns == 0 and chip > 0:
		shields -= chip
		if shields <= 0:
			shields = 0
			broken_turns = 3 if PTree.skill("Echo") else 2
			if PTree.skill("Spoils of war"):
				heal(int(P_MAX * 0.1))
			shake = 14.0
			hitstop = 0.18
			play("clang", 0.8)
			rings.append({"p": ENEMY_POS, "c": Color(1, 1, 1), "t": 0.0})
			burst(ENEMY_POS, Color(0.8, 0.85, 1), 24)
			add_float("BREAK!", ENEMY_POS + Vector2(0, 40), Color(1, 1, 1))

	for i in heat.size():
		heat[i] = mini(heat[i] + 1, HEAT_MAX) if i == blade else maxi(heat[i] - 1, 0)
	last_blade = blade
	chain_used[blade] = true
	hit += 1
	if hit >= 4 and blades.size() >= 2 and chain_used.size() >= blades.size() and PTree.skill("Eightfold") and e_hp > 0:
		e_hp -= 30
		burst(ENEMY_POS, Color(1, 0.9, 0.6), 30)
		add_float("EIGHTFOLD  30", ENEMY_POS + Vector2(0, 80), Color(1, 0.9, 0.6))
	if e_hp <= 0:
		e_hp = 0
		state = S.WIN
		t = 0.0
	elif throw:
		if act == "throw" and PTree.skill("Storm of Blades"):
			var d2 := int(round(dmg * 0.5))
			e_hp -= d2
			add_float("Storm  %d" % d2, ENEMY_POS + Vector2(40, -110), b.col)
			if e_hp <= 0:
				e_hp = 0
				state = S.WIN
				t = 0.0
				return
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


func smax() -> int:
	return maxi(SHIELD_MAX - 1, 3) if PTree.skill("Breaker") else SHIELD_MAX


func pwin() -> float:
	return PERFECT * (1.15 if PTree.skill("Swift cast") else 1.0)


func heal(n: int) -> void:
	if n > 0 and p_hp > 0:
		p_hp = mini(p_hp + n, P_MAX)
		add_float("+%d" % n, ARTHUR_POS + Vector2(-70, -100), Color(0.5, 1, 0.6))


func award() -> void:
	# Resonance for a win, once (story fights included; training gives none).
	if got_res >= 0 or tut >= 0 or not from_world or foe >= RES.size():
		return
	var base: int = RES[foe]
	got_res = PTree.gain(base, fd().get("elite", false), base <= 80) if base > 0 else 0
	if bounty > 0:
		Game.res += bounty
		Game.life += bounty
		got_res += bounty
		Game.save()


func first_available() -> int:
	for i in blades.size():
		if i != thrown:
			return i
	return 0


func can_throw() -> bool:
	return thrown == -1


func dodge(dir: float, off := 1.0) -> void:
	dodged_flash = 0.3
	play("whoosh", 1.3)
	dodge_dir = dir
	tut_count("dodge")
	add_float("Dodge!", ARTHUR_POS + Vector2(0, -130), Color(0.5, 1, 0.6))
	if PTree.skill("Tireless") and absf(off) <= PERFECT:
		hurt_enemy(PARRY_DMG)
		add_float("Counter  %d" % PARRY_DMG, ENEMY_POS + Vector2(0, -150), Color(1, 0.95, 0.4))


func win(s: Dictionary) -> float:
	var w: float = ATTACKS[s.kind][2] * (1.0 + 0.01 * ST[7] + 0.015 * ST[5] + (0.1 if PTree.skill("Second breath") else 0.0))
	return w + (0.12 if blades[blade].name == "Kusanagi" else 0.0)  # Kusanagi: wider windows


func hurt_enemy(dmg: int) -> void:
	if fd().get("cap", false):
		dmg = int(dmg * (1.0 + 0.25 * cap_dry))
	e_hp -= dmg
	e_flash = 0.1
	if e_hp <= 0:
		e_hp = 0
		state = S.WIN
		t = 0.0


func hold_ok(s: Dictionary) -> void:
	s.done = true
	parried += 1
	play("clang", 1.1)
	add_float("HELD!  10", ARTHUR_POS + Vector2(0, -130), Color(0.5, 0.8, 1))
	hurt_enemy(10)


func release_hold(s: Dictionary) -> void:
	if hb() < s.b + s.len - 0.3:
		s.done = true
		lunge_side = 0.0
		add_float("Let go!", ARTHUR_POS + Vector2(0, -170), Color(1, 0.6, 0.4))
		take_hit(s.kind)
	else:
		hold_ok(s)


func end_enemy_turn() -> void:
	var real := strikes.filter(func(x): return not x.fake).size()
	if parried >= 2 and parried == real:
		stun_next = true
		shake = 12.0
		play("clang", 0.7)
		var pc := 30 if PTree.skill("Resonant strike") else 20
		add_float("PARRY CHAIN!  %d" % pc, ENEMY_POS + Vector2(0, -150), Color(1, 0.95, 0.4))
		hurt_enemy(pc)
		if state == S.WIN:
			return
	if fd().get("cap", false) and not turn_hit:
		cap_dry = mini(cap_dry + 1, 4)
		add_float("His cap dries...", ENEMY_POS + Vector2(0, -190), Color(0.8, 0.6, 0.5))
	was_hit = turn_hit
	clean_turn = not turn_hit
	if tut >= 3:
		stun_next = false
		plan_enemy_turn()  # tutorial: defense lessons repeat enemy turns
		return
	new_weak()
	if not weak.is_empty():
		add_float("Weak to " + String(weak[0]).to_upper(), ENEMY_POS + Vector2(0, 160), EL_COL[weak[0]])
	start_player_turn()


func block() -> void:
	shake = 4.0
	play("clang", 0.8)
	add_float("Block", ARTHUR_POS + Vector2(0, -130), Color(0.7, 0.85, 1))


func parry() -> void:
	streak += 1
	parried += 1
	var pd := int(round(PARRY_DMG * (2 if blade == 0 else 1) * (1.0 + 0.04 * ST[4]) * (1.25 if PTree.skill("Attunement") else 1.0)))
	if PTree.skill("Second helping"):
		heal(2)
	if PTree.skill("Shatter") and broken_turns == 0 and shields > 1:
		shields -= 1
	if blade == 2:
		burn = 3
	e_hp -= pd
	shake = 8.0
	hitstop = 0.12
	e_flash = 0.1
	play("clang", 1.2)
	rings.append({"p": ARTHUR_POS + Vector2(0, -40), "c": Color(1, 0.9, 0.3), "t": 0.0})
	burst(ARTHUR_POS + Vector2(0, -80), Color(1, 0.9, 0.3), 16)
	tut_count("parry")
	add_float("PARRY!  %d" % pd, ARTHUR_POS + Vector2(0, -130), Color(1, 0.95, 0.4))
	if e_hp <= 0:
		e_hp = 0
		state = S.WIN
		t = 0.0


func too_early(s: Dictionary, msg := "Too early!") -> void:
	s.locked = true  # this strike can no longer be dodged
	if not PTree.skill("Light step"):
		streak = 0
	add_float(msg, ARTHUR_POS + Vector2(0, -130), Color(1, 0.6, 0.4))


func enemy_input(dir: float) -> void:
	# dir 0 = tap, otherwise a sideways swipe. Judged at the touch-down time.
	var s = next_strike()
	if s == null:
		return
	var d: float = touch_b - s.b
	if s.fake:
		if d > -1.0:  # dodging or parrying a feint both count as biting
			var real = strikes[strikes.find(s) + 1]
			too_early(real, "Fooled!")
		return
	if s.locked or (s.kind == "unblock" and dir == 0.0):
		return  # unblockables can't be parried
	if d < -win(s):
		if d > (-0.45 if s.kind == "flurry" else -1.2):
			too_early(s)
		return
	s.done = true
	lunge = 0.25
	lunge_fake = false
	lunge_side = s.dir
	if s.kind == "hold":
		add_float("Hold it!", ARTHUR_POS + Vector2(0, -170), Color(1, 0.6, 0.4))
		take_hit(s.kind)
	elif s.kind == "pincer":
		if dir != 0.0:
			add_float("Can't dodge - TAP!", ARTHUR_POS + Vector2(0, -170), Color(1, 0.6, 0.4))
			take_hit(s.kind)
		elif absf(d) <= pwin():
			parry()
		else:
			block()
	elif dir == 0.0:
		if absf(d) <= pwin():
			parry()
		else:
			add_float("Parry missed", ARTHUR_POS + Vector2(0, -170), Color(1, 0.6, 0.4))
			take_hit(s.kind)
	elif dir == s.dir:
		dodge(dir, d)
	else:
		add_float("Wrong way!", ARTHUR_POS + Vector2(0, -170), Color(1, 0.6, 0.4))
		take_hit(s.kind)


func take_hit(kind: String) -> void:
	lunge = 0.25
	lunge_fake = false
	var dmg: int = ATTACKS[kind][1]
	if tut < 0:
		var f: float = 1.0 - 0.015 * ST[1] * (2.0 if PTree.skill("Unbreakable") else 1.0)
		if PTree.skill("Iron stance"):
			f *= 0.9
		if kind == "unblock" and PTree.skill("Rooted"):
			f *= 0.7
		if hits_taken > 0 and PTree.skill("Shrug it off"):
			f *= 0.7
		if p_hp < P_MAX * 0.25 and PTree.skill("Last stand"):
			f *= 0.85
		dmg = maxi(int(round(dmg * f)), 1)
	p_hp -= dmg
	hits_taken += 1
	turn_hit = true
	if fd().get("cap", false):   # Redcap dips his cap in your blood
		cap_dry = 0
		e_hp = mini(e_hp + 12, e_max)
		add_float("Cap refreshed +12", ENEMY_POS + Vector2(0, -190), Color(0.9, 0.2, 0.2))
	shake = 16.0 if kind == "unblock" else 10.0
	hitstop = 0.08
	if not (hits_taken == 1 and PTree.skill("Steady")):
		streak = 0
	play("hurt")
	burst(ARTHUR_POS + Vector2(0, -20), Color(1, 0.3, 0.3), 10)
	add_float("-%d" % dmg, ARTHUR_POS + Vector2(0, -120), Color(1, 0.35, 0.35))
	if tut >= 0 and p_hp < 30:
		p_hp = P_MAX  # can't lose the tutorial
	if p_hp <= 0 and PTree.skill("Second Wind") and not Game.sw_used and tut < 0:
		Game.sw_used = true
		p_hp = 1
		add_float("SECOND WIND", ARTHUR_POS + Vector2(0, -200), Color(1, 1, 0.7))
	if p_hp > 0 and p_hp < P_MAX * 0.3 and not rallied and PTree.skill("Rally") and tut < 0:
		rallied = true
		heal(15)
	if p_hp <= 0:
		p_hp = 0
		state = S.LOSE
		t = 0.0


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
		if state == S.E_TURN:
			for hs in strikes:
				if hs.held and not hs.done:
					release_hold(hs)
		if pending:
			pending = false
			tap_attack(press_t)
		if e_pending:
			e_pending = false
			if state == S.E_TURN:
				enemy_input(0.0)
		return

	touch_start = event.position
	touch_b = hb()
	swipe_done = false
	var p: Vector2 = event.position - origin()

	if state == S.CALIB:
		if cal_phase == 0:
			calib_tap()
		elif EARLY_BTN.has_point(p):
			vis = maxf(vis - 0.01, -0.1)  # ring lands before the kick: draw it later
		elif LATE_BTN.has_point(p):
			vis = minf(vis + 0.01, 0.3)
		elif DONE_BTN.has_point(p):
			save_sync()
		return
	if state == S.INTRO and from_world:
		if Game.foe == -1:
			start_tut()
		else:
			foe = Game.foe
			p_hp = P_MAX
			start_fight()
		return
	if state == S.INTRO:
		if TUT_BTN.has_point(p) or not tut_done:
			start_tut()
		else:
			reset()
		return
	if tut >= 0 and SKIP_BTN.has_point(p):
		end_tut()
		return
	if state == S.WIN and tut >= 0:
		if t > 0.8:
			end_tut()
		return
	if (state == S.WIN or state == S.LOSE) and t > 0.8:
		if state == S.LOSE and from_world and Game.resume.is_empty() and Game.foe >= 0:
			fall()
		elif state == S.LOSE:
			p_hp = P_MAX
			start_fight()  # retry this foe
		elif from_world:
			back_to_world()
		elif foe < ARENA - 1:
			foe += 1
			p_hp = mini(p_hp + 40, P_MAX)
			start_fight()
		else:
			reset()
		return

	if state != S.P_FLY:
		for i in blades.size():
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
		S.E_TURN:
			var ns = next_strike()
			if ns != null and ns.kind == "hold" and not ns.locked and absf(touch_b - ns.b) <= win(ns):
				ns.held = true
				play("clang", 0.7)
				return
			e_pending = true
			pend_age = 0.0


func on_swipe(d: Vector2) -> void:
	if pending and state == S.P_RING:
		pending = false
		if thrown != -1:
			tap_attack(press_t, "recall")  # any swipe pulls the blade back
		elif d.y < 0 and absf(d.y) > absf(d.x) and blades.size() > 1:
			tap_attack(press_t, "throw")
		else:
			tap_attack(press_t)
	elif e_pending and state == S.E_TURN:
		e_pending = false
		if absf(d.x) > absf(d.y):
			enemy_input(signf(d.x))
		else:
			enemy_input(0.0)


func speed() -> float:
	# Higher combo = slightly faster battle (harder) but more damage per hit.
	return (1.0 + 0.03 * mini(streak, 10)) * (1.12 if enraged else 1.0)


func calib_tap() -> void:
	var b := touch_b
	var off := (b - roundf(b)) * 60.0 / BPM / speed()  # seconds; + means you tapped after the heard kick
	cal_taps.append(off)
	if cal_taps.size() < CAL_N:
		return
	var v := cal_taps.slice(4)  # ignore the first taps while you find the beat
	v.sort()
	var med: float = (v[v.size() / 2 - 1] + v[v.size() / 2]) / 2.0
	cal_taps.clear()
	calib = clampf(audio_lat() + med, -0.1, 0.6)
	calibrated = true
	cal_phase = 1


func save_cfg() -> void:
	var cf := ConfigFile.new()
	cf.load("user://sync.cfg")
	if calibrated:
		cf.set_value("audio", "lat2", calib)
		cf.set_value("audio", "vis", vis)
	cf.set_value("game", "tut", tut_done)
	cf.save("user://sync.cfg")


func save_sync() -> void:
	save_cfg()
	if Game.foe == -3:
		back_to_world()
		return
	add_float("Synced: sound %d / picture %+d ms" % [int(calib * 1000), int(vis * 1000)], Vector2(360, 760), Color(0.6, 1, 0.7))
	state = S.INTRO


func audio_lat() -> float:
	# Live engine estimate is unreliable on web (changes between launches), so a
	# saved sync replaces it entirely rather than adding to it.
	return calib if calibrated else clampf(AudioServer.get_output_latency(), 0.0, 0.3)


func hb() -> float:
	# Beat position as the player HEARS it: trails mbeat by the audio output delay.
	var lat := audio_lat() + queued()
	return mbeat - lat * BPM / 60.0 * speed()


func queued() -> float:
	# Seconds of music written but not yet handed to the device.
	if gen_pb == null or stall > 0.5:
		return 0.0
	var q := (gen_len - gen_pb.get_frames_available()) / RATE - AudioServer.get_time_since_last_mix()
	return maxf(q, 0.0)


func vb() -> float:
	# Beat to DRAW: what you'll be hearing when this frame reaches your eyes.
	# Unlike hb() it doesn't include your touch delay, so visuals don't trail the sound.
	return mbeat - (audio_lat() + queued() - vis) * BPM / 60.0 * speed()


func music(delta: float) -> void:
	# Fill the generator; notes start on exact samples and the beat clock
	# advances with the audio actually produced, so it can't drift or wobble.
	var n := gen_pb.get_frames_available() if gen_pb != null else 0
	n -= gen_len - int(0.25 * RATE)  # keep ~250 ms queued so frame hitches never starve the audio (the clock accounts for it)
	if n > 0:
		stall = 0.0
	else:
		stall += delta
		if stall > 0.5:  # no audio device pulling: keep time silently
			n = int(delta * RATE)
			if n > 0:
				mix(n, false)
		return
	mix(n, true)


func mix(n: int, out: bool) -> PackedFloat32Array:
	var buf := PackedFloat32Array()
	buf.resize(n)
	var o := 0
	while o < n:
		var bpf := BPM / 60.0 * speed() / RATE
		var to_step := int(ceilf(((step + 1) / 4.0 - mbeat) / bpf))
		var seg := clampi(to_step, 0, n - o)
		for k in voices:
			var v: Array = voices[k]
			var d: PackedFloat32Array = v[0]
			var pos: float = v[1]
			var inc: float = v[2]
			var g: float = v[3]
			var last := d.size() - 1
			for i in seg:
				var j := int(pos)
				if j >= last:
					break
				buf[o + i] += d[j] * g
				pos += inc
			v[1] = pos
		o += seg
		mbeat += seg * bpf
		if to_step <= seg:
			step += 1
			seq()
	if out:
		var fr := PackedVector2Array()
		fr.resize(n)
		for i in n:
			var x: float = buf[i] / (1.0 + absf(buf[i]) * 0.35)  # soft limiter
			fr[i] = Vector2(x, x)
		gen_pb.push_buffer(fr)
	return buf


func seq() -> void:
	if state in [S.INTRO, S.WIN, S.LOSE]:
		return
	var s16 := step % 16
	if state == S.CALIB:
		if s16 % 4 == 0:
			note("kick")
		return
	var st := step - song0
	var sc: Array = song.scale
	var ch: int = song.chords[(st / 16) % song.chords.size()]
	var e_turn := state == S.E_TURN
	var hype := (streak >= 5 or broken_turns > 0) and state in [S.P_GAP, S.P_RING, S.P_FLY]
	var parts: Array = song.parts
	for pi in parts.size():
		var pt: Dictionary = parts[pi]
		var w: String = pt.get("w", "")
		if (w == "e" and not e_turn) or (w == "!e" and e_turn) or (w == "h" and not hype):
			continue
		var pat: String = pt.p
		var c := pat[st % pat.length()]
		if c == ".":
			continue
		var semi := 12 * int(pt.get("o", 0))
		if c != "x":
			var d := int(c) + (0 if pt.get("abs", false) else ch)
			semi += int(song.key) + int(sc[d % sc.size()]) + 12 * (d / sc.size())
		voices[pi] = [sfx["f_" + pt.i], 0.0, pow(2.0, semi / 12.0), float(pt.g)]


func note(k: String, semi := 0) -> void:
	voices[k] = [sfx["f_" + k], 0.0, pow(2.0, semi / 12.0), 0.35]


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
	var w: AudioStreamWAV = sfx.m_kick
	var f := PackedFloat32Array()
	f.resize(w.data.size() / 2)
	for i in f.size():
		f[i] = w.data.decode_s16(i * 2) / 32000.0
	sfx.f_kick = f
	build_instruments()
	sfx.miss = tone(0.12, func(x, k): return sin(x * TAU * lerpf(300, 200, k)) * (1 - k) * 0.35)


func pcm(dur: float, f: Callable) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		out[i] = clampf(f.call(i / RATE, float(i) / n), -1.0, 1.0)
	return out


func ks(hz: float, dur: float, damp: float) -> PackedFloat32Array:
	# Karplus-Strong plucked string.
	var per := int(RATE / hz)
	var buf := PackedFloat32Array()
	buf.resize(per)
	for i in per:
		buf[i] = randf_range(-1, 1)
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var prev := 0.0
	for i in n:
		var j := i % per
		var v := buf[j]
		out[i] = v * 0.6 * minf(1.0, (n - i) / 400.0)
		buf[j] = (v + prev) * 0.5 * damp
		prev = v
	return out


func build_instruments() -> void:
	# Pitched instruments are tuned to A (220 Hz, or 440/110/55 as noted); songs transpose them.
	sfx.f_harp = ks(220, 1.4, 0.998)
	sfx.f_pluck = ks(220, 0.35, 0.985)
	sfx.f_saron = pcm(1.1, func(x, k): return (sin(x * TAU * 440) * exp(-x * 4) + sin(x * TAU * 1214) * 0.45 * exp(-x * 9) + sin(x * TAU * 2376) * 0.2 * exp(-x * 16)) * minf(1.0, x * 400) * 0.6)
	sfx.f_bonang = pcm(0.5, func(x, k): return (sin(x * TAU * 440) + sin(x * TAU * 1320) * 0.3 + sin(x * TAU * 1804) * 0.2) * exp(-x * 8) * minf(1.0, x * 400) * 0.5)
	sfx.f_gong = pcm(2.6, func(x, k): return (sin(x * TAU * 55) + sin(x * TAU * 55.7) * 0.8 + sin(x * TAU * 128) * 0.3 * exp(-x * 2)) * exp(-x * 1.2) * minf(1.0, x * 60) * 0.45)
	sfx.f_kendang = pcm(0.22, func(x, k): return sin(TAU * (130 * x + 60 * (1 - exp(-x * 25)) / 25.0)) * exp(-x * 18) * 0.9 + randf_range(-1, 1) * exp(-x * 120) * 0.3)
	sfx.f_tak = pcm(0.08, func(x, k): return (sin(x * TAU * 420) * 0.6 + randf_range(-1, 1) * 0.5) * exp(-x * 60))
	sfx.f_bodhran = pcm(0.32, func(x, k): return sin(TAU * (55 * x + 45 * (1 - exp(-x * 20)) / 20.0)) * exp(-x * 11) + randf_range(-1, 1) * exp(-x * 80) * 0.25)
	sfx.f_taiko = pcm(0.7, func(x, k): return sin(TAU * (42 * x + 40 * (1 - exp(-x * 12)) / 12.0)) * exp(-x * 5) + randf_range(-1, 1) * exp(-x * 40) * 0.35)
	var sh := pcm(0.09, func(x, k): return randf_range(-1, 1) * pow(sin(k * PI), 2) * 0.5)
	for i in range(sh.size() - 1, 0, -1):
		sh[i] -= sh[i - 1] * 0.9   # brighten
	sfx.f_shaker = sh
	sfx.f_flute = pcm(0.5, func(x, k): return (sin(x * TAU * 440 + sin(x * TAU * 5.5) * minf(x * 4, 1) * 0.25) + sin(x * TAU * 880) * 0.12 + randf_range(-1, 1) * 0.04) * minf(1.0, x * 25) * minf(1.0, (1 - k) * 5) * 0.55)
	sfx.f_drone = pcm(2.5, func(x, k): return (sin(x * TAU * 110) + sin(x * TAU * 220) * 0.4 + sin(x * TAU * 330) * 0.2 + sin(x * TAU * 165) * 0.3) * minf(1.0, x * 5) * minf(1.0, (1 - k) * 4) * 0.4)
	sfx.f_brass = pcm(0.4, func(x, k):
		var v := 0.0
		var br: float = minf(1.0, x * 30) * (1 - k * 0.6)
		for h in range(1, 8):
			v += sin(x * TAU * 220 * h) / h * pow(br, h * 0.5)
		return v * minf(1.0, x * 60) * minf(1.0, (1 - k) * 6) * 0.45)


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
	draw_string(font, origin() + Vector2(0, H - 60), "build " + build_id, HORIZONTAL_ALIGNMENT_CENTER, W, 20, Color(1, 1, 1, 0.5))
	var o := origin() + Vector2(randf_range(-shake, shake), randf_range(-shake, shake))
	draw_set_transform(o)
	draw_rect(Rect2(0, 600, W, 380), Color(0.11, 0.14, 0.12))

	# Enemy
	var ep := ENEMY_POS
	var ec: Color = fd().col
	if enraged:
		ec = ec.lerp(Color(0.6, 0.05, 0.05), 0.4 + 0.2 * sin(t * 10.0))
	var h := vb()
	var ns = next_strike() if state == S.E_TURN else null
	if broken_turns > 0:
		ec = Color(0.35, 0.35, 0.45)
	elif lunge > 0.0:
		ec = Color(0.8, 0.45, 0.2) if lunge_fake else Color(0.9, 0.2, 0.2)
		ep.y += (25.0 if lunge_fake else 40.0) * lunge / 0.25
		ep.x += lunge_side * 70.0 * minf(lunge / 0.25, 1.0)
	elif ns != null and ns.b - h < 1.0:
		var wk := clampf(1.0 - (ns.b - h), 0, 1)
		ec = ec.lerp(Color(0.6, 0.1, 0.1), wk)
		ep.x += sin(t * 60.0) * 3.0 + ns.dir * 70.0 * wk  # winds up toward the attack side
	ep.y -= e_kb
	if e_flash > 0.0:
		ec = ec.lerp(Color(1, 1, 1), e_flash / 0.1)
	if ns != null and ns.kind == "unblock" and ns.b - h < 2.0:
		draw_arc(ep, 140 + sin(t * 20.0) * 8.0, 0, TAU, 48, Color(1, 0.15, 0.15, 0.8), 10)
	var sc: float = fd().get("sc", 1.0)
	draw_circle(ep, 110 * sc, ec)
	draw_circle(ep + Vector2(-60, -90) * sc, 30 * sc, ec)
	draw_circle(ep + Vector2(60, -90) * sc, 30 * sc, ec)
	if fd().get("cap", false):   # the red cap: darker as it dries
		draw_circle(ep + Vector2(0, -100), 48, Color(0.75, 0.05, 0.08).lerp(Color(0.35, 0.25, 0.22), cap_dry / 4.0))
	var eye := Color(0.5, 0.5, 0.6) if broken_turns > 0 else Color(1, 0.25, 0.1)
	var eyes: int = fd().get("eyes", 2)
	draw_circle(ep + Vector2(-38, -20) * sc, 12 * sc, eye if eyes >= 2 else Color(0.15, 0.05, 0.05))
	draw_circle(ep + Vector2(38, -20) * sc, 12 * sc, eye if eyes >= 1 else Color(0.15, 0.05, 0.05))
	txt(fd().name + ("  - BOSS" if fd().get("sc", 1.0) > 1.0 else "  - MINI-BOSS" if fd().boss else "  - ELITE" if fd().get("elite", false) else ""), Vector2(360, 196), 30, Color(0.9, 0.9, 0.95))
	bar(Rect2(160, 212, 400, 16), float(e_hp) / e_max, Color(0.85, 0.25, 0.25))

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

	# Rhythm lane: notes slide in from both sides and touch the circle on their beat
	var notes: Array = []  # [beat, color, shape]  shape 0 = yours, 1 = enemy, 2 = feint, 3 = unblockable
	if state in [S.P_GAP, S.P_RING, S.P_FLY]:
		for i in 4 - hit:
			notes.append([target + i, blades[blade].col, 0, 0.0, "", 0.0])
	elif state == S.E_TURN:
		for st in strikes:
			if not st.done:
				notes.append([st.b, Color(1, 0.55, 0.2) if st.fake else (Color(0.75, 0.4, 1) if st.kind == "pincer" else Color(1, 0.25, 0.25)), 2 if st.fake else (3 if st.kind == "unblock" else 1), st.dir, st.kind, st.len])
	if state in [S.P_GAP, S.P_RING, S.P_FLY, S.E_TURN]:
		var pulse := pow(1.0 - fmod(h + 10.0, 1.0), 3)  # thumps on each beat
		for sd in [-1.0, 1.0]:
			draw_line(HIT + Vector2(sd * R_TARGET, 0), Vector2(360 + sd * 360, HIT.y), Color(1, 1, 1, 0.12), 6)
		draw_arc(HIT, R_TARGET, 0, TAU, 64, Color(1, 1, 1, 0.35 + 0.4 * pulse), 4 + 5 * pulse)
		for nt in notes:
			var dd: float = nt[0] - h
			if nt[4] == "hold":  # a bar that runs from the press beat to the release beat
				var e: float = dd + nt[5]
				if e < 0.0 or dd > 2.0:
					continue
				for sd in [-1.0, 1.0]:
					var a0 := HIT + Vector2(sd * (R_TARGET + clampf(dd, 0, 2) * LANE_PX), 0)
					var a1 := HIT + Vector2(sd * (R_TARGET + clampf(e, 0, 2) * LANE_PX), 0)
					draw_line(a0, a1, Color(0.4, 0.7, 1, 0.85), 24)
					draw_circle(a0, 18, Color(0.55, 0.8, 1))
				continue
			if nt[4] == "delay":
				dd = vis_delay(dd)
			if dd < 0.0 or dd > 2.0:
				continue
			var fade := 1.0
			if nt[4] == "ghost":
				fade = clampf((dd - 0.9) / 0.4, 0.0, 1.0)
				if fade <= 0.0:
					continue
			# Enemy notes come only from the side the attack comes from (swipe toward it).
			for sd in ([-1.0, 1.0] if nt[2] == 0 or nt[3] == 0.0 else [nt[3]]):
				var np := HIT + Vector2(sd * (R_TARGET + dd * LANE_PX), 0)
				var c: Color = Color(nt[1], fade)
				match nt[2]:
					0:
						draw_circle(np, 14, c)
					1, 3:
						var z := 22.0 if nt[2] == 3 else 16.0
						draw_colored_polygon(PackedVector2Array([np + Vector2(0, -z), np + Vector2(z, 0), np + Vector2(0, z), np + Vector2(-z, 0)]), c)
						if nt[2] == 3:
							draw_polyline(PackedVector2Array([np + Vector2(0, -z - 6), np + Vector2(z + 6, 0), np + Vector2(0, z + 6), np + Vector2(-z - 6, 0), np + Vector2(0, -z - 6)]), Color(1, 1, 1), 3)
						if nt[3] == 0.0:
							continue  # pincer: no dodge arrow
						var ad: float = nt[3] * z * 0.6  # arrow = dodge direction
						draw_colored_polygon(PackedVector2Array([np + Vector2(ad, 0), np + Vector2(-ad * 0.6, -z * 0.5), np + Vector2(-ad * 0.6, z * 0.5)]), Color(1, 1, 1, fade))
					2:
						draw_polyline(PackedVector2Array([np + Vector2(0, -16), np + Vector2(16, 0), np + Vector2(0, 16), np + Vector2(-16, 0), np + Vector2(0, -16)]), c, 4)
		# Closing ring for the very next note
		if notes.size() > 0:
			var nt: Array = notes[0]
			var dd: float = nt[0] - h
			if nt[4] == "delay":
				dd = vis_delay(dd)
			if nt[4] == "hold":
				if dd < 1.0:
					txt("HOLD", HIT + Vector2(0, -130), 44, Color(0.55, 0.8, 1))
			elif nt[4] == "ghost":
				pass  # no ring: count it yourself
			elif state == S.P_RING or (state == S.E_TURN and dd <= 1.0 and dd > -0.3):
				var r := lerpf(R_TARGET, R_START, clampf(dd, 0.0, 1.0))
				var w := 14.0 if nt[2] == 3 else 8.0
				draw_arc(HIT, maxf(r, 8.0), 0, TAU, 64, Color(nt[1], 0.6 if nt[2] == 2 else 1.0), w)
				if nt[2] == 1 and nt[3] == 0.0:
					txt("TAP!", HIT + Vector2(0, -130), 44, Color(0.85, 0.6, 1))
				elif nt[2] in [1, 3]:
					txt("<<  SWIPE" if nt[3] < 0 else "SWIPE  >>", HIT + Vector2(nt[3] * 130, 12), 40, Color(1, 0.35, 0.35) if nt[2] == 3 else Color(1, 1, 1))
	var lodge := ENEMY_POS + Vector2(45, -30)
	if state == S.P_FLY:
		var k := clampf(t / FLY_TIME, 0, 1)
		var fb := thrown if fly_out else blade
		var a := ARTHUR_POS + Vector2(60, -60)
		var bp := a.lerp(lodge, k) if fly_out else lodge.lerp(a, k)
		for j in 4:  # trail
			var tk := clampf(k - j * 0.08, 0, 1)
			var tp := a.lerp(lodge, tk) if fly_out else lodge.lerp(a, tk)
			draw_circle(tp, 18 - j * 4, Color(blades[fb].col, 0.5 - j * 0.12))
		sword(bp, t * 40.0, blades[fb].col, 1.3)
	elif thrown != -1:
		draw_circle(lodge, 34 + sin(t * 8.0) * 4.0, Color(blades[thrown].col, 0.35))
		sword(lodge, -2.2, blades[thrown].col, 1.3)

	# Enemy slash sweeping in from the attack side
	if lunge > 0.0 and not lunge_fake:
		var sk := 1.0 - lunge / 0.25
		var x0 := 360.0 + lunge_side * 300.0
		var x1 := lerpf(x0, 360.0 - lunge_side * 200.0, sk)
		for sd in ([-1.0, 1.0] if lunge_side == 0.0 else [lunge_side]):
			x0 = 360.0 + sd * 300.0
			x1 = lerpf(x0, 360.0 - sd * 200.0, sk)
			draw_line(Vector2(x0, ARTHUR_POS.y - 60), Vector2(x1, ARTHUR_POS.y - 20), Color(1, 0.3, 0.3, 1.0 - sk), 10)

	# Arthur
	var ap := ARTHUR_POS
	if dodged_flash > 0.0:
		ap.x -= dodge_dir * 80.0 * (dodged_flash / 0.3)
	var bc: Color = blades[blade].col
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
				hint = "Tap as the ring lands  /  SWIPE to recall your blade"
			else:
				hint = "Tap as the ring lands  /  swipe UP to throw"
		S.E_TURN:
			if ns != null and ns.kind == "hold":
				hint = "HOLD: press on the beat, let go when the bar ends"
			elif ns != null and ns.kind == "pincer":
				hint = "Both sides: TAP to block (on the beat = PARRY)"
			elif ns != null and ns.kind == "unblock":
				hint = "Unblockable: SWIPE the arrow's way (can't parry)"
			else:
				hint = "SWIPE the arrow's way to dodge  /  tap ON the beat to PARRY"
	txt(hint, Vector2(360, 1040), 24, Color(0.7, 0.72, 0.8))

	# Blade bar
	for i in blades.size():
		var b: Dictionary = blades[i]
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
		txt(PERKS[i], Vector2(cx, r.position.y + 120), 18, Color(0.75, 0.77, 0.85), r.size.x)
		if b.el in weak:
			txt("WEAK x2", Vector2(cx, r.position.y + 22), 18, Color(1, 1, 1), r.size.x)
		for j in HEAT_MAX:  # heat pips: a full bar = dull blade
			var hc := Color(1, 0.3, 0.2) if heat[i] >= HEAT_MAX else Color(1, 0.6, 0.2)
			draw_rect(Rect2(r.position.x + 40 + j * 26, r.position.y + 128, 20, 6), hc if j < heat[i] else Color(1, 1, 1, 0.12))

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

	# Tutorial panel
	if tut >= 0 and tut < TUT.size():
		draw_rect(Rect2(20, 40, 560, 130), Color(0.1, 0.12, 0.2, 0.92))
		draw_rect(Rect2(20, 40, 560, 130), Color(0.6, 1, 0.7), false, 3)
		var tl: PackedStringArray = String(TUT[tut][2]).split("\n")
		for i in tl.size():
			txt(tl[i], Vector2(300, 82 + i * 36), 28, Color(1, 1, 1), 540)
		txt("Step %d/%d   %d / %d" % [tut + 1, TUT.size(), tut_n, TUT[tut][1]], Vector2(300, 158), 20, Color(0.6, 1, 0.7), 540)
		draw_rect(SKIP_BTN, Color(0.2, 0.22, 0.3))
		draw_rect(SKIP_BTN, Color(0.6, 0.65, 0.8), false, 3)
		txt("Skip", SKIP_BTN.get_center() + Vector2(0, 10), 28, Color(1, 1, 1))

	# Overlays
	var msg := ""
	match state:
		S.INTRO:
			msg = "8 BLADES\nbattle prototype\n\nTap to start"
			if from_world:
				msg = ("Training" if Game.foe == -1 else ENEMIES[Game.foe].name) + "\n\nTap to fight"
		S.CALIB:
			if cal_phase == 0:
				msg = "Sync 1/2: sound\n\nListen, then tap along\nwith the kick drum\n\n%d / %d%s" % [cal_taps.size(), CAL_N, ("   (%+d ms)" % int(cal_taps[-1] * 1000)) if cal_taps.size() > 0 else ""]
			else:
				msg = "Sync 2/2: picture\n\nDoes the ring close\nbefore or after the kick?\n\npicture %+d ms" % int(vis * 1000)
		S.WIN:
			if tut >= 0:
				msg = "Training complete!\n\nTap to " + ("continue" if from_world else "fight " + ENEMIES[0].name)
			elif from_world:
				award()
				msg = "%s defeated!\n%s\nTap to continue" % [fd().name, ("+%d Resonance\n" % got_res) if got_res > 0 else ""]
			elif foe < ARENA - 1:
				msg = "%s defeated!\n\nTap for the next foe" % fd().name
			else:
				msg = "Victory!\nAll foes defeated\n\nTap to play again"
		S.LOSE:
			msg = "Defeated\n\nTap to retry"
			if from_world and Game.resume.is_empty() and Game.foe >= 0:
				msg = "You fall...\n%s\nTap to wake at the campfire" % (("%d Resonance left behind\n" % Game.res) if Game.res > 0 else "")
	if msg != "":
		draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.7))
		var lines := msg.split("\n")
		if state == S.CALIB and cal_phase == 1:
			var f := fposmod(vb(), 1.0)
			draw_circle(Vector2(360, 300), 80, Color(1, 1, 1, maxf(0.0, 1.0 - f * 5.0)))
			draw_arc(Vector2(360, 300), 80, 0, TAU, 64, Color(1, 1, 1, 0.5), 3)
			draw_arc(Vector2(360, 300), 80 + 110 * (1.0 - f), 0, TAU, 64, Color(1, 0.8, 0.3), 6)
		for i in lines.size():
			txt(lines[i], Vector2(360, 520 + i * 56), 44 if i == 0 else 30, Color(1, 1, 1))
		if state == S.CALIB and cal_phase == 1:
			for b in [[EARLY_BTN, "Before kick"], [LATE_BTN, "After kick"], [DONE_BTN, "Done"]]:
				draw_rect(b[0], Color(0.2, 0.22, 0.3))
				draw_rect(b[0], Color(0.6, 0.65, 0.8), false, 3)
				txt(b[1], b[0].get_center() + Vector2(0, 10), 30, Color(1, 1, 1))
		if state == S.INTRO and not from_world:
			draw_rect(TUT_BTN, Color(0.2, 0.22, 0.3))
			draw_rect(TUT_BTN, Color(0.6, 0.65, 0.8), false, 3)
			txt("Training", TUT_BTN.get_center() + Vector2(0, 10), 28, Color(1, 1, 1))


func vis_delay(dd: float) -> float:
	# Delayed strike: the note runs half a beat ahead, then stalls before landing on its beat.
	if dd > 1.0:
		return dd - 0.5
	return 0.5 if dd > 0.5 else dd
