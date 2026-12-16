extends Node2D

signal knocked(count: int)
signal finished

var ui_font: Font = ThemeDB.fallback_font
enum State { MOVE, QA, BLACKOUT_PROMPT, KNOCK_WAIT, REWIND, DONE }

const QA_LINES := [
	["外婆，你的耳朵怎么这么大呀？", "为了更好地听你说话呀，我的孩子。"],
	["外婆，你的眼睛怎么这么大呀？", "为了更清楚地看着你呀，我的孩子。"],
	["外婆，你的手怎么这么大呀？", "为了更紧地抱住你呀，我的孩子。"],
	["外婆，你的嘴巴怎么这么大呀？", "为了……一口把你吃掉！"]
]
const BED_X := 880.0
const TRIGGER_X := 760.0

var state: int = State.MOVE
var px: float = 140.0
var facing: float = 1.0
var walk_phase: float = 0.0
var curtain_open: float = 0.0
var qa_idx: int = 0
var timer: float = 0.0
var fade: float = 0.0
var knock_count: int = 0
var rings: Array[Dictionary] = []
var sub_text: String = ""
var finished_sent: bool = false


func _ready() -> void:
	_reset()

func _reset() -> void:
	state = State.MOVE
	px = 140.0
	facing = 1.0
	walk_phase = 0.0
	curtain_open = 0.0
	qa_idx = 0
	timer = 0.0
	fade = 0.0
	knock_count = 0
	rings.clear()
	sub_text = ""
	finished_sent = false

	queue_redraw()

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var k: Key = event.keycode
	if k == KEY_R:
		_reset()
		return
	if k == KEY_E:
		if state == State.MOVE and absf(px - TRIGGER_X) < 95.0:
			state = State.QA
			qa_idx = 0
			timer = 0.0
		elif state == State.KNOCK_WAIT and knock_count < 2:
			knock_count += 1
			knocked.emit(knock_count)
			rings.append({"t": 0.0, "idx": knock_count})
			sub_text = "【咚——闷响回荡】" if knock_count == 1 else "【咚——咔嗒，怀表合盖】"
			if knock_count == 2:
				timer = 0.0

func _process(delta: float) -> void:
	for i in range(rings.size() - 1, -1, -1):
		rings[i]["t"] += delta
		if rings[i]["t"] > 1.8:
			rings.remove_at(i)
	match state:
		State.MOVE:
			var dir := 0.0
			if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
				dir -= 1.0
			if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
				dir += 1.0
			if dir != 0.0:
				px = clampf(px + dir * 220.0 * delta, 80.0, TRIGGER_X + 20.0)
				facing = dir
				walk_phase += delta * 9.0


		State.QA:
			curtain_open = move_toward(curtain_open, 1.0, delta * 1.8)
			timer += delta
			if timer >= 3.6:
				timer = 0.0
				qa_idx += 1
				if qa_idx >= QA_LINES.size():
					state = State.BLACKOUT_PROMPT
		State.BLACKOUT_PROMPT:
			fade = move_toward(fade, 1.0, delta * 1.4)
			if fade >= 1.0:
				timer += delta
				if timer >= 2.2:
					state = State.KNOCK_WAIT
					timer = 0.0
		State.KNOCK_WAIT:
			if knock_count >= 2:
				timer += delta
				if timer >= 1.4:
					state = State.REWIND
					timer = 0.0
		State.REWIND:
			timer += delta
			fade = move_toward(fade, 0.15, delta * 0.9)
			curtain_open = move_toward(curtain_open, 0.0, delta * 0.85)
			px = move_toward(px, 140.0, delta * 340.0)
			walk_phase -= delta * 14.0
			facing = 1.0
			if px <= 141.0 and timer >= 2.1:
				state = State.DONE
				if not finished_sent:
					finished_sent = true
					finished.emit()
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.16, 0.10, 0.07))
	for i in range(9):
		var wy := i * 58.0
		draw_line(Vector2(0, wy), Vector2(1280, wy), Color(0.12, 0.07, 0.05), 3.0)
	draw_rect(Rect2(0, 520, 1280, 200), Color(0.24, 0.15, 0.09))
	for i in range(16):
		var fx := i * 85.0
		draw_line(Vector2(fx, 520), Vector2(fx - 45, 720), Color(0.18, 0.11, 0.06), 2.0)
	var win := Rect2(250, 130, 190, 220)
	draw_rect(win.grow(12), Color(0.32, 0.20, 0.12))
	draw_rect(win, Color(0.05, 0.08, 0.18))
	draw_circle(Vector2(385, 180), 22.0, Color(0.96, 0.92, 0.74))
	draw_circle(Vector2(376, 174), 19.0, Color(0.05, 0.08, 0.18))
	for s in [Vector2(285, 165), Vector2(320, 215), Vector2(405, 255), Vector2(295, 290)]:
		draw_circle(s, 2.2, Color(0.95, 0.93, 0.80))
	draw_line(Vector2(345, 130), Vector2(345, 350), Color(0.32, 0.20, 0.12), 8.0)
	draw_line(Vector2(250, 240), Vector2(440, 240), Color(0.32, 0.20, 0.12), 8.0)
	draw_circle(Vector2(620, 220), 210.0, Color(1.0, 0.72, 0.35, 0.10))
	draw_circle(Vector2(620, 220), 95.0, Color(1.0, 0.80, 0.45, 0.16))
	draw_rect(Rect2(608, 195, 24, 38), Color(0.98, 0.82, 0.44))
	draw_rect(Rect2(BED_X, 200, 330, 325), Color(0.20, 0.12, 0.08))
	draw_rect(Rect2(BED_X - 12, 185, 354, 24), Color(0.36, 0.21, 0.13))
	draw_rect(Rect2(BED_X - 8, 340, 18, 185), Color(0.34, 0.20, 0.12))
	draw_rect(Rect2(BED_X + 320, 290, 20, 235), Color(0.34, 0.20, 0.12))
	draw_rect(Rect2(BED_X + 8, 430, 312, 58), Color(0.88, 0.82, 0.73))
	var ear1 := PackedVector2Array([Vector2(1070, 395), Vector2(1088, 342), Vector2(1108, 392)])
	var ear2 := PackedVector2Array([Vector2(1104, 392), Vector2(1128, 336), Vector2(1144, 398)])
	var wolf_col := Color(0.07, 0.05, 0.06, 0.45 + 0.55 * curtain_open)
	draw_colored_polygon(ear1, wolf_col)
	draw_colored_polygon(ear2, wolf_col)
	draw_circle(Vector2(1092, 412), 36.0, wolf_col)
	if curtain_open > 0.2:
		var glow := (curtain_open - 0.2) / 0.8
		draw_circle(Vector2(1074, 406), 4.5, Color(0.98, 0.78, 0.22, glow))
		draw_circle(Vector2(1090, 408), 3.8, Color(0.98, 0.78, 0.22, glow))
	var quilt := PackedVector2Array([Vector2(BED_X + 10, 445), Vector2(1035, 392), Vector2(1145, 425), Vector2(1145, 485), Vector2(BED_X + 10, 485)])
	draw_colored_polygon(quilt, Color(0.58, 0.22, 0.20))
	var cw := lerpf(158.0, 36.0, curtain_open)
	draw_rect(Rect2(BED_X + 4, 208, cw, 275), Color(0.46, 0.16, 0.17, 0.95))
	draw_rect(Rect2(BED_X + 326 - cw, 208, cw, 275), Color(0.46, 0.16, 0.17, 0.95))
	var bob := sin(walk_phase) * 4.0
	var gy := 520.0 + bob
	draw_line(Vector2(px - 6, gy - 18), Vector2(px - 6 + sin(walk_phase) * 7.0, 522), Color(0.20, 0.13, 0.10), 5.0)
	draw_line(Vector2(px + 6, gy - 18), Vector2(px + 6 - sin(walk_phase) * 7.0, 522), Color(0.20, 0.13, 0.10), 5.0)
	draw_rect(Rect2(px - 16, gy - 64, 32, 46), Color(0.82, 0.68, 0.52))
	var cape := PackedVector2Array([Vector2(px - 24 * facing, gy - 20), Vector2(px - 6 * facing, gy - 88), Vector2(px + 18 * facing, gy - 72), Vector2(px + 20 * facing, gy - 18)])
	draw_colored_polygon(cape, Color(0.76, 0.13, 0.16))
	draw_circle(Vector2(px + 2 * facing, gy - 88), 16.0, Color(0.96, 0.84, 0.74))
	var hood := PackedVector2Array([Vector2(px - 18 * facing, gy - 86), Vector2(px - 4 * facing, gy - 110), Vector2(px + 16 * facing, gy - 98), Vector2(px + 4 * facing, gy - 74)])
	draw_colored_polygon(hood, Color(0.80, 0.14, 0.17))
	draw_circle(Vector2(px + 9 * facing, gy - 90), 2.2, Color(0.15, 0.10, 0.08))
	if state == State.MOVE:
		var tip := "按 E 拉开床帷" if absf(px - TRIGGER_X) < 95.0 else "A / D 或 方向键移动，前往外婆床前（R 重置）"
		draw_string(ui_font, Vector2(48, 675), tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.95, 0.88, 0.75))
	elif state == State.QA and qa_idx < QA_LINES.size():
		draw_rect(Rect2(160, 560, 960, 120), Color(0.08, 0.05, 0.04, 0.88))
		draw_string(ui_font, Vector2(195, 604), "小红帽：「" + QA_LINES[qa_idx][0] + "」", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.98, 0.85, 0.80))
		draw_string(ui_font, Vector2(195, 648), "「外婆」：「" + QA_LINES[qa_idx][1] + "」", HORIZONTAL_ALIGNMENT_LEFT, -1, 23, Color(0.95, 0.76, 0.42))
	if fade > 0.0:
		draw_rect(Rect2(0, 0, 1280, 720), Color(0.02, 0.02, 0.03, fade))
	if state == State.BLACKOUT_PROMPT or state == State.KNOCK_WAIT:
		draw_string(ui_font, Vector2(0, 290), "猎人：「里头有人吗？听得见，就敲两下。」", HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, Color(0.92, 0.88, 0.78, fade))
		if state == State.KNOCK_WAIT:
			for i in 2:
				draw_arc(Vector2(600 + 80*i,430),17,0,TAU,48,Color(1,.86,.6,.95 if i < knock_count else .28),2.)
			draw_string(ui_font, Vector2(0, 345), "按 E 敲击（%d / 2）" % knock_count, HORIZONTAL_ALIGNMENT_CENTER, 1280, 20, Color(0.68, 0.65, 0.58, fade))
		for r in rings:
			var p: float = r["t"] / 1.8
			var center := Vector2(600 if r["idx"] == 1 else 680, 430)
			draw_arc(center, 18.0 + p * 115.0, 0.0, TAU, 48, Color(0.98, 0.86, 0.55, (1.0 - p) * 0.85), 2.5)
			draw_arc(center, 8.0 + p * 72.0, 0.0, TAU, 48, Color(0.98, 0.92, 0.72, (1.0 - p) * 0.65), 1.5)
		if sub_text != "":
			draw_string(ui_font, Vector2(0, 565), sub_text, HORIZONTAL_ALIGNMENT_CENTER, 1280, 24, Color(0.96, 0.84, 0.56))
	elif state == State.REWIND:
		draw_string(ui_font, Vector2(0, 90), "◀ 怀表合盖 · 时光倒流", HORIZONTAL_ALIGNMENT_CENTER, 1280, 24, Color(0.96, 0.86, 0.62))
	elif state == State.DONE:
		draw_string(ui_font, Vector2(0, 90), "回溯完成（按 R 重置）", HORIZONTAL_ALIGNMENT_CENTER, 1280, 22, Color(0.92, 0.86, 0.72))


