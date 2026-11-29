class_name Dialogue
extends Node2D
# Bottom-of-screen text box with a face portrait and typewriter text.
# Portraits load from res://art/faces/<id>_<face>.png (48x48, drawn at 3x); otherwise a placeholder face.

signal done

const BOX := Rect2(16, 990, 688, 270)
const PORT := Rect2(40, 1040, 144, 144)
const CPS := 45.0   # characters per second

var active := false
var who := ""
var who_id := ""
var face := "neutral"
var col := Color.GRAY
var text := ""
var shown := 0.0
var blink := 0.0
var font: Font
var tex_cache := {}


func _ready() -> void:
	font = ThemeDB.fallback_font
	z_index = 10


func show_line(name_: String, id: String, face_: String, text_: String, col_: Color) -> void:
	who = name_
	who_id = id
	face = face_ if face_ != "" else "neutral"
	text = text_
	col = col_
	shown = 0.0
	active = true
	queue_redraw()


func tap() -> void:
	if shown < text.length():
		shown = text.length()
	else:
		active = false
		queue_redraw()
		done.emit()


func _process(delta: float) -> void:
	if not active:
		return
	shown = minf(shown + delta * CPS, text.length())
	blink += delta
	queue_redraw()


func face_tex(id: String, f: String) -> Texture2D:
	var k := "%s_%s" % [id, f]
	if not tex_cache.has(k):
		var p := "res://art/faces/%s.png" % k
		tex_cache[k] = load(p) if ResourceLoader.exists(p) else null
	return tex_cache[k]


func _draw() -> void:
	if not active:
		return
	var vs := get_viewport_rect().size
	draw_set_transform(Vector2((vs.x - 720.0) / 2.0, (vs.y - 1280.0) / 2.0))
	var ink := Color(0.12, 0.1, 0.14)
	var paper := Color(0.96, 0.94, 0.88)
	draw_rect(BOX, ink)
	draw_rect(BOX.grow(-6), paper)
	draw_rect(BOX.grow(-12), Color(0.75, 0.72, 0.66), false, 4)
	var tx := 44.0
	if who_id != "":
		tx = 208.0
		draw_rect(PORT.grow(4), ink)
		var tex := face_tex(who_id, face)
		if tex:
			draw_texture_rect(tex, PORT, false)
		else:
			draw_face(PORT)
	if who != "":
		var nw := font.get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x + 40
		var nr := Rect2(BOX.position.x + 20, BOX.position.y - 46, nw, 56)
		draw_rect(nr, ink)
		draw_rect(nr.grow(-5), col.lightened(0.15))
		draw_string(font, nr.position + Vector2(20, 39), who, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(1, 1, 1))
	draw_multiline_string(font, Vector2(tx, BOX.position.y + 70), text.left(int(shown)),
		HORIZONTAL_ALIGNMENT_LEFT, BOX.end.x - tx - 40, 32, -1, ink)
	if shown >= text.length() and fmod(blink, 0.8) < 0.5:
		var p := BOX.end - Vector2(50, 40)
		draw_colored_polygon(PackedVector2Array([p, p + Vector2(24, 0), p + Vector2(12, 14)]), ink)


func px(r: Rect2, x: int, y: int, w: int, h: int, c: Color) -> void:
	# Draw on a 16x16 grid inside r (each cell = 9 screen px at 144).
	var u := r.size.x / 16.0
	draw_rect(Rect2(r.position + Vector2(x, y) * u, Vector2(w, h) * u), c)


func draw_face(r: Rect2) -> void:
	var ink := Color(0.12, 0.1, 0.14)
	var skin := Color(0.95, 0.78, 0.62) if who_id != "shuck" else col.lightened(0.25)
	px(r, 0, 0, 16, 16, col.lightened(0.55))
	px(r, 3, 3, 10, 11, skin)
	px(r, 3, 2, 10, 3, col)            # hair / fur
	px(r, 2, 3, 1, 5, col)
	px(r, 13, 3, 1, 5, col)
	px(r, 3, 14, 10, 2, col.darkened(0.2))  # collar
	match face:
		"happy":
			px(r, 5, 7, 1, 1, ink); px(r, 6, 6, 1, 1, ink); px(r, 7, 7, 1, 1, ink)
			px(r, 9, 7, 1, 1, ink); px(r, 10, 6, 1, 1, ink); px(r, 11, 7, 1, 1, ink)
			px(r, 6, 10, 1, 1, ink); px(r, 7, 11, 3, 1, ink); px(r, 10, 10, 1, 1, ink)
		"angry":
			px(r, 5, 5, 1, 1, ink); px(r, 6, 6, 1, 1, ink); px(r, 10, 6, 1, 1, ink); px(r, 11, 5, 1, 1, ink)
			px(r, 6, 7, 1, 2, ink); px(r, 10, 7, 1, 2, ink)
			px(r, 6, 11, 5, 1, ink)
		"sad":
			px(r, 5, 6, 1, 1, ink); px(r, 6, 5, 1, 1, ink); px(r, 10, 5, 1, 1, ink); px(r, 11, 6, 1, 1, ink)
			px(r, 6, 7, 1, 2, ink); px(r, 10, 7, 1, 2, ink)
			px(r, 7, 11, 3, 1, ink); px(r, 6, 12, 1, 1, ink); px(r, 10, 12, 1, 1, ink)
		"shock":
			px(r, 5, 6, 2, 3, ink); px(r, 10, 6, 2, 3, ink)
			px(r, 7, 10, 3, 3, ink)
		_:
			px(r, 6, 7, 1, 2, ink); px(r, 10, 7, 1, 2, ink)
			px(r, 7, 11, 3, 1, ink)
