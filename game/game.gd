class_name Game
# State shared between the world and battle scenes (static: survives scene changes).

static var flags := {}
static var pos := Vector2i(-1, -1)       # player tile when leaving the world
static var npc_pos := {}                 # id -> Vector2i
static var resume := {}                  # {"scene": id, "i": step} to continue after a battle
static var foe := -2                     # battle request: -1 training, >=0 enemy index, -2 none
static var loaded := false
static var booted := false               # title screen dismissed this launch
static var map := ""                     # current overworld map id
static var defeated := {}                # map enemy id -> true (cleared by resting at a campfire)
static var spawn := []                   # [x, y] saved at the last campfire (big maps)
static var res := 0                      # carried Resonance (dropped on death)
static var bank := 0                     # banked at a campfire jar (safe)
static var life := 0                     # lifetime Resonance earned (directions)
static var spent := 0                    # spent on the player tree (refunded by respec)
static var owned := {}                   # player tree node id -> true
static var sides := []                   # opened path sides "s:L" / "s:R"
static var drop := {}                    # {map, x, y, amt, lives} Resonance left where Arthur fell
static var sw_used := false              # Second Wind used since the last rest


static func load_save() -> void:
	if loaded:
		return
	loaded = true
	var cf := ConfigFile.new()
	if cf.load("user://save.cfg") == OK:
		flags = cf.get_value("story", "flags", {})
		map = cf.get_value("story", "map", "")
		defeated = cf.get_value("story", "defeated", {})
		spawn = cf.get_value("story", "spawn", [])
		res = cf.get_value("res", "res", 0)
		bank = cf.get_value("res", "bank", 0)
		life = cf.get_value("res", "life", 0)
		spent = cf.get_value("res", "spent", 0)
		owned = cf.get_value("res", "owned", {})
		sides = cf.get_value("res", "sides", [])
		drop = cf.get_value("res", "drop", {})
		sw_used = cf.get_value("res", "sw_used", false)


static func save() -> void:
	var cf := ConfigFile.new()
	cf.set_value("story", "flags", flags)
	cf.set_value("story", "map", map)
	cf.set_value("story", "defeated", defeated)
	cf.set_value("story", "spawn", spawn)
	cf.set_value("res", "res", res)
	cf.set_value("res", "bank", bank)
	cf.set_value("res", "life", life)
	cf.set_value("res", "spent", spent)
	cf.set_value("res", "owned", owned)
	cf.set_value("res", "sides", sides)
	cf.set_value("res", "drop", drop)
	cf.set_value("res", "sw_used", sw_used)
	cf.save("user://save.cfg")
