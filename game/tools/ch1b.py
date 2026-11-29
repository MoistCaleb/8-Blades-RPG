#!/usr/bin/env python3
"""Chapter 1, second half: the march on Camelot, the false king, and the boat east.
Run from game/ after tools/ch1.py:  python3 tools/ch1b.py   (deterministic)"""
import json, random

W, H = 31, 100
rnd = random.Random(1917)
g = [['.'] * W for _ in range(H)]

def put(x, y, ch):
    if 0 <= x < W and 0 <= y < H:
        g[y][x] = ch

def box(x0, y0, x1, y1, ch):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            put(x, y, ch)

# Siege camp (y 84-99): Hollin's tents south of the walls.
for y in range(84, 100):
    put(0, y, "T"); put(W - 1, y, "T")
for (x, y) in [(3, 89), (22, 89), (3, 95), (22, 95)]:
    box(x, y, x + 4, y + 2, "H")
for y in range(84, 100):
    for x in range(W):
        if g[y][x] == "." and rnd.random() < 0.04 and not 11 <= x <= 19:
            g[y][x] = "T"
box(14, 81, 16, 99, ",")

# Outer wall (y 82) with the main gate.
box(0, 82, W - 1, 82, "X")
box(14, 82, 16, 82, ",")

# Lower town (y 47-81): cobbled streets, houses, the market square.
box(0, 47, W - 1, 81, "#")
box(1, 47, W - 2, 81, ",")
blocks = [(2, 76, 12, 79), (18, 76, 28, 79), (2, 68, 12, 72), (18, 68, 28, 72),
          (2, 49, 12, 52), (18, 49, 28, 52)]
for x0, y0, x1, y1 in blocks:   # rows of houses with alleys between
    x = x0
    while x <= x1:
        w = rnd.randint(3, 4)
        box(x, y0, min(x + w - 1, x1), y1, "H")
        x += w + 1
box(5, 56, 25, 65, "_")          # market square
put(15, 60, "O")                 # the well
box(21, 56, 25, 60, "X")         # chapel
box(14, 47, 16, 81, ",")

# Inner wall (y 46) and the bailey (y 36-45).
box(0, 46, W - 1, 46, "X")
box(14, 46, 16, 46, ",")
box(0, 36, W - 1, 45, "#")
box(2, 36, W - 3, 45, ".")
for y in range(36, 46):
    for x in range(2, W - 2):
        if not 13 <= x <= 17 and rnd.random() < 0.05:
            put(x, y, "T")
box(14, 36, 16, 45, ",")

# The keep (y 0-35): the great hall, a red carpet to the throne.
box(0, 0, W - 1, 35, "D")
box(6, 2, 24, 34, "d")
box(14, 35, 16, 35, "d")
box(14, 4, 16, 34, "r")
box(12, 1, 18, 3, "d")
put(15, 2, "t")
for y in range(6, 33, 4):
    put(9, y, "D"); put(21, y, "D")
tiles = ["".join(r) for r in g]

npcs = {}
def foe(id, f, x, y, patrol="", ambush=0, d="down"):
    ch = {3: "rebel", 4: "rebel", 5: "rebel", 6: "captain", 14: "royal"}[f]
    n = {"char": ch, "at": [x, y], "foe": f, "dir": d}
    if patrol:
        n["patrol"] = patrol
    if ambush:
        n["ambush"] = ambush
        n["hidden"] = True
    npcs[id] = n
ROYAL = 14
# Gate and lower town
foe("k_g1", 6, 15, 79, patrol="LLLRRR", d="left"); npcs["k_g1"]["show"] = "!gate_open"
foe("k_t1", 3, 7, 74, patrol="RRRRRRLLLLLL", d="right")
foe("k_t2", 5, 13, 73, ambush=2)
foe("k_t3", ROYAL, 24, 74, patrol="LLLLLRRRRR", d="left")
foe("k_t4", 4, 17, 67, ambush=3)
foe("k_t5", ROYAL, 8, 63, patrol="RRRRRLLLLL", d="right")
foe("k_t6", 5, 4, 57, ambush=2)
foe("k_t7", 4, 26, 64, ambush=2)
foe("k_t8", ROYAL, 22, 54, patrol="LLLLLLRRRRRR", d="left")
foe("k_t9", 3, 8, 54, patrol="RRRRLLLL", d="right")
# Bailey
foe("k_b1", ROYAL, 8, 40, patrol="RRRRRLLLLL", d="right")
foe("k_b2", 6, 22, 38, patrol="LLLLRRRR", d="left")
npcs["k_b1"]["show"] = npcs["k_b2"]["show"] = "!merlin_back"
# Great hall
foe("k_h1", ROYAL, 11, 28, ambush=2)
foe("k_h2", ROYAL, 19, 22, ambush=2)
foe("k_h3", 6, 15, 16, patrol="LLLLRRRRRRRRLLLL", d="left")
foe("k_h4", ROYAL, 11, 12, ambush=2)

npcs["fire_k1"] = {"char": "fire", "at": [10, 93], "talk": "rest"}
npcs["fire_k2"] = {"char": "fire", "at": [11, 40], "talk": "rest"}
npcs["general"] = {"char": "general", "at": [17, 91], "dir": "down", "talk": "n_gen_camp", "show": "!gate_open"}
npcs["sold1"] = {"char": "guard", "at": [12, 87], "dir": "up", "talk": "n_sold1", "show": "!gate_open"}
npcs["sold2"] = {"char": "guard", "at": [19, 96], "dir": "left", "talk": "n_sold2"}
npcs["sold3"] = {"char": "guard", "at": [13, 80], "dir": "up", "talk": "n_sold3", "show": "gate_open"}
npcs["gen2"] = {"char": "general", "at": [17, 80], "dir": "up", "talk": "n_gen_gate", "show": "gate_open"}
npcs["bknight"] = {"char": "bknight", "at": [15, 58], "hidden": True}
npcs["merlin"] = {"char": "merlin", "at": [12, 39], "talk": "n_merlin_k", "show": "merlin_back"}
npcs["vort"] = {"char": "vort", "at": [15, 3], "dir": "down", "show": "!beat_vort"}

regions = [
    {"y": [83, 99], "name": "The Siege Camp", "amb": "wind"},
    {"y": [47, 82], "name": "Lower Camelot", "amb": "wind", "tint": "#30201810"},
    {"y": [36, 46], "name": "The Inner Bailey", "amb": "wind"},
    {"y": [0, 35], "name": "The Great Hall", "tint": "#20101840", "amb": "wind"},
]
triggers = [
    {"y": 84, "scene": "gate", "if": "!gate_open"},
    {"y": 62, "scene": "bknight", "if": "!beat_bknight"},
    {"y": 44, "scene": "merlin_back", "if": "!merlin_back"},
    {"y": 9, "scene": "throne", "if": "!beat_vort"},
]

harbor = ["~~~~~~~~~~~~~", "~~~~~~~~~~~~~", "~~~~~~~~~~~~~", "~~~~~~~~~~~~~", "~~~~~~pp~~~~~",
          "~~~~~~pp~~~~~", "~~~~~~pp~~~~~", "_____,pp,_____", "^^^^^,,,,^^^^", "^^^^^^^^^^^^^"]

S = {}
def say(who, text, face=""):
    c = {"say": who, "text": text}
    if face:
        c["face"] = face
    return c

S["camelot_start"] = [
    {"fade": "out", "t": 0}, {"map": "camelot", "at": [15, 97], "dir": "up"}, {"give": "player", "item": "blade"},
    {"fade": "in", "t": 1.5}, {"loc": "Camelot"},
    {"cam": [15, 82]}, {"wait": 1.0},
    say("player", "Camelot. I was born behind those walls and I don't remember a stone of it."),
    {"cam": "player"},
    say("general", "Rest at the fire if you need it. When you're ready, walk to the gate. We'll be right behind you."),
    {"hint": "Merlin is still away: the fire banks Resonance, but his tree waits for him."},
    {"save": True},
]
S["n_gen_camp"] = [say("general", "The gate captain is one of Vortigern's red sashes. Break him and the gate is ours.")]
S["n_sold1"] = [say("sold1", "Never thought I'd see Camelot's walls again. Bigger than I remember. Uglier too.")]
S["n_sold2"] = [say("sold2", "My da was a baker on the market square. If the oven's still there, I'm getting it back.")]
S["n_sold3"] = [say("sold3", "We'll hold the gate. Go, my king!")]
S["n_gen_gate"] = [say("general", "The keep's straight up the main street. The market's crawling with his guard. Watch the alleys.")]
S["gate"] = [
    {"cam": [15, 81]}, {"place": "general", "at": [16, 86], "dir": "up"}, {"place": "sold1", "at": [14, 86], "dir": "up"},
    say("general", "HOLLIN! FOR THE TRUE KING!", "angry"), {"shake": 0.6}, {"sfx": "thud"},
    {"walk": "k_g1", "path": "DDD", "spd": 1.5},
    say("player", "Your captain first. Then your gate."),
    {"battle": 6, "flag": "beat_gatecap"},
    {"hide": "k_g1"}, {"set": "gate_open"}, {"flash": 0.4, "col": "#fff2b0"},
    {"hide": "general"}, {"hide": "sold1"}, {"place": "gen2", "at": [17, 80], "dir": "up"}, {"place": "sold3", "at": [13, 80], "dir": "up"},
    {"cam": "player"},
    say("general", "The gate is ours! Go on, Arthur, we'll hold it behind you!"),
    {"loc": "Lower Camelot"}, {"save": True},
]
S["bknight"] = [
    {"cam": [15, 58]}, {"place": "bknight", "at": [15, 58], "dir": "down"}, {"sfx": "thud"}, {"wait": 0.5},
    say("bknight", "The market is closed, boy. By order of the king."),
    say("player", "The king is standing in front of you."),
    say("bknight", "Then you'll die a king. That's more than most get.", "angry"),
    {"battle": 15, "flag": "beat_bknight"},
    {"cam": [15, 58]}, {"fall": "bknight"}, {"wait": 0.6},
    say("bknight", "...That light. Uther's light. He said it drowned with Uther.", "sad"),
    {"hide": "bknight"}, {"cam": "player"},
    say("player", "Nothing drowned. It was waiting."),
    {"save": True},
]
S["merlin_back"] = [
    {"cam": [15, 42]}, {"place": "k_b1", "at": [12, 41], "dir": "down"}, {"place": "k_b2", "at": [18, 41], "dir": "down"},
    say("k_b1", "There he is! The sword-boy! Take him!"),
    {"place": "merlin", "at": [15, 37], "dir": "down"}, {"unset": "merlin_away"}, {"set": "merlin_back"},
    {"bolt": "merlin", "at": "k_b1", "t": 0.5}, {"bolt": "merlin", "at": "k_b2", "t": 0.5},
    {"flash": 0.5, "col": "#9fd8ff", "shake": 0.6}, {"fall": "k_b1"}, {"fall": "k_b2"}, {"wait": 0.6},
    {"hide": "k_b1"}, {"hide": "k_b2"},
    say("merlin", "I said I'd find you before the next storm. I am, technically, the storm.", "happy"),
    say("player", "Merlin! You missed a whole siege."),
    say("merlin", "I missed the boring half. The books had a name for that whisper, by the way. Later. Kings first."),
    {"walk": "merlin", "path": "DDLLL"}, {"turn": "merlin", "dir": "right"},
    {"cam": "player"},
    {"hint": "Merlin is back. Rest at the fire to open his tree before the keep."},
    {"save": True},
]
S["n_merlin_k"] = [say("merlin", "The keep's door is open. Vortigern wants you to walk in. Let's not disappoint him."),
                   say("merlin", "Spend what you've banked first. You'll want every scrap of it.")]
S["throne"] = [
    {"cam": [15, 4]}, {"wait": 0.8},
    say("vort", "Uther's whelp. I wondered which of the old songs would come knocking first."),
    say("vort", "Sixteen years I've worn this crown. Sixteen years this country ate from my hand."),
    say("player", "It ate because you starved it first. Get off my father's throne."),
    say("vort", "Your father's? Your father lost it. I only picked it up.", "angry"),
    {"walk": "vort", "path": "DD", "spd": 0.8},
    {"battle": 16, "flag": "beat_vort"},
    {"cam": [15, 4]}, {"fall": "vort"}, {"wait": 0.8},
    say("vort", "...Fine. Sit on it, then. See how long it holds you."),
    {"hide": "vort"}, {"shake": 0.4}, {"wait": 0.8},
    {"place": "merlin", "at": [13, 8], "dir": "up"},
    say("merlin", "Well? It's only a chair, Arthur. A very important chair."),
    {"fade": "out", "t": 1.0}, {"place": "player", "at": [15, 2], "dir": "down"}, {"cam": [15, 4]},
    {"place": "gen2", "at": [17, 7], "dir": "up"}, {"place": "sold3", "at": [12, 7], "dir": "up"},
    {"fade": "in", "t": 1.2}, {"flash": 0.6, "col": "#fff2b0", "snd": "chime"},
    {"caption": "Arthur, son of Uther.\nKing of Britannia.", "big": True, "t": 3.5},
    say("gen2", "Long live the king!"), {"shake": 0.5},
    {"set": "crowned"}, {"save": True},
    {"wait": 0.8},
    say("player", "Bedivere. I can't stay."),
    say("gen2", "My king?"),
    say("player", "Excalibur is one blade. There are others, and someone else is looking for them. I felt him at the lake."),
    say("merlin", "Seven more, if the old books can count. Each in a different land, each with a keeper.", "sad"),
    say("player", "Britannia needs someone who knows how to hold a line. Hold it for me until I'm back."),
    say("gen2", "...Your father said nearly the same thing, once. I'll keep her safe. Go find your blades."),
    {"fade": "out", "t": 1.5}, {"goto": "harbor"},
]
S["harbor"] = [
    {"map": "harbor", "at": [6, 7], "dir": "up"}, {"give": "player", "item": "blade"}, {"place": "merlin", "at": [5, 7], "dir": "up"},
    {"place": "general", "at": [8, 7], "dir": "up"}, {"place": "boat", "at": [6, 3]},
    {"fade": "in", "t": 1.5}, {"loc": "Camelot Harbor"},
    say("merlin", "East. Across the sea, and then a long way further. Bring a coat."),
    say("general", "The tide's turning. Go, before I start saying sentimental things."),
    {"walk": "player", "path": "UU"}, {"hide": "player"}, {"walk": "merlin", "path": "RUU"}, {"hide": "merlin"},
    {"sfx": "pop"}, {"wait": 0.5},
    {"walk": "boat", "path": "UUU", "spd": 0.4}, {"wait": 0.8},
    {"turn": "general", "dir": "up"}, say("general", "Long live the king."),
    {"fade": "out", "t": 2.5}, {"set": "ch1_done"}, {"save": True},
    {"caption": "End of Chapter 1.\nThe next blade waits across the sea.", "t": 5.0},
]

d = json.load(open("story.json"))
d["chars"].update({
    "royal": {"name": "Royal Guard", "col": "#4a5a78"},
    "bknight": {"name": "The Black Knight", "col": "#151518", "glow": "#802020"},
    "vort": {"name": "Vortigern", "col": "#5a1e4a", "glow": "#ffd040"},
    "general": {"name": "General Bedivere", "col": "#3a5a3a"},
    "boat": {"name": "", "col": "#6a4a2a", "kind": "boat"},
})
d["maps"]["camelot"] = {"player": "arthur", "bg": "#1a1a1c", "amb": "wind", "tiles": tiles, "npcs": npcs,
                        "triggers": triggers, "regions": regions, "start": [15, 97]}
d["maps"]["harbor"] = {"player": "arthur", "bg": "#20303a", "amb": "water", "tiles": harbor,
                       "regions": [{"y": [0, 9], "name": "Camelot Harbor"}],
                       "npcs": {"merlin": {"at": [5, 7], "hidden": True}, "general": {"at": [8, 7], "hidden": True},
                                "boat": {"at": [6, 3], "hidden": True}},
                       "restart": [{"if": "!ch1_done", "scene": "harbor"}]}
d["scenes"].update(S)
open("story.json", "w").write(json.dumps(d, indent=1, ensure_ascii=False))
print("camelot", W, "x", H)
