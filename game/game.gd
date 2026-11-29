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


static func save() -> void:
	var cf := ConfigFile.new()
	cf.set_value("story", "flags", flags)
	cf.set_value("story", "map", map)
	cf.set_value("story", "defeated", defeated)
	cf.set_value("story", "spawn", spawn)
	cf.save("user://save.cfg")
