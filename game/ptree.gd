class_name PTree
# Merlin's player tree (the wheel) and the Resonance economy. Rules from the design doc:
# paths = spokes bought from the hub out; a capstone opens a new path; directions (lifetime milestones)
# open a path's side so its stat nodes can be bought. Effects are adapted to the rhythm battles.

const STATS := ["Strength", "Poise", "Vitality", "Fortune", "Resonance", "Endurance", "Flow", "Agility"]
const REGION := ["Juggernaut", "Juggernaut", "Survivor", "Survivor", "Mystic", "Mystic", "Duelist", "Duelist"]
const SKILLS := [
	[["Heavy hand", "Your 4th (heavy) hit deals +15% damage."], ["Breaker", "Enemy shields start 1 lower (min 3)."], ["Hard return", "Recall hits deal +40% damage."], ["Crushing blow", "Broken (stunned) enemies take +25% damage."], ["Rending throw", "Throws chip 1 more shield."], ["Earthshaker", "A PERFECT 4th hit sends a shockwave: +50% damage and 1 shield chip."]],
	[["Steady", "The first hit you take each enemy turn doesn't reset your streak."], ["Iron stance", "Take 10% less damage."], ["Shrug it off", "After a hit, further hits that turn deal 30% less."], ["Grudge", "If you were hit last enemy turn, your first hit deals +20%."], ["Rooted", "Unblockable attacks deal 30% less."], ["Unbreakable", "Doubles the damage cut from your Poise stat."]],
	[["Second helping", "Parries heal 2 HP."], ["Deep breath", "Heal 3 HP at the start of each of your turns."], ["Last stand", "Below 25% health, take 15% less damage."], ["Mend", "A PERFECT 4th hit heals 5% of max health."], ["Spoils of war", "Breaking a shield heals 10% of max health."], ["Second Wind", "Once per rest, a killing blow leaves Arthur at 1 HP."]],
	[["Scavenger", "Regular foes drop +10% Resonance."], ["Tight grip", "On death, keep 10% of carried Resonance; the rest drops."], ["Elite hunter", "Elites drop +25% Resonance, outside the Fortune cap."], ["Long memory", "Dropped Resonance survives one extra death."], ["Hoard", "Kills add +10% to the lifetime Resonance counter only."], ["Bounty", "Each PERFECT 4th hit adds 3% of the foe's Resonance, outside the cap."]],
	[["Attunement", "Parries deal +25% damage."], ["Overflow", "A PERFECT 4th hit adds +1 to your streak."], ["Resonant strike", "Parry chains deal +50% damage."], ["Swift cast", "The parry window is 15% wider."], ["Shatter", "Parries chip 1 shield."], ["Echo", "Breaking a shield stuns for 3 turns instead of 2."]],
	[["Second breath", "Dodge windows are 10% wider."], ["Light step", "Dodging too early no longer resets your streak."], ["Catch your breath", "Catching a recalled blade heals 5 HP."], ["Momentum", "Each PERFECT hit heals 1 HP."], ["Rally", "The first time you fall below 30% each fight, heal 15 HP."], ["Tireless", "A dodge right on the beat also strikes back like a parry."]],
	[["Quick hands", "Mid-combo blade switches deal +15% damage."], ["Blade dash", "Recall hits chip 1 more shield."], ["Short leash", "Throws deal +20% damage."], ["Hand-off", "Switch hits chip 1 more shield."], ["Cutting path", "Switch hits heal 2 HP."], ["Eightfold", "Using every blade you own in one 4-hit chain bursts for 30 damage."]],
	[["Light feet", "Your GOOD timing window is 10% wider."], ["Long arm", "Throws deal +25% damage."], ["Second blade", "Throws chip 1 more shield."], ["Third blade", "Recalls deal +15% damage."], ["Read the blade", "After dodging every attack in a turn, your first hit deals +30%."], ["Storm of Blades", "Throws strike twice (the second for 50%)."]],
]
const CAP_COST := 75000
const DIR_AT := [15000, 100000, 220000, 400000, 545000, 700000, 850000, 1000000, 1150000, 1350000, 1650000, 1950000, 2250000, 2550000, 3000000, 3500000]
# Node ids: skills s*5+r (0-39), capstones 40+s, stat nodes 48+g*6+j (j: 0/1 = ring 2/3 middle,
# 2/3 = ring 4 near g / near g+1, 4/5 = ring 5 near g / near g+1), gap g between spokes g and g+1.


static func skill(name: String) -> bool:
	for s in 8:
		for r in 6:
			if SKILLS[s][r][0] == name:
				return Game.owned.has(s * 5 + r if r < 5 else 40 + s)
	return false


static func ring_of(id: int) -> int:
	if id < 40:
		return id % 5
	if id < 48:
		return 5
	return [1, 2, 3, 3, 4, 4][(id - 48) % 6]


static func stat_gain(id: int) -> Array:
	# [[stat, amount], ...]
	var g := (id - 48) / 6
	var j := (id - 48) % 6
	var h := (g + 1) % 8
	if j < 2:
		return [[g, 1], [h, 1]]
	return [[g, 2], [h, 1]] if j % 2 == 0 else [[g, 1], [h, 2]]


static func stats() -> Array:
	var v := [0, 0, 0, 0, 0, 0, 0, 0]
	for id in Game.owned:
		if int(id) >= 48:
			for sg in stat_gain(int(id)):
				v[sg[0]] += sg[1]
	return v


static func stat(name: String) -> int:
	return stats()[STATS.find(name)]


static func node_name(id: int) -> String:
	if id < 40:
		return SKILLS[id / 5][id % 5][0]
	if id < 48:
		return SKILLS[id - 40][5][0]
	var parts := []
	for sg in stat_gain(id):
		parts.append("+%d %s" % [sg[1], STATS[sg[0]]])
	return " · ".join(parts)


static func node_desc(id: int) -> String:
	if id < 40:
		return SKILLS[id / 5][id % 5][1]
	if id < 48:
		return SKILLS[id - 40][5][1]
	var parts := []
	for sg in stat_gain(id):
		parts.append("%s: %s per point." % [STATS[sg[0]], STAT_INFO[sg[0]]])
	return " ".join(parts)


const STAT_INFO := ["+4% heavy (4th) hit damage", "1.5% less damage taken", "+5% max health", "+3.125% Resonance from foes",
	"+4% parry damage", "+1.5% wider dodge windows", "+1.5% blade-switch damage", "+2% damage on hits 1-3, +1% dodge window"]


static func regular_owned() -> int:
	var n := 0
	for id in Game.owned:
		if int(id) < 40 or int(id) >= 48:
			n += 1
	return n


static func cost(id: int) -> int:
	if id >= 40 and id < 48:
		return CAP_COST
	var n := regular_owned()
	if n < 63:
		return 10000 + 185 * n
	if n < 79:
		return 25000 + 4850 * (n - 63)
	return 100000


static func dirs_earned() -> int:
	var n := 0
	for m in DIR_AT:
		if Game.life >= m:
			n += 1
	return n


static func dirs_free() -> int:
	return dirs_earned() - Game.sides.size()


static func capstones() -> int:
	var n := 0
	for s in 8:
		if Game.owned.has(40 + s):
			n += 1
	return n


static func path_open(s: int) -> bool:
	return Game.owned.has(s * 5)


static func paths() -> int:
	var n := 0
	for s in 8:
		if path_open(s):
			n += 1
	return n


static func side_needed(id: int) -> String:
	# For a stat node: the side ("s:L"/"s:R") that would let an owned path reach it, or "" if none could.
	var g := (id - 48) / 6
	var j := (id - 48) % 6
	var h := (g + 1) % 8
	var r := ring_of(id)
	var opts := []
	if j < 2 or j % 2 == 0:
		opts.append([g, "%d:R" % g])
	if j < 2 or j % 2 == 1:
		opts.append([h, "%d:L" % h])
	for o in opts:
		if Game.owned.has(o[0] * 5 + r) and Game.sides.has(o[1]):
			return "ok"
	for o in opts:
		if Game.owned.has(o[0] * 5 + r):
			return o[1]
	return ""


static func why_locked(id: int) -> String:
	# "" = can be bought now (ignoring cost).
	if Game.owned.has(id):
		return "Owned"
	if id < 40:
		var s := id / 5
		var r := id % 5
		if r == 0:
			if paths() >= 1 + capstones():
				return "Own a capstone to start a new path"
			return ""
		return "" if Game.owned.has(id - 1) else "Buy the node before it on this spoke"
	if id < 48:
		return "" if Game.owned.has((id - 40) * 5 + 4) else "Own all 5 skills on this spoke"
	var sn := side_needed(id)
	if sn == "ok":
		return ""
	if sn == "":
		return "Reach this ring on a neighbouring path"
	return "Side closed: spend a direction to open it"


static func can_buy(id: int) -> bool:
	return why_locked(id) == "" and Game.res + Game.bank >= cost(id)


static func buy(id: int) -> void:
	var c := cost(id)
	var from_carry: int = mini(c, Game.res)
	Game.res -= from_carry
	Game.bank -= c - from_carry
	Game.spent += c
	Game.owned[id] = true
	Game.save()


static func open_side(id: int) -> void:
	var sn := side_needed(id)
	if sn != "" and sn != "ok" and dirs_free() > 0:
		Game.sides.append(sn)
		Game.save()


static func respec() -> void:
	Game.bank += Game.spent
	Game.spent = 0
	Game.owned = {}
	Game.sides = []
	Game.save()


# ---------- Resonance ----------

static func gain(base: int, elite := false, regular := false) -> int:
	var f := 1.0 + 0.03125 * stat("Fortune")
	if regular and skill("Scavenger"):
		f += 0.1
	var amt := int(round(base * f))
	if elite and skill("Elite hunter"):
		amt += int(round(base * 0.25))
	Game.res += amt
	Game.life += amt + (int(round(amt * 0.1)) if skill("Hoard") else 0)
	Game.save()
	return amt


static func die(map: String, tile: Vector2i) -> void:
	# Souls rules: carried Resonance drops where Arthur fell; an unrecovered older drop is lost.
	var keep := int(Game.res * 0.1) if skill("Tight grip") else 0
	var lost := Game.res - keep
	if not Game.drop.is_empty() and skill("Long memory") and int(Game.drop.get("lives", 0)) < 1:
		lost += int(Game.drop.amt)   # merged into the new drop, survives one more death
		Game.drop = {"map": map, "x": tile.x, "y": tile.y, "amt": lost, "lives": 1}
	else:
		Game.drop = {"map": map, "x": tile.x, "y": tile.y, "amt": lost, "lives": 0} if lost > 0 else {}
	Game.res = keep
	Game.save()
