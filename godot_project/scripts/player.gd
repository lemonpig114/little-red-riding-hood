extends CharacterBody2D

const Impact = preload("res://scripts/impact.gd")

const PORTRAIT_SHADER := preload("res://shaders/portrait.gdshader")
const WIND_SHADER := preload("res://shaders/wind_sway.gdshader")
enum Paint { OFF, BASE, FACE, CLOAK, CLASP, HEM, CLOTH, HAIR }
@export_range(0.0, 1.0) var portrait_finish := 1.0
@export_range(0.0, 0.3) var portrait_rim := 0.115

## 类银基础移动参数（按 250px 角色身高校准的《空洞骑士》干脆量纲：高跳、快跑、1~2 帧瞬启停）
@export var move_speed: float = 540.0
@export var acceleration: float = 9200.0
@export var friction: float = 10800.0
@export var turn_accel_multiplier: float = 3.2
@export var air_accel_multiplier: float = 0.94
@export var jump_velocity: float = -1320.0
@export var gravity_scale: float = 3.05
@export var fall_gravity_multiplier: float = 1.45
@export var apex_gravity_multiplier: float = 0.62
@export var apex_vy_threshold: float = 130.0
@export var max_fall_speed: float = 1220.0
@export var coyote_time: float = 0.11
@export var jump_buffer_time: float = 0.11

## 武器与战斗模式（默认启用「哥特单手直剑 + 空洞骑士极简剑光」，按 X 可随时切换回「原版双匕首暗血」）
@export_group("Crimson Dagger Combat")
@export var hk_sword_mode: bool = true
@export var sword_reach: float = 312.0
@export var sword_dash_reach: float = 375.0
@export var sword_finisher_reach: float = 368.0
@export var sword_combo_cooldown: float = 0.28
@export var sword_attack_cooldown: float = 0.38
@export var attack_buffer_time: float = 0.20
@export var combo_reset_time: float = 0.34
@export var dagger_reach: float = 162.0
@export var dagger_thrust_reach: float = 228.0
@export var dagger_finisher_reach: float = 210.0
@export var attack_lunge_12: float = 165.0
@export var attack_lunge_thrust: float = 540.0
@export var attack_lunge_finisher: float = 340.0
@export var air_attack_stall_vy: float = 55.0

## 丝滑暗影冲刺参数
@export_group("Shadow Dash")
@export var dash_speed: float = 1480.0
@export var dash_duration: float = 0.175
@export var dash_cooldown: float = 0.28
@export var dash_buffer_time: float = 0.12

const SLASH_VFX_SCRIPT := preload("res://scripts/slash_vfx.gd")
const BLOOD_FX_SCRIPT := preload("res://scripts/blood_fx_manager.gd")
const DASH_VFX_SCRIPT := preload("res://scripts/dash_vfx.gd")
const GROUND_DUST_SCRIPT := preload("res://scripts/ground_dust_vfx.gd")
const TRAINING_DUMMY_SCRIPT := preload("res://scripts/training_dummy.gd")
const SFX_MANAGER_SCRIPT := preload("res://scripts/sfx_manager.gd")
const SFX_AUDITION_PANEL_SCRIPT := preload("res://scripts/sfx_audition_panel.gd")
const WEAPON_MANIFEST_VFX_SCRIPT := preload("res://scripts/weapon_manifest_vfx.gd")
const SWORD_MANIFEST_SHADER := preload("res://shaders/sword_manifest.gdshader")
const CUSTOM_DAGGER_TEX_PATH := "res://assets/weapons/crimson_dagger.png"
const CUSTOM_SWORD_TEX_PATH := "res://assets/weapons/gothic_sword.png"
const SLOW_MO_SCALES: Array[float] = [1.0, 0.30, 0.12]

@onready var rig_root: Node2D = $RigRoot
@onready var skeleton_2d: Skeleton2D = $RigRoot/Skeleton2D
@onready var turn_front_sprite: Sprite2D = get_node_or_null("RigRoot/TurnFrontSprite") as Sprite2D
@onready var anim_player: AnimationPlayer = $AnimationPlayer
@onready var bone_hip: Bone2D = $RigRoot/Skeleton2D/Hip
@onready var bone_head: Bone2D = $RigRoot/Skeleton2D/Hip/Torso/Head
@onready var bone_torso: Bone2D = $RigRoot/Skeleton2D/Hip/Torso
@onready var bone_skirt_root: Bone2D = $RigRoot/Skeleton2D/Hip/SkirtRoot
@onready var bone_thigh1: Bone2D = $RigRoot/Skeleton2D/Hip/Thigh1
@onready var bone_shin1: Bone2D = $RigRoot/Skeleton2D/Hip/Thigh1/Shin1
@onready var bone_foot1: Bone2D = $RigRoot/Skeleton2D/Hip/Thigh1/Shin1/Foot1
@onready var bone_thigh2: Bone2D = $RigRoot/Skeleton2D/Hip/Thigh2
@onready var bone_shin2: Bone2D = $RigRoot/Skeleton2D/Hip/Thigh2/Shin2
@onready var bone_foot2: Bone2D = $RigRoot/Skeleton2D/Hip/Thigh2/Shin2/Foot2
@onready var bone_arm1_upper: Bone2D = $RigRoot/Skeleton2D/Hip/Torso/Arm1Upper
@onready var bone_arm1_lower: Bone2D = $RigRoot/Skeleton2D/Hip/Torso/Arm1Upper/Arm1Lower
@onready var bone_hand1: Bone2D = $RigRoot/Skeleton2D/Hip/Torso/Arm1Upper/Arm1Lower/Hand1
@onready var bone_arm2_upper: Bone2D = $RigRoot/Skeleton2D/Hip/Torso/Arm2Upper
@onready var bone_arm2_lower: Bone2D = $RigRoot/Skeleton2D/Hip/Torso/Arm2Upper/Arm2Lower
@onready var bone_hand2: Bone2D = $RigRoot/Skeleton2D/Hip/Torso/Arm2Upper/Arm2Lower/Hand2
@onready var dagger_mount: Node2D = $RigRoot/Skeleton2D/Hip/Torso/Arm1Upper/Arm1Lower/Hand1/DaggerMount
@onready var dagger_mount_2: Node2D = $RigRoot/Skeleton2D/Hip/Torso/Arm2Upper/Arm2Lower/Hand2/DaggerMount2

@onready var bone_hair_back: Bone2D = $RigRoot/Skeleton2D/Hip/Torso/Head/HairBack
@onready var bone_hair_side_back: Bone2D = $RigRoot/Skeleton2D/Hip/Torso/Head/HairSideBack
@onready var bone_hair_side_front: Bone2D = $RigRoot/Skeleton2D/Hip/Torso/Head/HairSideFront
@onready var bone_cloak_front: Bone2D = $RigRoot/Skeleton2D/Hip/Torso/CloakFront
@onready var bone_cloak_back: Bone2D = $RigRoot/Skeleton2D/Hip/Torso/CloakBack
@onready var sprite_blink_1: Sprite2D = get_node_or_null("RigRoot/Skeleton2D/Hip/Torso/Head/眨眼1") as Sprite2D
@onready var sprite_blink_2: Sprite2D = get_node_or_null("RigRoot/Skeleton2D/Hip/Torso/Head/眨眼2") as Sprite2D
@onready var sprite_blink_closed: Sprite2D = get_node_or_null("RigRoot/Skeleton2D/Hip/Torso/Head/闭眼脸1") as Sprite2D
@onready var sprite_arm1_upper: Sprite2D = get_node_or_null("RigRoot/Skeleton2D/Hip/Torso/Arm1Upper/大臂1") as Sprite2D
@onready var sprite_arm1_lower: Sprite2D = get_node_or_null("RigRoot/Skeleton2D/Hip/Torso/Arm1Upper/Arm1Lower/小臂1") as Sprite2D
@onready var sprite_hand1_open: Sprite2D = get_node_or_null("RigRoot/Skeleton2D/Hip/Torso/Arm1Upper/Arm1Lower/Hand1/手1") as Sprite2D
@onready var sprite_hand1_fist: Sprite2D = get_node_or_null("RigRoot/Skeleton2D/Hip/Torso/Arm1Upper/Arm1Lower/Hand1/握拳1") as Sprite2D
@onready var sprite_hand2_open: Sprite2D = get_node_or_null("RigRoot/Skeleton2D/Hip/Torso/Arm2Upper/Arm2Lower/Hand2/手2") as Sprite2D
@onready var sprite_hand2_fist: Sprite2D = get_node_or_null("RigRoot/Skeleton2D/Hip/Torso/Arm2Upper/Arm2Lower/Hand2/握拳2") as Sprite2D
@onready var sprite_arm2_upper: Sprite2D = get_node_or_null("RigRoot/Skeleton2D/Hip/Torso/Arm2Upper/大臂2") as Sprite2D
@onready var sprite_arm2_lower: Sprite2D = get_node_or_null("RigRoot/Skeleton2D/Hip/Torso/Arm2Upper/Arm2Lower/小臂2") as Sprite2D

var _base_gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity", 980.0)
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _facing: int = 1
var _was_on_floor: bool = true
var _prev_velocity: Vector2 = Vector2.ZERO
var _is_landing: bool = false
var _land_timer: float = 0.0

# 2D 骨骼丝滑转身过渡状态（前 45ms 闪切正面全身中割图 + 随后窄缩回弹展开，0阻塞操作！）
var _rig_base_scale: Vector2 = Vector2(0.24, 0.24)
var _turn_anim_timer: float = 0.0
var _turn_front_timer: float = 0.0
const TURN_FRONT_DURATION: float = 0.045
const TURN_ANIM_DURATION: float = 0.085
var _dynamic_lean: float = 0.0

# 正统类银战斗状态机（路线A：2段零强位移极简轻挥 + 上劈 + 空中下劈弹跳 + 冲刺突刺 + 长按蓄力满月处决！）
var _is_attacking: bool = false
var _attack_is_air: bool = false
var _attack_is_dash: bool = false
var _attack_kind: String = "slash_1" # slash_1 / slash_2 / up_slash / down_pogo / dash_thrust / charged_finisher
var _combo_step: int = 0             # 1 <-> 2 交替轻挥
var _attack_timer: float = 0.0
var _attack_duration: float = 0.34
var _attack_cooldown_timer: float = 0.0
var _attack_hit_stage: int = 0
var _pending_sweep: SlashVFX
var _sweep_offset := Vector2.ZERO
var _attack_buffer_timer: float = 0.0
var _combo_window_timer: float = 0.0
var _dash_attack_window: float = 0.0
var _lunge_timer: float = 0.0
var _lunge_vel_x: float = 0.0
var _hit_recoil_timer: float = 0.0
var _hit_recoil_vel_x: float = 0.0
var _hit_recoil_is_heavy: bool = false
var _pogo_cooldown: float = 0.0
var _air_stall_timer: float = 0.0
var _hitstop_timer: float = 0.0
var _hitstop_time_scale: float = 0.02
var _last_real_usec: int = 0
var _sfx: Node = null
var _sfx_panel: Node = null
var _last_step_half: int = -1
var _attack_hold_time: float = 0.0
var _charge_ready: bool = false
var _charge_pose_blend: float = 0.0
var _charge_start_angle := 2.32
const CHARGE_START_DELAY: float = 0.16
const CHARGE_READY_TIME: float = 0.68
const CHARGE_RAISE_DURATION: float = 0.42
var _grip_mode: String = "idle"      # idle / slash_1 / slash_2 / up_slash / down_pogo / thrust / finisher / dash
var _dagger_sprites: Array[CanvasItem] = []
var _dagger_tex: Texture2D = null
var _sword_tex: Texture2D = null
var _sword_manifest_mat: ShaderMaterial = null
var _sword_manifest: float = 0.0
var _sword_linger_timer: float = 0.0
var _sword_dissolving: bool = false
var _sword_dissolve_vfx_fired: bool = false
var _grip_weight := 0.0
var _grip_angle := 0.0
var _dagger_glow: float = 0.0
var _ground_shadow: Sprite2D = null
# 上下半身分离步态状态（轻挥匕首时腿部保持自然站立/奔跑/滞空，彻底杜绝攻击时抬腿抽搐！）
var _loco_anim_name: String = "idle"
var _loco_time: float = 0.0
var _lower_tracks: Dictionary = {}

# 暗影冲刺状态
var _is_dashing: bool = false
var _dash_timer: float = 0.0
var _dash_cooldown_timer: float = 0.0
var _dash_buffer_timer: float = 0.0
var _air_dash_available: bool = true
var _active_dash_vfx: Node2D = null

# 测试慢放倍率、摄像机缩放与 HUD 提示
const CAM_ZOOM_MIN: float = 0.55
const CAM_ZOOM_MAX: float = 2.60
const CAM_ZOOM_STEP: float = 0.15

var _slow_mo_index: int = 0
var _hud_label: Label = null
var _slow_mo_btn: Button = null
var _zoom_reset_btn: Button = null
var _blood_burst_btn: Button = null
var _slash_style_btn: Button
var _violet_slash := false
var _blood_shader_btn: Button = null
var _legacy_blood_burst: bool = false
var _legacy_blood_shader: bool = false

# 自然眨眼与动作微表情状态机（3档无缝过渡：眨眼1 -> 眨眼2 -> 闭眼脸1 -> 眨眼2 -> 眨眼1）
const BLINK_STAGE_DURS: Array[float] = [0.032, 0.032, 0.072, 0.032, 0.028]
const BLINK_STAGE_FRAMES: Array[int] = [1, 2, 3, 2, 1] # 0=睁眼, 1=眨眼1, 2=眨眼2, 3=闭眼脸1
var _blink_cooldown: float = 1.8
var _blink_stage: int = -1
var _blink_stage_timer: float = 0.0
var _blink_double_pending: bool = false
var _blink_speed_mult: float = 1.0
var _blink_active_frame: int = -1

# 相机微震屏与缩放
var _cam: Camera2D = null
var _cam_base_offset: Vector2 = Vector2.ZERO
var _cam_default_zoom: float = 1.15
var _cam_target_zoom: float = 1.15
const SwordMotion := preload("res://scripts/sword_motion.gd")
const EXTRA_WINDUP := 0.033
const SLASH_STEP_RELEASE := 0.14
const SLASH_FULL_SPEED := 0.235
var _swing_anim_speed := 1.0
var _shot_time := 0.0
var _shot_duration := 0.3
var _shot_zoom := 0.0
var _shot_offset := Vector2.ZERO
const HIT_SHAKE_GAIN := 1.2
var _shake_duration := 0.1
var _shake_timer: float = 0.0
var _shake_strength: float = 0.0
var _shake_dir: Vector2 = Vector2.RIGHT

# 平滑柔体风效（连续积分 wind_phase，绝不乘 TIME，根治跳起/变速颤抖）
var _wind_mats: Array[Dictionary] = []
var _wind_phase: float = 0.0
var _wind_rate: float = 1.65
var _wind_boost: float = 0.0

# 气流拖尾二阶弹簧（普通柔体 & 披风独立丝绸垂坠弹簧 & 四层参差裙摆独立多阶滞后弹簧）
var _drag_pos: Vector2 = Vector2.ZERO
var _drag_vel: Vector2 = Vector2.ZERO
var _cloak_drag_pos: Vector2 = Vector2(14.0, 24.0)
var _cloak_drag_vel: Vector2 = Vector2.ZERO
# 0=08_裙子1(外黑罩裙), 1=09_裙子2(中白褶裙), 2=10_裙子3(底白蕾丝), 3=22_裙底(暗色里衬)
# 2 节耦合摆链物理：每层裙摆由 [上段摆角 theta1, 裙边摆角 theta2] 及对应角速度构成，严格等弧长不拉伸！
var _skirt_ang1: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _skirt_vel1: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _skirt_ang2: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _skirt_vel2: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _skirt_flare_state: Vector2 = Vector2.ZERO # [flare_angle, flare_vel]：下落鼓胀/起跳收束/落地轻蓬
var _skirt_leg_back: float = 0.0
var _skirt_leg_front: float = 0.0
var _skirt_rest_ready: bool = false
var _skirt_rest_back_ang: float = -0.22
var _skirt_rest_front_ang: float = 0.12
var _spr_skirt_root: Vector2 = Vector2.ZERO
var _gust_time: float = 0.0
var _wind_gust: float = 0.45
var _smooth_accel: Vector2 = Vector2.ZERO

# 头发 & 前后披风二阶弹簧状态：[angle, angular_velocity]
var _spr_hair_back: Vector2 = Vector2.ZERO
var _spr_hair_side_back: Vector2 = Vector2.ZERO
var _spr_hair_side_front: Vector2 = Vector2.ZERO
var _spr_cloak_front: Vector2 = Vector2(-0.055, 0.0)
var _spr_cloak_back: Vector2 = Vector2(-0.055, 0.0)


func _ready() -> void:
	if rig_root:
		_rig_base_scale = Vector2(absf(rig_root.scale.x), absf(rig_root.scale.y))
	_setup_portrait()
	_collect_wind_materials(rig_root)
	_setup_ground_shadow()
	_setup_dagger_visual()
	_sfx = SFX_MANAGER_SCRIPT.get_or_create(self)
	_cam = get_node_or_null("Camera2D") as Camera2D
	if _cam:
		_cam_base_offset = _cam.offset
		_cam_default_zoom = _cam.zoom.x
		_cam_target_zoom = _cam_default_zoom
	_setup_debug_hud()
	_sfx_panel = SFX_AUDITION_PANEL_SCRIPT.new()
	add_child(_sfx_panel)
	if _sfx_panel.has_method("setup"):
		_sfx_panel.setup(_sfx, _trigger_parry_test)
	_apply_weapon_mode()
	SLASH_VFX_SCRIPT.active_style_mode = 2
	BLOOD_FX_SCRIPT.sync_style_mode(get_tree(), 2)
	BLOOD_FX_SCRIPT.sync_legacy_burst(_legacy_blood_burst)
	BLOOD_FX_SCRIPT.sync_legacy_shader(get_tree(), _legacy_blood_shader)
	_apply_blink_frame(0)
	_blink_cooldown = randf_range(1.2, 2.4)
	if anim_player:
		anim_player.callback_mode_process = AnimationPlayer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		_cache_lower_body_tracks()
		if anim_player.has_animation("idle"):
			anim_player.play("idle")
			anim_player.advance(0.0)


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _process(delta: float) -> void:
	# 使用真实挂钟微秒差计算 real_dt，即使处于 0.015x 硬脆真定帧期间也 100% 精准计时！
	var now_usec := Time.get_ticks_usec()
	var real_dt := clampf(float(now_usec - _last_real_usec) / 1000000.0, 0.0005, 0.05) if _last_real_usec > 0 else minf(delta, 0.05)
	_last_real_usec = now_usec
	if _hitstop_timer > 0.0:
		_hitstop_timer = maxf(_hitstop_timer - real_dt, 0.0)
		if _hitstop_timer <= 0.0:
			Engine.time_scale = SLOW_MO_SCALES[_slow_mo_index]
		else:
			Engine.time_scale = SLOW_MO_SCALES[_slow_mo_index] * _hitstop_time_scale

	if _cam:
		_shot_time = maxf(_shot_time - real_dt, 0.0)
		var phase := 1.0 - _shot_time / _shot_duration
		var envelope := smoothstep(0.0, 0.13, phase) * (1.0 - smoothstep(0.24, 1.0, phase))
		var preparing := _is_attacking and _attack_hit_stage == 0
		var pullback := 0.026 if _attack_kind in ["charged_finisher", "dash_thrust"] else 0.008
		var framing := 1.0 - (pullback if preparing else 0.0) + _shot_zoom * envelope
		var next_z := lerpf(_cam.zoom.x, _cam_target_zoom * framing, 1.0 - exp(-28.0 * real_dt))
		_cam.zoom = Vector2.ONE * next_z
		_update_camera_shake(real_dt, _shot_offset * envelope)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		var k: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if not event.echo and (k == KEY_T or k == KEY_TAB or k == KEY_Q or (InputMap.has_action("slow_mo") and event.is_action_pressed("slow_mo"))):
			_cycle_slow_mo()
		elif k == KEY_EQUAL or k == KEY_KP_ADD:
			_adjust_camera_zoom(CAM_ZOOM_STEP)
		elif k == KEY_MINUS or k == KEY_KP_SUBTRACT:
			_adjust_camera_zoom(-CAM_ZOOM_STEP)
		elif not event.echo and (k == KEY_0 or k == KEY_KP_0):
			_reset_camera_zoom()
		elif not event.echo and k == KEY_G:
			_toggle_slash_style()
		elif not event.echo and k == KEY_B:
			_toggle_blood_burst_mode()
		elif not event.echo and k == KEY_V:
			_toggle_blood_shader_mode()
		elif not event.echo and (k == KEY_U or k == KEY_F):
			if not _is_dashing:
				_start_charged_finisher()
		elif not event.echo and k == KEY_P:
			_trigger_parry_test()
		elif not event.echo and k == KEY_M:
			if _sfx_panel and _sfx_panel.has_method("toggle_panel"):
				_sfx_panel.toggle_panel()
		elif not event.echo and k == KEY_BRACKETLEFT:
			if _sfx_panel and _sfx_panel.has_method("cycle_shortcut"):
				_sfx_panel.cycle_shortcut("whoosh", -1)
		elif not event.echo and k == KEY_BRACKETRIGHT:
			if _sfx_panel and _sfx_panel.has_method("cycle_shortcut"):
				_sfx_panel.cycle_shortcut("whoosh", 1)
		elif not event.echo and k == KEY_COMMA:
			if _sfx_panel and _sfx_panel.has_method("cycle_shortcut"):
				_sfx_panel.cycle_shortcut("hit", -1)
		elif not event.echo and k == KEY_PERIOD:
			if _sfx_panel and _sfx_panel.has_method("cycle_shortcut"):
				_sfx_panel.cycle_shortcut("hit", 1)
		elif not event.echo and k == KEY_N:
			if _sfx_panel and _sfx_panel.has_method("cycle_shortcut"):
				_sfx_panel.cycle_shortcut("parry", 1)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_adjust_camera_zoom(CAM_ZOOM_STEP)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_adjust_camera_zoom(-CAM_ZOOM_STEP)


func _adjust_camera_zoom(delta_zoom: float) -> void:
	_cam_target_zoom = clampf(snappedf(_cam_target_zoom + delta_zoom, 0.05), CAM_ZOOM_MIN, CAM_ZOOM_MAX)
	_refresh_debug_hud()


func _reset_camera_zoom() -> void:
	_cam_target_zoom = _cam_default_zoom
	_refresh_debug_hud()


func _cycle_slow_mo() -> void:
	_slow_mo_index = (_slow_mo_index + 1) % SLOW_MO_SCALES.size()
	if _hitstop_timer <= 0.0:
		Engine.time_scale = SLOW_MO_SCALES[_slow_mo_index]
	_refresh_debug_hud()


func _trigger_hitstop(duration_real_sec: float, slow_scale: float = 0.02) -> void:
	# 《空洞骑士》三档硬脆真定帧（0.015x~0.02x 骤停 -> 瞬间回 1.0x 全速，绝不粘滞！）
	if duration_real_sec <= 0.001:
		return
	if duration_real_sec > _hitstop_timer or slow_scale < _hitstop_time_scale:
		_hitstop_time_scale = clampf(slow_scale, 0.01, 0.85)
	_last_real_usec = Time.get_ticks_usec()
	_hitstop_timer = maxf(_hitstop_timer, duration_real_sec)
	Engine.time_scale = SLOW_MO_SCALES[_slow_mo_index] * _hitstop_time_scale


func _play_sfx(sfx_name: String, volume_db: float = -4.0, pitch_jitter: float = 0.07, base_pitch: float = 1.0) -> void:
	if _sfx == null or not is_instance_valid(_sfx):
		_sfx = SFX_MANAGER_SCRIPT.get_or_create(self)
	if _sfx and _sfx.has_method("play"):
		_sfx.play(sfx_name, volume_db, pitch_jitter, base_pitch)


func _setup_debug_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)

	_hud_label = Label.new()
	_hud_label.position = Vector2(24.0, 14.0)
	_hud_label.add_theme_font_size_override("font_size", 17)
	_hud_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	_hud_label.add_theme_constant_override("shadow_offset_x", 1)
	_hud_label.add_theme_constant_override("shadow_offset_y", 1)
	layer.add_child(_hud_label)

	# 单排精简测试工具栏：慢放 / 镜头缩放 / 爆血图对比[B] / 血迹Shader对比[V]
	_slow_mo_btn = Button.new()
	_slow_mo_btn.position = Vector2(24.0, 44.0)
	_slow_mo_btn.custom_minimum_size = Vector2(178.0, 32.0)
	_slow_mo_btn.focus_mode = Control.FOCUS_NONE
	_slow_mo_btn.pressed.connect(_cycle_slow_mo)
	layer.add_child(_slow_mo_btn)

	var zoom_out_btn := Button.new()
	zoom_out_btn.position = Vector2(210.0, 44.0)
	zoom_out_btn.custom_minimum_size = Vector2(34.0, 32.0)
	zoom_out_btn.focus_mode = Control.FOCUS_NONE
	zoom_out_btn.text = "-"
	zoom_out_btn.pressed.connect(func() -> void: _adjust_camera_zoom(-CAM_ZOOM_STEP))
	layer.add_child(zoom_out_btn)

	_zoom_reset_btn = Button.new()
	_zoom_reset_btn.position = Vector2(248.0, 44.0)
	_zoom_reset_btn.custom_minimum_size = Vector2(118.0, 32.0)
	_zoom_reset_btn.focus_mode = Control.FOCUS_NONE
	_zoom_reset_btn.pressed.connect(_reset_camera_zoom)
	layer.add_child(_zoom_reset_btn)

	var zoom_in_btn := Button.new()
	zoom_in_btn.position = Vector2(370.0, 44.0)
	zoom_in_btn.custom_minimum_size = Vector2(34.0, 32.0)
	zoom_in_btn.focus_mode = Control.FOCUS_NONE
	zoom_in_btn.text = "+"
	zoom_in_btn.pressed.connect(func() -> void: _adjust_camera_zoom(CAM_ZOOM_STEP))
	layer.add_child(zoom_in_btn)

	_blood_burst_btn = Button.new()
	_blood_burst_btn.position = Vector2(416.0, 44.0)
	_blood_burst_btn.custom_minimum_size = Vector2(220.0, 32.0)
	_blood_burst_btn.focus_mode = Control.FOCUS_NONE
	_blood_burst_btn.pressed.connect(_toggle_blood_burst_mode)
	layer.add_child(_blood_burst_btn)

	_blood_shader_btn = Button.new()
	_blood_shader_btn.position = Vector2(644.0, 44.0)
	_blood_shader_btn.custom_minimum_size = Vector2(236.0, 32.0)
	_blood_shader_btn.focus_mode = Control.FOCUS_NONE
	_blood_shader_btn.pressed.connect(_toggle_blood_shader_mode)
	layer.add_child(_blood_shader_btn)

	_slash_style_btn = Button.new()
	_slash_style_btn.position = Vector2(888, 44)
	_slash_style_btn.custom_minimum_size = Vector2(190, 32)
	_slash_style_btn.focus_mode = Control.FOCUS_NONE
	_slash_style_btn.pressed.connect(_toggle_slash_style)
	layer.add_child(_slash_style_btn)

	_refresh_debug_hud()


func _refresh_debug_hud() -> void:
	var s := SLOW_MO_SCALES[_slow_mo_index]
	var speed_txt := "1.0x (正常)" if _slow_mo_index == 0 else ("%.2fx (慢放中)" % s)
	if _hud_label:
		_hud_label.text = "移动: A/D  跳: Space/W  挥剑: J/左键  蓄力大斩: 长按J或U/F  冲刺斩: 冲刺+J  慢放: T  爆血对比: B(贴图) / V(Shader)"
		_hud_label.add_theme_color_override("font_color", Color(0.86, 0.88, 0.92, 0.82))
	if _slow_mo_btn:
		_slow_mo_btn.text = "慢放速度[T]: %s" % speed_txt
		_slow_mo_btn.modulate = Color(1.0, 0.55, 0.60, 1.0) if _slow_mo_index > 0 else Color(0.9, 0.92, 0.96, 0.9)
	if _zoom_reset_btn:
		_zoom_reset_btn.text = "镜头: %.2fx" % _cam_target_zoom
		var is_custom := absf(_cam_target_zoom - _cam_default_zoom) > 0.01
		_zoom_reset_btn.modulate = Color(0.75, 0.92, 1.0, 1.0) if is_custom else Color(0.9, 0.92, 0.96, 0.9)
	if _blood_burst_btn:
		_blood_burst_btn.text = "爆血图[B]: 旧原版锐刺" if _legacy_blood_burst else "爆血图[B]: 新水彩锐溅"
		_blood_burst_btn.modulate = Color(1.0, 0.72, 0.56, 1.0) if _legacy_blood_burst else Color(1.0, 0.56, 0.66, 1.0)
	if _slash_style_btn:
		_slash_style_btn.text = "剑光 [G]  " + ("绯紫残月" if _violet_slash else "虹彩折射")
		_slash_style_btn.modulate = Color("e3b8ff" if _violet_slash else "c5edff")
	if _blood_shader_btn:
		_blood_shader_btn.text = "血Shader[V]: 旧三阶扁平" if _legacy_blood_shader else "血Shader[V]: 新水彩保真"
		_blood_shader_btn.modulate = Color(1.0, 0.78, 0.48, 1.0) if _legacy_blood_shader else Color(0.75, 0.92, 1.0, 1.0)


func _toggle_slash_style() -> void:
	_violet_slash = not _violet_slash
	_refresh_debug_hud()


func _toggle_blood_burst_mode() -> void:
	_legacy_blood_burst = not _legacy_blood_burst
	BLOOD_FX_SCRIPT.sync_legacy_burst(_legacy_blood_burst)
	_refresh_debug_hud()


func _toggle_blood_shader_mode() -> void:
	_legacy_blood_shader = not _legacy_blood_shader
	BLOOD_FX_SCRIPT.sync_legacy_shader(get_tree(), _legacy_blood_shader)
	_refresh_debug_hud()


func _setup_ground_shadow() -> void:
	# 脚底柔和贴地投影影子（大幅提升奔跑、起跳与大挥砍时的接地实感与立体纵深！）
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.48, 0.82, 1.0])
	g.colors = PackedColorArray([
		Color(0.01, 0.008, 0.018, 0.78),
		Color(0.015, 0.012, 0.025, 0.56),
		Color(0.02, 0.016, 0.03, 0.18),
		Color(0.02, 0.016, 0.03, 0.0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 128
	tex.height = 128

	_ground_shadow = Sprite2D.new()
	_ground_shadow.name = "GroundContactShadow"
	_ground_shadow.texture = tex
	_ground_shadow.z_as_relative = false
	_ground_shadow.z_index = -4
	_ground_shadow.position = Vector2(0.0, 3.0)
	_ground_shadow.scale = Vector2(1.15, 0.24)
	add_child(_ground_shadow)


func _update_ground_shadow(on_floor: bool) -> void:
	if not _ground_shadow:
		return
	var floor_dist := 0.0
	if not on_floor:
		var space := get_world_2d().direct_space_state
		if space:
			var q := PhysicsRayQueryParameters2D.create(
				global_position + Vector2(0.0, -8.0),
				global_position + Vector2(0.0, 460.0),
				1
			)
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				floor_dist = maxf((hit["position"] as Vector2).y - global_position.y, 0.0)
			else:
				floor_dist = 460.0

	var height_t := clampf(floor_dist / 360.0, 0.0, 1.0)
	var base_w := 1.18
	if _is_attacking and hk_sword_mode:
		base_w = 1.42
	elif absf(velocity.x) > 80.0 and on_floor:
		base_w = 1.28
	elif _is_dashing:
		base_w = 1.48

	var sx := lerpf(base_w, base_w * 0.42, height_t)
	var sy := lerpf(0.24, 0.11, height_t)
	var x_off := 10.0 * float(_facing) if (_is_attacking or absf(velocity.x) > 80.0) else 0.0
	_ground_shadow.position = Vector2(x_off, floor_dist + 3.0)
	_ground_shadow.scale = Vector2(sx, sy)
	_ground_shadow.modulate.a = lerpf(0.86, 0.16, height_t)


func _load_weapon_texture(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var loaded := load(res_path) as Texture2D
		if loaded != null:
			return loaded
	var abs_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


func _apply_weapon_mode() -> void:
	TRAINING_DUMMY_SCRIPT.hk_clean_vfx_mode = hk_sword_mode
	DASH_VFX_SCRIPT.hk_clean_vfx_mode = hk_sword_mode
	for i in range(_dagger_sprites.size()):
		var item: CanvasItem = _dagger_sprites[i]
		if not is_instance_valid(item):
			continue
		if item is Sprite2D:
			var spr := item as Sprite2D
			if hk_sword_mode:
				if i == 0:
					spr.texture = _sword_tex if _sword_tex != null else _dagger_tex
					spr.offset = Vector2(-2.0, -216.0) if _sword_tex != null else Vector2(-2.0, -108.0)
					spr.scale = Vector2(1.06, 1.06) if _sword_tex != null else Vector2(1.15, 1.55)
					spr.material = _sword_manifest_mat
					_sword_manifest = 0.0
					_sword_linger_timer = 0.0
					_sword_dissolving = false
					_sword_dissolve_vfx_fired = false
					if _sword_manifest_mat:
						_sword_manifest_mat.set_shader_parameter("manifest", 0.0)
						_sword_manifest_mat.set_shader_parameter("is_dissolving", 0.0)
					spr.visible = false
				else:
					spr.visible = false
			else:
				spr.visible = true
				spr.texture = _dagger_tex
				spr.offset = Vector2(-2.0, -108.0)
				spr.scale = Vector2(0.84, 0.84)
				spr.material = null
		else:
			item.visible = (not hk_sword_mode) or (i == 0)
	_apply_hand_visual_state(not hk_sword_mode)
	_refresh_debug_hud()


func _apply_hand_visual_state(holding_weapon: bool) -> void:
	if sprite_hand1_open:
		sprite_hand1_open.visible = not holding_weapon
	if sprite_hand1_fist:
		sprite_hand1_fist.visible = holding_weapon
	if sprite_hand2_open:
		sprite_hand2_open.visible = not holding_weapon
	if sprite_hand2_fist:
		sprite_hand2_fist.visible = holding_weapon


func _get_sword_world_axis() -> Dictionary:
	var origin := dagger_mount.global_position if dagger_mount else (global_position + Vector2(22.0 * float(_facing), -118.0))
	var dir := Vector2(float(_facing), -0.35).normalized()
	if dagger_mount:
		var raw_up := -dagger_mount.global_transform.y
		if raw_up.length_squared() > 0.0001:
			dir = raw_up.normalized()
	return {"origin": origin, "dir": dir}


func _spawn_weapon_manifest_vfx(is_summon: bool) -> void:
	var parent_node := get_parent()
	if parent_node == null:
		return
	var axis := _get_sword_world_axis()
	var vfx := WEAPON_MANIFEST_VFX_SCRIPT.new()
	parent_node.add_child(vfx)
	vfx.setup(axis["origin"], axis["dir"], 162.0, is_summon)


func _summon_sword() -> void:
	if not hk_sword_mode:
		return
	var was_hidden := (_sword_manifest < 0.55) or _sword_dissolving
	_sword_linger_timer = 0.28
	_sword_dissolving = false
	_sword_dissolve_vfx_fired = false
	if _sword_manifest_mat:
		_sword_manifest_mat.set_shader_parameter("is_dissolving", 0.0)
	if not _dagger_sprites.is_empty() and is_instance_valid(_dagger_sprites[0]):
		_dagger_sprites[0].visible = true
	_apply_hand_visual_state(true)
	if was_hidden:
		_spawn_weapon_manifest_vfx(true)


func _update_sword_manifest(dt: float) -> void:
	if not hk_sword_mode:
		return
	var need_sword := _is_attacking or (_attack_hold_time > CHARGE_START_DELAY) or _charge_ready
	if need_sword:
		if _sword_manifest < 0.05 and not _dagger_sprites.is_empty():
			_summon_sword()
		_sword_linger_timer = 0.28
		_sword_dissolving = false
		_sword_dissolve_vfx_fired = false
		_sword_manifest = minf(_sword_manifest + dt * 22.0, 1.0)
	elif _sword_linger_timer > 0.0:
		_sword_linger_timer = maxf(_sword_linger_timer - dt, 0.0)
		_sword_manifest = minf(_sword_manifest + dt * 16.0, 1.0)
	elif _sword_manifest > 0.0:
		_sword_dissolving = true
		if not _sword_dissolve_vfx_fired:
			_sword_dissolve_vfx_fired = true
			_spawn_weapon_manifest_vfx(false)
		# 放慢消散节奏（约 0.60s 缓缓化作灰白尘雾飘散，同步 58 颗粒子错时游离！）
		_sword_manifest = maxf(_sword_manifest - dt * 1.65, 0.0)

	if _sword_manifest_mat:
		_sword_manifest_mat.set_shader_parameter("manifest", _sword_manifest)
		_sword_manifest_mat.set_shader_parameter("is_dissolving", 1.0 if _sword_dissolving else 0.0)

	var visible_now := _sword_manifest > 0.005
	if not _dagger_sprites.is_empty() and is_instance_valid(_dagger_sprites[0]):
		_dagger_sprites[0].visible = visible_now
	_apply_hand_visual_state(_sword_manifest > 0.06)


func _setup_dagger_visual() -> void:
	_dagger_tex = _load_weapon_texture(CUSTOM_DAGGER_TEX_PATH)
	_sword_tex = _load_weapon_texture(CUSTOM_SWORD_TEX_PATH)
	_sword_manifest_mat = ShaderMaterial.new()
	_sword_manifest_mat.shader = SWORD_MANIFEST_SHADER
	_sword_manifest_mat.set_shader_parameter("manifest", 0.0)
	_sword_manifest_mat.set_shader_parameter("is_dissolving", 0.0)
	var init_tex := _sword_tex if (hk_sword_mode and _sword_tex != null) else _dagger_tex

	# 预先在双挂载点创建武器节点（长剑模式平时隐藏，攻击瞬间粒子凝结显形；切回双匕首时无缝恢复！）
	for mount in [dagger_mount, dagger_mount_2]:
		if not mount:
			continue
		if init_tex != null:
			var spr := Sprite2D.new()
			spr.texture = init_tex
			spr.offset = Vector2(-2.0, -216.0) if (hk_sword_mode and _sword_tex != null) else Vector2(-2.0, -108.0)
			spr.scale = Vector2(1.06, 1.06) if (hk_sword_mode and _sword_tex != null) else Vector2(0.84, 0.84)
			if mount == dagger_mount and hk_sword_mode:
				spr.material = _sword_manifest_mat
				spr.visible = false
			elif mount == dagger_mount_2:
				spr.modulate = Color(0.88, 0.86, 0.90, 1.0)
				spr.visible = not hk_sword_mode
			mount.add_child(spr)
			mount.rotation = 2.38 if hk_sword_mode else 2.52
			_dagger_sprites.append(spr)
		else:
			var blade := Polygon2D.new()
			blade.polygon = PackedVector2Array([
				Vector2(0.0, -185.0), Vector2(15.0, -52.0),
				Vector2(11.0, -18.0), Vector2(-11.0, -18.0), Vector2(-13.0, -68.0),
			])
			blade.color = Color(0.88, 0.90, 0.95, 1.0)
			mount.add_child(blade)
			mount.rotation = 2.52
			_dagger_sprites.append(blade)


func _setup_portrait() -> void:
	# Bind only the original artwork, before equipping weapons. KRA re-export can
	# rebuild player.tscn without overwriting these runtime materials.
	var layers := rig_root.find_children("*", "Sprite2D", true, false)
	layers.append_array(rig_root.find_children("*", "Polygon2D", true, false))
	for layer: CanvasItem in layers:
		var mat: ShaderMaterial
		if layer.material is ShaderMaterial and layer.material.shader == WIND_SHADER:
			mat = layer.material.duplicate()
		elif layer.material == null:
			mat = ShaderMaterial.new()
			mat.shader = PORTRAIT_SHADER
		else:
			continue
		var part := Paint.BASE
		match String(layer.name):
			"头": part = Paint.FACE
			"前披风", "后披风", "兜帽", "后兜帽": part = Paint.CLOAK
			"蝴蝶结": part = Paint.CLASP
			"裙底": part = Paint.HEM
			"裙子1", "裙子2", "裙子3", "躯干", "小腿1", "小腿2", "足1", "足2": part = Paint.CLOTH
			"前发", "前发2", "后发", "后发2", "刘海": part = Paint.HAIR
		mat.set_shader_parameter("paint_layer", part)
		mat.set_shader_parameter("finish", portrait_finish)
		mat.set_shader_parameter("moon_rim", portrait_rim)
		layer.material = mat


func _collect_wind_materials(node: Node) -> void:
	if node is CanvasItem and node.material is ShaderMaterial and node.material.shader == WIND_SHADER:
		var mat := node.material as ShaderMaterial
		var base_strength = mat.get_shader_parameter("strength")
		if base_strength != null:
			var nname := String(node.name)
			var drag_scale := 1.0
			var boost_scale := 0.55
			var is_cloak := false
			var skirt_layer := -1
			var base_ruffle := 0.0
			var rf = mat.get_shader_parameter("ruffle_strength")
			if rf != null:
				base_ruffle = float(rf)
			if nname.contains("刘海"):
				drag_scale = 0.08
				boost_scale = 0.25
			elif nname.contains("前发2") or nname.contains("后发2"):
				drag_scale = 0.20
				boost_scale = 0.35
			elif nname.contains("裙子1"):
				skirt_layer = 0
				boost_scale = 0.72
			elif nname.contains("裙子2"):
				skirt_layer = 1
				boost_scale = 0.52
			elif nname.contains("裙子3"):
				skirt_layer = 2
				boost_scale = 0.64
			elif nname.contains("裙底"):
				skirt_layer = 3
				boost_scale = 0.48
			elif nname.contains("发"):
				drag_scale = 0.85
				boost_scale = 0.58
			elif nname.contains("披风"):
				drag_scale = 1.0
				boost_scale = 0.68
				is_cloak = true
			_wind_mats.append({
				"mat": mat,
				"base_strength": float(base_strength),
				"base_ruffle": base_ruffle,
				"drag_scale": drag_scale,
				"boost_scale": boost_scale,
				"is_cloak": is_cloak,
				"skirt_layer": skirt_layer,
			})
	for child in node.get_children():
		_collect_wind_materials(child)


func _physics_process(delta: float) -> void:
	var ui_mouse_block := _is_mouse_over_interactive_ui() and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	_drive_step(delta, Input.get_axis("move_left", "move_right"),
		Input.is_action_just_pressed("jump"), Input.is_action_just_released("jump"),
		Input.is_action_just_pressed("dash"), Input.is_action_just_pressed("attack"),
		Input.is_action_pressed("attack"), ui_mouse_block)


# A director can supply the input for one physics tick without replacing locomotion,
# collision, cloth, animation or combat, or modifying the global Input singleton.
func _drive_step(delta: float, dir: float, jump_start: bool, jump_release: bool,
		dash_start: bool, attack_start: bool, attack_held: bool, ui_mouse_block := false) -> void:
	var dt := minf(delta, 0.05)

	# 预输入缓冲始终接收（即使在顿帧中按攻击/跳跃也绝不吞键！）
	if jump_start:
		_jump_buffer_timer = jump_buffer_time
	else:
		_jump_buffer_timer = maxf(_jump_buffer_timer - dt, 0.0)

	if attack_start and not ui_mouse_block:
		_attack_buffer_timer = attack_buffer_time
	else:
		_attack_buffer_timer = maxf(_attack_buffer_timer - dt, 0.0)

	if dash_start:
		_dash_buffer_timer = dash_buffer_time
	else:
		_dash_buffer_timer = maxf(_dash_buffer_timer - dt, 0.0)

	_dash_cooldown_timer = maxf(_dash_cooldown_timer - dt, 0.0)
	_attack_cooldown_timer = maxf(_attack_cooldown_timer - dt, 0.0)
	_pogo_cooldown = maxf(_pogo_cooldown - dt, 0.0)


	var on_floor_before := is_on_floor()
	if on_floor_before:
		_air_dash_available = true
	_dash_attack_window = maxf(_dash_attack_window - dt, 0.0)

	# 《空洞骑士》剑技式无延迟蓄力：按下立刻出轻挥，按住不放则缓缓抬剑聚能，举至头顶满蓄松手释放重斩！
	var release_charged := false
	if attack_held and not ui_mouse_block:
		_attack_hold_time += dt
		var charge_pose_ready := (not hk_sword_mode) or ((not _is_attacking) and _charge_pose_blend >= 0.88)
		if not _charge_ready and _attack_hold_time >= CHARGE_READY_TIME and charge_pose_ready:
			_charge_ready = true
			_dagger_glow = 1.15
			_spawn_charge_flash_vfx()
			_play_sfx("charge_ready", -5.5, 0.03)
	else:
		# 蓄满后按持续按键状态结算松手，顿帧和物理帧之间也能收到释放。
		release_charged = _charge_ready and not _is_dashing and not attack_held
		_attack_hold_time = 0.0
		_charge_ready = false

	# 冲刺启动（最高响应优先级：可随时打断任何攻击前后摇！）
	if not _is_dashing and _dash_buffer_timer > 0.0 and _dash_cooldown_timer <= 0.0 and (on_floor_before or _air_dash_available):
		if absf(dir) > 0.05:
			_set_facing(1 if dir > 0.0 else -1)
		_start_dash(on_floor_before)

	# 冲刺进行中（冲刺过 0.05s 后按攻击可无缝派生「疾风突刺」！）
	if _is_dashing:
		_dash_timer -= dt
		var dash_elapsed := dash_duration - _dash_timer
		if dash_elapsed >= 0.05 and _attack_buffer_timer > 0.0:
			_end_dash()
			if absf(dir) > 0.05:
				_set_facing(1 if dir > 0.0 else -1)
			_start_dash_thrust()
		else:
			var dash_p := 1.0 - clampf(_dash_timer / dash_duration, 0.0, 1.0)
			var speed_curve := lerpf(1.14, 0.72, pow(dash_p, 1.6))
			velocity.x = float(_facing) * dash_speed * speed_curve
			velocity.y = 0.0
			move_and_slide()
			var on_floor_dash := is_on_floor()
			if _dash_timer <= 0.0:
				_end_dash()
			_update_pose(dt, on_floor_dash, dir)
			_was_on_floor = on_floor_dash
			_prev_velocity = velocity
			return

	# 松手释放蓄力满月处决（高优先级：随时可衔接出手！）
	if release_charged:
		if absf(dir) > 0.05:
			_set_facing(1 if dir > 0.0 else -1)
		_start_charged_finisher()

	# 攻击状态推进与《空洞/九日》极简克制取消逻辑
	if _is_attacking:
		var was_preparing := _attack_timer < 0.0
		_attack_timer += dt
		if was_preparing and _attack_timer >= 0.0:
			if anim_player:
				anim_player.speed_scale = _swing_anim_speed
			match _attack_kind:
				"dash_thrust":
					_play_sfx("dash_slash", -3.0, 0.05)
				"charged_finisher":
					_play_sfx("heavy_slash", -2.5, 0.04)
				"slash_1", "slash_2":
					_play_sfx(_attack_kind, -3.0, 0.07, 0.96)
		if not hk_sword_mode:
			_process_attack_hits()

		var chain_start := (0.245 if _attack_kind == "slash_1" else 0.300) if hk_sword_mode else 0.145
		var cancel_time := 0.265 if hk_sword_mode else 0.195
		if _attack_kind == "dash_thrust":
			chain_start = 0.280 if hk_sword_mode else 0.210
			cancel_time = 0.285
		elif _attack_kind == "charged_finisher":
			chain_start = 0.360 if hk_sword_mode else 0.420
			cancel_time = 0.390 if hk_sword_mode else 0.480
		elif _attack_kind == "up_slash" or _attack_kind == "down_pogo":
			chain_start = 0.260 if hk_sword_mode else 0.155
			cancel_time = 0.245 if hk_sword_mode else 0.200

		var can_chain := _attack_timer >= chain_start and _attack_cooldown_timer <= 0.0
		var can_cancel := _attack_timer >= cancel_time

		if can_chain and _attack_buffer_timer > 0.0:
			if absf(dir) > 0.05:
				_set_facing(1 if dir > 0.0 else -1)
			_start_attack(on_floor_before)
		elif can_cancel and (_jump_buffer_timer > 0.0 or (absf(dir) > 0.05 and _attack_timer >= cancel_time + 0.02)):
			_end_attack()
		elif _attack_timer >= _attack_duration:
			_end_attack()
	else:
		if _combo_window_timer > 0.0:
			_combo_window_timer = maxf(_combo_window_timer - dt, 0.0)
			if _combo_window_timer <= 0.0:
				_combo_step = 0
		if _attack_buffer_timer > 0.0:
			if _dash_attack_window > 0.0:
				if absf(dir) > 0.05:
					_set_facing(1 if dir > 0.0 else -1)
				_start_dash_thrust()
			elif _attack_cooldown_timer <= 0.0:
				if absf(dir) > 0.05:
					_set_facing(1 if dir > 0.0 else -1)
				_start_attack(on_floor_before)

	# 重力（《空洞/九日》手感核心：跳跃最高点 Apex 微悬停增强操控精度 + 果断下落 + 终端速度封顶防失控）
	if not is_on_floor():
		var mult := 1.0
		if absf(velocity.y) < apex_vy_threshold:
			mult = apex_gravity_multiplier
		elif velocity.y > 0.0:
			mult = fall_gravity_multiplier
		if _air_stall_timer > 0.0:
			_air_stall_timer = maxf(_air_stall_timer - dt, 0.0)
			velocity.y = minf(velocity.y + _base_gravity * 0.55 * dt, air_attack_stall_vy)
		else:
			velocity.y = minf(velocity.y + _base_gravity * gravity_scale * mult * dt, max_fall_speed)
		_coyote_timer = maxf(_coyote_timer - dt, 0.0)
	else:
		_coyote_timer = coyote_time
		_air_stall_timer = 0.0

	# 跳跃 + 可变跳跃高度（起跳随时可打断攻击后摇）
	var did_jump := false
	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
		if _is_attacking and _attack_timer >= 0.07:
			_end_attack()
		if not _is_attacking:
			velocity.y = jump_velocity
			_coyote_timer = 0.0
			_jump_buffer_timer = 0.0
			_is_landing = false
			did_jump = true
			_apply_vertical_impulse(2.2)
			_spawn_ground_dust("jump", 0.75)
			_play_sfx("jump", -8.0, 0.08)

	if jump_release and velocity.y < 0.0:
		velocity.y *= 0.36

	# 左右移动（零溜冰感反向急刹 + 命中微反冲 + 轻挥 100% 保持自由走位）
	var on_floor_now := is_on_floor()
	var cur_accel := acceleration if on_floor_now else (acceleration * air_accel_multiplier)
	var cur_fric := friction if on_floor_now else (friction * 0.68)

	# 命中反冲平滑衰减（绝不在边跑边砍时暴力锁死输入或把速度倒刹停脚！）
	var active_recoil_vx := 0.0
	if _hit_recoil_timer > 0.0:
		_hit_recoil_timer = maxf(_hit_recoil_timer - dt, 0.0)
		active_recoil_vx = _hit_recoil_vel_x
		_hit_recoil_vel_x = move_toward(_hit_recoil_vel_x, 0.0, (4400.0 if _hit_recoil_is_heavy else 3600.0) * dt)
		if _hit_recoil_timer <= 0.0:
			_hit_recoil_vel_x = 0.0
			_hit_recoil_is_heavy = false

	var grounded_sword_cleave := _is_attacking and hk_sword_mode and on_floor_now and not _attack_is_air and _attack_kind in ["slash_1", "slash_2"] and _attack_timer < SLASH_FULL_SPEED

	if _hit_recoil_timer > 0.0 and absf(dir) <= 0.05:
		# 站桩命中：克制的后滑反冲（下肢锁定在稳健攻击站姿，绝不抽搐切成倒退跑步）
		velocity.x = active_recoil_vx
	elif _lunge_timer > 0.0:
		_lunge_timer = maxf(_lunge_timer - dt, 0.0)
		velocity.x = _lunge_vel_x
		_lunge_vel_x = move_toward(_lunge_vel_x, 0.0, 3400.0 * dt)
	elif _is_attacking and not _attack_is_air and (_attack_kind == "dash_thrust" or _attack_kind == "charged_finisher"):
		var atk_target_vx := dir * move_speed * 0.30 + (active_recoil_vx * 0.75 if _hit_recoil_is_heavy else 0.0)
		velocity.x = move_toward(velocity.x, atk_target_vx, cur_fric * 1.15 * dt)
	elif grounded_sword_cleave:
		# 起手前踏结束后短暂站稳，松开弓步时按当前方向平滑恢复跑速。
		var control := smoothstep(SLASH_STEP_RELEASE, SLASH_FULL_SPEED, _attack_timer)
		var poise_target_vx := dir * move_speed * control + active_recoil_vx * 0.25
		velocity.x = move_toward(velocity.x, poise_target_vx, cur_fric * 1.05 * dt)
	else:
		if absf(dir) > 0.01:
			# 核心手感秘诀：当输入方向与当前惯性相反时，激活 3.2x 极速折返制动，彻底消灭“转头后脚底往前滑”！
			var is_reversing := absf(velocity.x) > 25.0 and signf(dir) != signf(velocity.x)
			var eff_accel := cur_accel * (turn_accel_multiplier if is_reversing else 1.0)
			# 空中或收招期移动：极轻阻力微顿，脚步/空战 100% 连贯不停！
			var recoil_nudge := active_recoil_vx * (0.65 if _hit_recoil_is_heavy else 0.22)
			var target_vx := dir * move_speed + recoil_nudge
			velocity.x = move_toward(velocity.x, target_vx, eff_accel * dt)
			if not _is_attacking:
				if is_reversing and on_floor_now and absf(velocity.x) > move_speed * 0.65:
					_spawn_ground_dust("land", 0.35)
				_set_facing(1 if dir > 0.0 else -1)
		else:
			velocity.x = move_toward(velocity.x, 0.0, cur_fric * dt)

	var pre_move_vy := velocity.y
	move_and_slide()

	# 检测落地瞬间（深屈膝吸震 + 贴地尘烟 + 轻微砸地微震）
	var on_floor := is_on_floor()
	if on_floor and not _was_on_floor and pre_move_vy > 140.0:
		var impact := clampf(pre_move_vy / 840.0, 0.30, 1.25)
		_apply_vertical_impulse(impact * 3.4)
		_spawn_ground_dust("land", impact)
		_play_sfx("land", lerpf(-13.0, -4.5, clampf(impact, 0.0, 1.0)), 0.08)
		if impact >= 0.45:
			_trigger_camera_shake(impact * 3.0, 0.085, Vector2(0.0, 1.0))
			_trigger_blink(1.35, false)
		if not _is_attacking and absf(dir) < 0.08:
			_is_landing = true
			_land_timer = 0.16

	if _is_landing:
		_land_timer -= dt
		if _land_timer <= 0.0 or absf(dir) > 0.05 or not on_floor or _is_attacking:
			_is_landing = false

	_update_animation(on_floor, dir, did_jump)
	_update_pose(dt, on_floor, dir)
	if hk_sword_mode and _is_attacking:
		_process_hk_sword_hits()
	_was_on_floor = on_floor
	_prev_velocity = velocity


func _update_pose(dt: float, on_floor: bool, move_dir: float) -> void:
	if anim_player:
		anim_player.advance(dt)
	_update_rig_turn_and_lean(dt, move_dir, on_floor)
	if not _is_dashing:
		_apply_lower_body_locomotion(dt, on_floor, move_dir)
		_apply_attack_foot_planting(dt, on_floor)
	_apply_locomotion_pose(on_floor)
	_apply_sword_pose(dt)
	_update_dagger_grip(dt)
	_update_sword_manifest(dt)
	_solve_two_hand_sword_ik()
	_update_arm_z_order()
	_update_dagger_glow(dt)
	_update_ground_shadow(on_floor)
	_update_blink(dt)
	_update_secondary_physics(dt)


func _apply_locomotion_pose(on_floor: bool) -> void:
	if _is_dashing:
		# 突进时头部反向抵消躯干前倾，前臂收近胸口。
		bone_head.rotation = -0.72 * (bone_hip.rotation + bone_torso.rotation)
		bone_arm1_upper.rotation = 0.56
		bone_arm1_lower.rotation = -0.44
		bone_arm2_upper.rotation = -0.7
		bone_arm2_lower.rotation = -1.0
		return
	if _is_attacking:
		return
	if not on_floor:
		var falling := smoothstep(-380.0, 520.0, velocity.y)
		var tuck := 1.0 - smoothstep(-100.0, 720.0, velocity.y)
		bone_thigh2.rotation -= 0.28 * tuck
		bone_shin2.rotation += 0.26 * tuck
		bone_arm1_upper.rotation += 0.22 * falling
		bone_arm2_upper.rotation -= 0.16 * falling
		bone_head.rotation += lerpf(-0.06, 0.08, falling)
	elif anim_player and anim_player.current_animation == "run":
		bone_torso.rotation *= 0.8
		bone_head.rotation = -0.86 * (bone_hip.rotation + bone_torso.rotation)
		bone_arm1_lower.rotation = clampf(bone_arm1_lower.rotation, -1.12, -0.40)
		bone_arm2_lower.rotation = clampf(bone_arm2_lower.rotation, -1.12, -0.40)


func _start_dash(on_floor: bool) -> void:
	_dash_buffer_timer = 0.0
	if _is_attacking:
		_end_attack()
	_is_landing = false
	_is_dashing = true
	_plant_w = 0.0
	_charge_pose_blend = 0.0
	_dash_timer = dash_duration
	_dash_cooldown_timer = dash_cooldown
	if not on_floor:
		_air_dash_available = false
	velocity.x = float(_facing) * dash_speed * 1.12
	velocity.y = 0.0
	_play_attack_anim("dash")
	_trigger_blink(1.45, false)
	_play_sfx("dash", -5.0, 0.07)

	# 强力风阻冲量：红披风、长发与四层裙摆顺着疾冲瞬间分层呼啸后扬！
	_drag_vel.x -= 280.0
	_cloak_drag_vel.x -= 760.0
	_apply_skirt_impulse(2.85, -0.85)
	_spr_cloak_front.y += 1.65
	_spr_cloak_back.y += 1.85
	_spr_hair_back.y += 1.05
	_spr_hair_side_back.y += 1.15
	if on_floor:
		_spawn_ground_dust("dash", 1.0)

	var trail := DASH_VFX_SCRIPT.new()
	get_parent().add_child(trail)
	trail.start_trail(self, _facing)
	_active_dash_vfx = trail


func _end_dash() -> void:
	_is_dashing = false
	_dash_attack_window = 0.11
	if is_instance_valid(_active_dash_vfx) and _active_dash_vfx.has_method("stop_tracking"):
		_active_dash_vfx.stop_tracking()
	_active_dash_vfx = null
	# 保留顺滑出冲惯性（不急刹），衔接奔跑或突刺如丝绸般流畅
	velocity.x = float(_facing) * move_speed * 0.85


func _start_dash_thrust() -> void:
	_attack_buffer_timer = 0.0
	_dash_attack_window = 0.0
	_is_attacking = true
	_attack_is_air = false
	_attack_is_dash = true
	_attack_kind = "dash_thrust"
	_is_landing = false
	_attack_timer = -EXTRA_WINDUP
	_cancel_pending_sweep()
	_attack_hit_stage = 0
	_attack_duration = 0.46
	_attack_cooldown_timer = (sword_attack_cooldown + 0.06) if hk_sword_mode else 0.24
	_charge_pose_blend = 0.0
	_grip_mode = "thrust"
	_lunge_timer = 0.12
	_lunge_vel_x = float(_facing) * 580.0
	_summon_sword()
	_play_attack_anim("attack_dash", 1.08)
	_apply_slash_cloak_impulse(2.05, -0.15)


func _start_charged_finisher() -> void:
	_attack_buffer_timer = 0.0
	_dash_attack_window = 0.0
	_is_attacking = true
	_attack_is_air = not is_on_floor()
	_attack_is_dash = false
	_attack_kind = "charged_finisher"
	_is_landing = false
	_attack_timer = -EXTRA_WINDUP
	_cancel_pending_sweep()
	_attack_hit_stage = 0
	_attack_duration = 0.46 if hk_sword_mode else 0.72
	_attack_cooldown_timer = (sword_attack_cooldown + 0.12) if hk_sword_mode else 0.44
	_charge_pose_blend = 0.0
	_grip_mode = "finisher"
	_summon_sword()
	if hk_sword_mode:
		# 地面重斩靠跨步发力，空中重斩保留短暂滞空。
		if _attack_is_air:
			velocity.y = minf(velocity.y, -140.0)
			_air_stall_timer = 0.14
		_lunge_timer = 0.15
		_lunge_vel_x = float(_facing) * 280.0
		if anim_player and anim_player.has_animation("sword_heavy_spin"):
			_play_attack_anim("sword_heavy_spin", 1.04, 0.03)
		elif anim_player and anim_player.has_animation("sword_slash_1"):
			_play_attack_anim("sword_slash_1", 0.85, 0.03)
	else:
		_lunge_timer = 0.0
		_lunge_vel_x = 0.0
		if _attack_is_air:
			_air_stall_timer = 0.22
			velocity.y = minf(velocity.y, 20.0)
		_play_attack_anim("attack_4", 1.18)
	_apply_slash_cloak_impulse(2.55, -0.45)


func _start_attack(on_floor: bool) -> void:
	_attack_buffer_timer = 0.0
	_is_attacking = true
	_attack_is_dash = false
	_attack_is_air = not on_floor
	_is_landing = false
	_attack_timer = -EXTRA_WINDUP
	_cancel_pending_sweep()
	_attack_hit_stage = 0
	_lunge_timer = 0.0
	_lunge_vel_x = 0.0
	_charge_pose_blend = 0.0
	_summon_sword()

	# 已暂移除跳劈下劈与上劈，统一为更契合小红帽修长哥特长剑气质的「2段沉稳挥砍（地面微踏步发力 / 空中全自由机动）」！
	_combo_step = 2 if _combo_step == 1 else 1
	_combo_window_timer = 0.56 if hk_sword_mode else 0.32
	_attack_cooldown_timer = (sword_combo_cooldown if _combo_step == 1 else sword_attack_cooldown) if hk_sword_mode else 0.17
	if on_floor and hk_sword_mode:
		# 方案 B：地面起手极克制的顺势微前踏发力（0.075s），让每一剑自带向前劈砍的弓步重量感！
		_lunge_timer = 0.075
		_lunge_vel_x = float(_facing) * (175.0 if _combo_step == 1 else 190.0)
	elif not on_floor:
		_air_stall_timer = 0.02 if hk_sword_mode else 0.06
		velocity.y = minf(velocity.y, air_attack_stall_vy + 35.0)

	if _combo_step == 1:
		_attack_kind = "slash_1"
		_grip_mode = "slash_1"
		_attack_duration = 0.38 if hk_sword_mode else 0.32
		if hk_sword_mode and anim_player and anim_player.has_animation("sword_slash_1"):
			_play_attack_anim("sword_slash_1", 1.02, 0.03)
		else:
			_play_attack_anim("attack_1" if on_floor else "attack_air", 1.30)
		_apply_slash_cloak_impulse(1.95 if hk_sword_mode else 0.95, -0.38 if hk_sword_mode else -0.22)
	else:
		_attack_kind = "slash_2"
		_grip_mode = "slash_2"
		_attack_duration = 0.38 if hk_sword_mode else 0.35
		if hk_sword_mode and anim_player and anim_player.has_animation("sword_slash_2"):
			_play_attack_anim("sword_slash_2", 1.02, 0.03)
		else:
			_play_attack_anim("attack_2", 1.28)
		_apply_slash_cloak_impulse(2.05 if hk_sword_mode else 1.05, 0.42 if hk_sword_mode else 0.24)


func _end_attack() -> void:
	_cancel_pending_sweep()
	_is_attacking = false
	_attack_is_air = false
	_attack_is_dash = false
	_grip_mode = "idle"
	if anim_player:
		anim_player.speed_scale = 1.0


func _play_attack_anim(anim_name: String, spd: float = 1.0, blend: float = 0.03) -> void:
	if anim_player and anim_player.has_animation(anim_name):
		_swing_anim_speed = spd
		anim_player.speed_scale = spd * 0.20 if _is_attacking and _attack_timer < 0.0 else spd
		if anim_player.current_animation == anim_name:
			anim_player.seek(0.0, true)
		anim_player.play(anim_name, blend)
		if blend <= 0.001:
			anim_player.advance(0.0)


func _process_attack_hits() -> void:
	if _attack_kind == "dash_thrust":
		# 冲刺派生疾步突刺：主动爆发穿刺技
		if _attack_hit_stage == 0 and _attack_timer >= 0.055:
			_attack_hit_stage = 1
			_dagger_glow = maxf(_dagger_glow, 0.90)
			var thrust_y := (dagger_mount.global_position.y + 16.0) if dagger_mount else (global_position.y - 108.0)
			_spawn_thrust_vfx(dagger_mount, Vector2(-12.0, 16.0), 278.0, 78.0, 0.0, 0.30, 1.14, true, 10)
			_apply_pierce_burst_hit([16, 24], dagger_thrust_reach + 28.0, -108.0, 92.0, 0.0, true, 0.068, 10.5, thrust_y, 1.16)
		return

	if _attack_kind == "charged_finisher":
		# 长按蓄力满月处决（主动重招！）
		if _attack_hit_stage == 0 and _attack_timer >= 0.042:
			_attack_hit_stage = 1
			_spawn_charge_flash_vfx()
		elif _attack_hit_stage == 1 and _attack_timer >= 0.130:
			_attack_hit_stage = 2
			_lunge_timer = 0.095
			_lunge_vel_x = float(_facing) * (attack_lunge_finisher * 0.82)
		elif _attack_hit_stage == 2 and _attack_timer >= 0.172:
			_attack_hit_stage = 3
			_dagger_glow = 1.25
			_apply_skirt_impulse(2.20, -0.65)
			_cloak_drag_vel.x -= 560.0
			_spawn_finisher_execution_vfx()
			if is_on_floor():
				_spawn_ground_dust("slam", 1.0)
			_apply_pierce_burst_hit([16, 18, 38], dagger_finisher_reach + 62.0, -118.0, 152.0, 52.0, false, 0.105, 16.5, global_position.y - 116.0, 1.35)
		return

	if _attack_kind == "down_pogo":
		# 空中下劈：轻巧敏捷的匕首小弧 -> 命中时只给克制小跳弹起（绝不飞天！并有 0.26s 冷却防连叠上天）
		if _attack_hit_stage == 0 and _attack_timer >= 0.040:
			_attack_hit_stage = 1
			_dagger_glow = maxf(_dagger_glow, 0.48)
			_spawn_arc_slash_vfx(Vector2(10.0, -24.0), 106.0, 64.0, 28.0, 162.0, 18.0, 0.0, 0.165, 1.00, false, 3)
			var did_pogo := _apply_directional_melee_hit(11, -82.0, 102.0, 14.0, 86.0, 90.0, false, 0.028, 4.8, global_position.y + 6.0, 0.96, Vector2(0.0, 1.0))
			if did_pogo and _pogo_cooldown <= 0.0:
				_pogo_cooldown = 0.26
				velocity.y = -440.0
				_air_dash_available = true
				_air_stall_timer = 0.0
				_apply_vertical_impulse(1.25)
		return

	if _attack_kind == "up_slash":
		# 防空上劈：轻灵紧致匕首上挑弧
		if _attack_hit_stage == 0 and _attack_timer >= 0.040:
			_attack_hit_stage = 1
			_dagger_glow = maxf(_dagger_glow, 0.46)
			_spawn_arc_slash_vfx(Vector2(8.0, -184.0), 106.0, 64.0, 28.0, -162.0, -18.0, 0.0, 0.165, 1.00, false, 3)
			_apply_directional_melee_hit(11, -82.0, 102.0, -190.0, 86.0, -90.0, false, 0.024, 4.2, global_position.y - 195.0, 0.94, Vector2(0.0, -1.0))
		return

	if _attack_kind == "slash_1":
		# 匕首轻攻1段：迅捷紧凑细弧（零强位移、零卡脚后坐力、22ms 轻爽顿帧，边走边砍行云流水！）
		if _attack_hit_stage == 0 and _attack_timer >= 0.040:
			_attack_hit_stage = 1
			_dagger_glow = maxf(_dagger_glow, 0.44)
			_spawn_arc_slash_vfx(Vector2(18.0, -116.0), 122.0, 66.0, 28.0, -104.0, 48.0, -5.0, 0.165, 0.98, false, 3)
			_apply_melee_hit(11, dagger_reach - 18.0, -112.0, 86.0, 36.0, false, 0, 0.022, 4.2, global_position.y - 116.0, 0.92)
	elif _attack_kind == "slash_2":
		# 匕首轻攻2段：迅捷紧凑反撩细弧
		if _attack_hit_stage == 0 and _attack_timer >= 0.044:
			_attack_hit_stage = 1
			_dagger_glow = maxf(_dagger_glow, 0.48)
			_spawn_arc_slash_vfx(Vector2(20.0, -118.0), 128.0, 72.0, 30.0, 104.0, -54.0, 5.0, 0.175, 1.00, false, 3)
			_apply_melee_hit(12, dagger_reach - 12.0, -116.0, 90.0, -38.0, false, 0, 0.024, 4.6, global_position.y - 118.0, 0.95)


func _cancel_pending_sweep() -> void:
	if is_instance_valid(_pending_sweep):
		_pending_sweep.queue_free()
		_pending_sweep = null


# 命中前按动作时间推进剑锋。命中后剑光留在世界坐标，独立完成收尾。
func _advance_sword_sweep() -> void:
	if _attack_hit_stage != 0 or not SwordMotion.CONTACT.has(_attack_kind):
		return
	var contact: float = SwordMotion.CONTACT[_attack_kind]
	var lead := 0.084 if _attack_kind == "charged_finisher" else (0.046 if _attack_is_dash else 0.063)
	var t := clampf(1.0 + (_attack_timer - contact) / lead, 0.0, 1.0)
	if t <= 0.0:
		return
	if not is_instance_valid(_pending_sweep):
		# Fit the silver edge to the tip sampled from the three different sword poses.
		# The wider pressure wave covers the remainder of the original attack range.
		match _attack_kind:
			"dash_thrust":
				_spawn_hk_dash_slash_vfx()
			"charged_finisher":
				_spawn_hk_arc_slash_vfx(Vector2(33.0, -173.0), 241.0, 221.0, 103.0, -130.0, 57.0, 0.0, 0.27, true)
			"slash_1":
				_spawn_hk_arc_slash_vfx(Vector2(60.0, -183.0), 200.0, 214.0, 60.0, -144.0, 60.0, 0.0, 0.168, false)
			"slash_2":
				_spawn_hk_arc_slash_vfx(Vector2(38.0, -185.0), 214.0, 209.0, 63.0, 58.0, -124.0, 0.0, 0.172, false)
	if _attack_is_dash:
		_pending_sweep.global_position = _get_sword_world_axis().origin
	else:
		_pending_sweep.global_position = global_position + _sweep_offset
	_pending_sweep.set_windup(t)
	if _attack_timer >= contact:
		_pending_sweep = null


func _on_hk_sword_swing(_did_hit: bool, _kind: String, _reach: float, _center_y_off: float, _half_h: float, _angle_deg: float, _heavy: bool) -> void:
	pass


func _on_hk_heavy_slam() -> void:
	pass


func _process_hk_sword_hits() -> void:
	_advance_sword_sweep()
	if _attack_kind == "dash_thrust":
		if _attack_hit_stage == 0 and _attack_timer >= SwordMotion.CONTACT["dash_thrust"]:
			_attack_hit_stage = 1
			_dagger_glow = maxf(_dagger_glow, 0.76)
			var did_hit := _apply_melee_hit(26, sword_dash_reach, -118.0, 108.0, 0.0, true, 0, 0.055, 10.0, global_position.y - 118.0, 1.24)
			if did_hit:
				_trigger_hit_recoil(165.0, 0.050, true)
			_on_hk_sword_swing(did_hit, _attack_kind, sword_dash_reach, -118.0, 108.0, 0.0, true)
		return

	if _attack_kind == "charged_finisher":
		if _attack_hit_stage == 0 and _attack_timer >= SwordMotion.CONTACT["charged_finisher"]:
			_attack_hit_stage = 1
			_dagger_glow = 1.08
			_apply_skirt_impulse(2.35, -0.56)
			_cloak_drag_vel.x -= 540.0
			var did_hit := _apply_melee_hit(45, sword_finisher_reach + 48.0, -142.0, 205.0, 38.0, true, 0, 0.075, 13.0, global_position.y - 122.0, 1.44)
			if did_hit:
				_trigger_hit_recoil(200.0, 0.060, true)
			_on_hk_sword_swing(did_hit, _attack_kind, sword_finisher_reach + 48.0, -142.0, 205.0, 38.0, true)
		elif _attack_hit_stage == 1 and _attack_timer >= 0.190 and is_on_floor():
			_attack_hit_stage = 2
			_spawn_ground_dust("slam", 0.78)
			_play_sfx("land", -6.0, 0.06)
			_on_hk_heavy_slam()
		return

	if _attack_kind == "slash_1":
		if _attack_hit_stage == 0 and _attack_timer >= SwordMotion.CONTACT["slash_1"]:
			_attack_hit_stage = 1
			_dagger_glow = maxf(_dagger_glow, 0.52)
			var did_hit := _apply_melee_hit(20, sword_reach, -122.0, 122.0, 28.0, false, 0, 0.038, 7.6, global_position.y - 122.0, 1.12)
			if did_hit:
				_trigger_hit_recoil(115.0, 0.042, false)
			_on_hk_sword_swing(did_hit, _attack_kind, sword_reach, -122.0, 122.0, 28.0, false)
	elif _attack_kind == "slash_2":
		if _attack_hit_stage == 0 and _attack_timer >= SwordMotion.CONTACT["slash_2"]:
			_attack_hit_stage = 1
			_dagger_glow = maxf(_dagger_glow, 0.56)
			var did_hit := _apply_melee_hit(22, sword_reach + 10.0, -124.0, 124.0, -30.0, false, 0, 0.038, 8.0, global_position.y - 124.0, 1.14)
			if did_hit:
				_trigger_hit_recoil(115.0, 0.042, false)
			_on_hk_sword_swing(did_hit, _attack_kind, sword_reach + 10.0, -124.0, 124.0, -30.0, false)


func _trigger_hit_recoil(speed: float, duration: float, is_heavy: bool = false) -> void:
	_hit_recoil_vel_x = -float(_facing) * speed
	_hit_recoil_timer = maxf(_hit_recoil_timer, duration)
	_hit_recoil_is_heavy = _hit_recoil_is_heavy or is_heavy


func _spawn_hk_arc_slash_vfx(
	body_offset: Vector2,
	rx: float,
	ry: float,
	thickness: float,
	start_deg: float,
	end_deg: float,
	tilt_deg: float,
	duration: float,
	is_heavy: bool
) -> void:
	var vfx := SLASH_VFX_SCRIPT.new()
	_sweep_offset = Vector2(body_offset.x * float(_facing), body_offset.y)
	get_parent().add_child(vfx)
	_pending_sweep = vfx
	vfx.violet_slash = _violet_slash
	if not _violet_slash and SLASH_VFX_SCRIPT.active_style_mode == 2 and not _dagger_sprites.is_empty():
		var reach := sword_finisher_reach + 48.0 if is_heavy else sword_reach + (10.0 if _attack_kind == "slash_2" else 0.0)
		vfx.follow_sword(self, _dagger_sprites[0] as Sprite2D, _sweep_offset, reach)
	vfx.setup_hk_arc_slash(_facing, rx, ry, thickness, start_deg, end_deg, tilt_deg, duration, is_heavy)


func _spawn_hk_dash_slash_vfx() -> void:
	var blade := _get_sword_world_axis()
	var vfx := SLASH_VFX_SCRIPT.new()
	get_parent().add_child(vfx)
	vfx.global_position = blade.origin
	var reach := sword_dash_reach - absf(vfx.global_position.x - global_position.x)
	_pending_sweep = vfx
	vfx.violet_slash = _violet_slash
	vfx.setup_hk_dash_slash(_facing, maxf(reach, 180.0), 0.185)


func _spawn_ground_dust(kind: String, strength: float = 1.0) -> void:
	var dust := GROUND_DUST_SCRIPT.new()
	dust.global_position = global_position
	get_parent().add_child(dust)
	if kind == "land":
		dust.setup_land_or_jump(strength, true)
	elif kind == "jump":
		dust.setup_land_or_jump(strength, false)
	elif kind == "dash":
		dust.setup_dash_kick(_facing)
	elif kind == "slam":
		dust.setup_finisher_slam(_facing)


func _spawn_arc_slash_vfx(
	body_offset: Vector2,
	rx: float,
	ry: float,
	thickness: float,
	start_deg: float,
	end_deg: float,
	tilt_deg: float,
	duration: float,
	intensity: float,
	with_secondary_arc: bool,
	particle_count: int
) -> void:
	var vfx := SLASH_VFX_SCRIPT.new()
	vfx.global_position = global_position + Vector2(body_offset.x * float(_facing), body_offset.y)
	get_parent().add_child(vfx)
	vfx.setup_arc_slash(_facing, rx, ry, thickness, start_deg, end_deg, tilt_deg, duration, intensity, with_secondary_arc, particle_count)


func _spawn_thrust_vfx(
	mount: Node2D,
	local_off: Vector2,
	length: float,
	cone_width: float,
	tilt_deg: float,
	duration: float,
	intensity: float,
	is_heavy: bool,
	particle_count: int
) -> void:
	var vfx := SLASH_VFX_SCRIPT.new()
	var origin := mount.global_position if mount else (global_position + Vector2(36.0 * float(_facing), -110.0))
	vfx.global_position = origin + Vector2(local_off.x * float(_facing), local_off.y)
	get_parent().add_child(vfx)
	vfx.setup_dagger_thrust(_facing, length, cone_width, tilt_deg, duration, intensity, is_heavy, particle_count)


func _spawn_charge_flash_vfx() -> void:
	var vfx := SLASH_VFX_SCRIPT.new()
	get_parent().add_child(vfx)
	vfx.global_position = global_position + Vector2(-14.0 * float(_facing), -180.0 if hk_sword_mode else -226.0)
	if hk_sword_mode and not _dagger_sprites.is_empty():
		vfx.follow_glint(_dagger_sprites[0] as Sprite2D)
	vfx.setup_charge_flash(_facing, 0.145 if hk_sword_mode else 0.165, hk_sword_mode)


func _trigger_parry_test() -> void:
	# 实机弹刀试听与手感模拟：弹刀金属声 + 刀口火花闪光 + 硬脆小定帧与震屏
	_play_sfx("parry", -1.2, 0.03, 1.0)
	_dagger_glow = 1.25
	_trigger_hitstop(0.048, 0.02)
	_trigger_camera_shake(9.0, 0.095, Vector2(-float(_facing), -0.25))
	var vfx := SLASH_VFX_SCRIPT.new()
	vfx.global_position = global_position + Vector2(68.0 * float(_facing), -136.0)
	get_parent().add_child(vfx)
	vfx.setup_charge_flash(_facing, 0.16, true)


func _spawn_finisher_execution_vfx() -> void:
	var vfx := SLASH_VFX_SCRIPT.new()
	var y_off := -122.0
	vfx.global_position = global_position + Vector2(24.0 * float(_facing), y_off)
	get_parent().add_child(vfx)
	vfx.setup_finisher_execution(_facing, -y_off, 0.54, 1.24)


func _refine_hit(enemy: Node2D, point: Vector2, near_x: float, far_x: float, y: float, half_h: float) -> Vector2:
	if not enemy.has_method("melee_contact"):
		return point
	var start_x := near_x if _facing > 0 else -far_x
	var area := Rect2(global_position + Vector2(start_x, y - half_h), Vector2(far_x - near_x, half_h * 2.0))
	return enemy.melee_contact(area, global_position.x, point.y, _facing)


func _deliver_hit(enemy, damage, angle, heavy_feedback, index, point, wound) -> bool:
	# Dash thrust and burst finishers can shake the camera without breaking armor.
	if enemy.has_method("take_impact"):
		return enemy.take_impact(damage, _facing, angle, Impact.force_for(_attack_kind), index, point, wound)
	return enemy.take_hit(damage, _facing, angle, heavy_feedback, index, point, wound)

func _apply_pierce_burst_hit(
	damages: Array,
	reach: float,
	center_y_off: float,
	half_height: float,
	slash_angle_deg: float,
	is_thrust: bool = true,
	hitstop_dur: float = 0.044,
	shake_power: float = 8.0,
	impact_world_y: float = NAN,
	wound_scale: float = 1.15
) -> void:
	var hit_any := false
	var contact := global_position
	var killed_any := false
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not (enemy is Node2D):
			continue
		if enemy.has_method("is_alive") and not enemy.is_alive():
			continue
		var target_pos: Vector2 = enemy.get_hit_center() if enemy.has_method("get_hit_center") else enemy.global_position
		var target_ext: Vector2 = enemy.get_hit_extents() if enemy.has_method("get_hit_extents") else Vector2(36.0, 80.0)
		var dx := (target_pos.x - global_position.x) * float(_facing)
		var dy := absf(target_pos.y - (global_position.y + center_y_off))
		if dx >= -26.0 - target_ext.x and dx <= reach + target_ext.x and dy <= half_height + target_ext.y:
			# 精确命中点：X 位于受击面略入躯干处，Y 严格对齐本次刀光/突刺的真实高度！
			var hit_y := target_pos.y if is_nan(impact_world_y) else clampf(impact_world_y, target_pos.y - target_ext.y * 0.72, target_pos.y + target_ext.y * 0.65)
			var hit_pos := Vector2(target_pos.x - float(_facing) * (target_ext.x * 0.25), hit_y)
			hit_pos = _refine_hit(enemy, hit_pos, -26.0, reach, center_y_off, half_height)
			if not hit_pos.is_finite():
				continue
			if enemy.has_method("take_pierce_burst"):
				if bool(enemy.take_pierce_burst(damages, _facing, slash_angle_deg, is_thrust, hit_pos, wound_scale)):
					killed_any = true
			elif enemy.has_method("take_hit"):
				for idx in range(damages.size()):
					if _deliver_hit(enemy, int(damages[idx]), slash_angle_deg, idx == damages.size() - 1, idx, hit_pos, wound_scale):
						killed_any = true
			if not hit_any or global_position.distance_squared_to(hit_pos) < global_position.distance_squared_to(contact):
				contact = hit_pos
			hit_any = true

	if hit_any:
		var direction := Vector2(float(_facing), 0.15 if is_thrust else 0.55)
		_confirm_hit(contact, direction, true, killed_any, minf(hitstop_dur, 0.068), shake_power)


func _cache_lower_body_tracks() -> void:
	_lower_tracks.clear()
	if not anim_player:
		return
	var wanted := {
		"RigRoot/Skeleton2D/Hip:position": "hip_pos",
		"RigRoot/Skeleton2D/Hip:rotation": "hip_rot",
		"RigRoot/Skeleton2D/Hip/SkirtRoot:rotation": "skirt_rot",
		"RigRoot/Skeleton2D/Hip/Thigh1:rotation": "thigh1",
		"RigRoot/Skeleton2D/Hip/Thigh1/Shin1:rotation": "shin1",
		"RigRoot/Skeleton2D/Hip/Thigh1/Shin1/Foot1:rotation": "foot1",
		"RigRoot/Skeleton2D/Hip/Thigh2:rotation": "thigh2",
		"RigRoot/Skeleton2D/Hip/Thigh2/Shin2:rotation": "shin2",
		"RigRoot/Skeleton2D/Hip/Thigh2/Shin2/Foot2:rotation": "foot2",
	}
	for aname in ["idle", "run", "jump_rise", "fall"]:
		if not anim_player.has_animation(aname):
			continue
		var anim := anim_player.get_animation(aname)
		var idx_map := {}
		for t in range(anim.get_track_count()):
			var p := String(anim.track_get_path(t))
			if wanted.has(p):
				idx_map[wanted[p]] = t
		_lower_tracks[aname] = {"anim": anim, "tracks": idx_map}


func _apply_lower_body_locomotion(dt: float, on_floor: bool, move_dir: float = 0.0) -> void:
	if not anim_player or _lower_tracks.is_empty():
		return
	var use_split := _is_attacking and (_attack_kind == "slash_1" or _attack_kind == "slash_2")
	var wants_run := absf(move_dir) > 0.05
	var is_moving_legs := wants_run or (absf(velocity.x) > 85.0 and _hit_recoil_timer <= 0.0)
	if hk_sword_mode and use_split and on_floor and (_attack_timer < SLASH_STEP_RELEASE or not is_moving_legs):
		use_split = false
	if not use_split:
		# 非轻攻时同步当前下肢动画进度，确保起手瞬间腿部 0 跳变无缝衔接！
		var cur := String(anim_player.current_animation)
		if _lower_tracks.has(cur):
			_loco_anim_name = cur
			_loco_time = anim_player.current_animation_position
		return

	var target_loco := "idle"
	var spd := 1.0
	if not on_floor:
		target_loco = "jump_rise" if velocity.y < 55.0 else "fall"
	elif is_moving_legs:
		target_loco = "run"
		var eff_vx := maxf(absf(velocity.x), move_speed * 0.72) if wants_run else absf(velocity.x)
		spd = clampf(eff_vx / move_speed, 0.50, 1.18)

	if target_loco != _loco_anim_name:
		_loco_anim_name = target_loco
		_loco_time = 0.24 if target_loco == "jump_rise" else 0.0

	if not _lower_tracks.has(_loco_anim_name):
		return
	var entry: Dictionary = _lower_tracks[_loco_anim_name]
	var anim: Animation = entry["anim"]
	var tracks: Dictionary = entry["tracks"]
	if _loco_anim_name == "jump_rise":
		_loco_time = minf(_loco_time + dt, anim.length)
	else:
		_loco_time = fmod(_loco_time + dt * spd, maxf(anim.length, 0.01))

	# 仅覆写下半身骨骼（骨盆+双腿+双脚），上半身与双臂保留凌厉的匕首斩击姿态，并微收躯干弯折度贴合轻灵匕首感！
	if tracks.has("hip_pos") and bone_hip:
		bone_hip.position = anim.value_track_interpolate(tracks["hip_pos"], _loco_time)
	if tracks.has("hip_rot") and bone_hip:
		bone_hip.rotation = float(anim.value_track_interpolate(tracks["hip_rot"], _loco_time))
	if tracks.has("skirt_rot") and bone_skirt_root:
		bone_skirt_root.rotation = float(anim.value_track_interpolate(tracks["skirt_rot"], _loco_time))
	if tracks.has("thigh1") and bone_thigh1:
		bone_thigh1.rotation = float(anim.value_track_interpolate(tracks["thigh1"], _loco_time))
	if tracks.has("shin1") and bone_shin1:
		bone_shin1.rotation = float(anim.value_track_interpolate(tracks["shin1"], _loco_time))
	if tracks.has("foot1") and bone_foot1:
		bone_foot1.rotation = float(anim.value_track_interpolate(tracks["foot1"], _loco_time))
	if tracks.has("thigh2") and bone_thigh2:
		bone_thigh2.rotation = float(anim.value_track_interpolate(tracks["thigh2"], _loco_time))
	if tracks.has("shin2") and bone_shin2:
		bone_shin2.rotation = float(anim.value_track_interpolate(tracks["shin2"], _loco_time))
	if tracks.has("foot2") and bone_foot2:
		bone_foot2.rotation = float(anim.value_track_interpolate(tracks["foot2"], _loco_time))
	if bone_torso and not hk_sword_mode:
		bone_torso.rotation *= 0.58


func _apply_directional_melee_hit(
	damage: int,
	min_dx: float,
	max_dx: float,
	center_y_off: float,
	half_height: float,
	slash_angle_deg: float,
	is_heavy: bool,
	hitstop_dur: float,
	shake_power: float,
	impact_world_y: float,
	wound_scale: float,
	shake_dir: Vector2
) -> bool:
	var hit_any := false
	var contact := global_position
	var killed_any := false
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not (enemy is Node2D) or not enemy.has_method("take_hit"):
			continue
		if enemy.has_method("is_alive") and not enemy.is_alive():
			continue
		var target_pos: Vector2 = enemy.get_hit_center() if enemy.has_method("get_hit_center") else enemy.global_position
		var target_ext: Vector2 = enemy.get_hit_extents() if enemy.has_method("get_hit_extents") else Vector2(36.0, 80.0)
		var dx := (target_pos.x - global_position.x) * float(_facing)
		var dy := absf(target_pos.y - (global_position.y + center_y_off))
		if dx >= min_dx - target_ext.x and dx <= max_dx + target_ext.x and dy <= half_height + target_ext.y:
			var hit_y := clampf(impact_world_y, target_pos.y - target_ext.y * 0.78, target_pos.y + target_ext.y * 0.65)
			var hit_pos := Vector2(target_pos.x, hit_y)
			hit_pos = _refine_hit(enemy, hit_pos, min_dx, max_dx, center_y_off, half_height)
			if not hit_pos.is_finite():
				continue
			if _deliver_hit(enemy, damage, slash_angle_deg, is_heavy, 0, hit_pos, wound_scale):
				killed_any = true
			if not hit_any or global_position.distance_squared_to(hit_pos) < global_position.distance_squared_to(contact):
				contact = hit_pos
			hit_any = true

	if hit_any:
		_confirm_hit(contact, shake_dir, is_heavy, killed_any, hitstop_dur, shake_power)
	return hit_any


func _apply_melee_hit(
	damage: int,
	reach: float,
	center_y_off: float,
	half_height: float,
	slash_angle_deg: float,
	is_heavy: bool,
	hit_index: int,
	hitstop_dur: float = 0.038,
	shake_power: float = 3.0,
	impact_world_y: float = NAN,
	wound_scale: float = 1.0
) -> bool:
	var hit_any := false
	var contact := global_position
	var killed_any := false
	# 在当帧姿态求解后沿剑身投影命中点。远端剑气沿剑尖高度延伸。
	var blade := _get_sword_world_axis()
	var grip: Vector2 = blade.origin
	var axis: Vector2 = blade.dir
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not (enemy is Node2D) or not enemy.has_method("take_hit"):
			continue
		if enemy.has_method("is_alive") and not enemy.is_alive():
			continue
		var target_pos: Vector2 = enemy.get_hit_center() if enemy.has_method("get_hit_center") else enemy.global_position
		var target_ext: Vector2 = enemy.get_hit_extents() if enemy.has_method("get_hit_extents") else Vector2(36.0, 80.0)
		var dx := (target_pos.x - global_position.x) * float(_facing)
		var dy := absf(target_pos.y - (global_position.y + center_y_off))
		if dx >= -26.0 - target_ext.x and dx <= reach + target_ext.x and dy <= half_height + target_ext.y:
			var hit_x := target_pos.x - float(_facing) * target_ext.x * 0.25
			var hit_y := target_pos.y if is_nan(impact_world_y) else impact_world_y
			if hk_sword_mode and axis.x * _facing > 0.3:
				var along := clampf((hit_x - grip.x) / axis.x, 0.0, 132.0)
				hit_y = grip.y + along * axis.y
			hit_y = clampf(hit_y, target_pos.y - target_ext.y * 0.62, target_pos.y + target_ext.y * 0.65)
			var hit_pos := Vector2(hit_x, hit_y)
			hit_pos = _refine_hit(enemy, hit_pos, -26.0, reach, center_y_off, half_height)
			if not hit_pos.is_finite():
				continue
			if _deliver_hit(enemy, damage, slash_angle_deg, is_heavy, hit_index, hit_pos, wound_scale):
				killed_any = true
			if not hit_any or global_position.distance_squared_to(hit_pos) < global_position.distance_squared_to(contact):
				contact = hit_pos
			hit_any = true

	if hit_any:
		var direction := Vector2(float(_facing), sin(deg_to_rad(slash_angle_deg)) * 0.62)
		_confirm_hit(contact, direction, is_heavy, killed_any, hitstop_dur, shake_power)
	return hit_any


func _confirm_hit(contact: Vector2, direction: Vector2, heavy: bool, killed: bool, stop: float, power: float) -> void:
	_frame_contact(contact, heavy, killed)
	# 让命中姿势直接进入顿帧，避免插值停在前一帧的抬手动作。
	rig_root.reset_physics_interpolation()
	var duration := maxf(stop, 0.074 if heavy else 0.046) if hk_sword_mode else stop
	if killed:
		duration = 0.112
		power = maxf(power * 1.45, 14.5)
	_trigger_hitstop(duration, 0.015 if killed else 0.02)
	var sound := "hit_kill" if killed else ("hit_heavy" if heavy else "hit_light")
	_play_sfx(sound, -1.4 if killed else -2.0, 0.04)
	var shake_duration := 0.15 if killed else (0.118 if heavy else 0.086)
	_trigger_camera_shake(power, shake_duration, direction, HIT_SHAKE_GAIN)


func _frame_contact(contact: Vector2, heavy: bool, killed: bool) -> void:
	if not _cam:
		return
	_shot_zoom = 0.095 if killed else (0.065 if heavy else 0.018)
	_shot_duration = 0.36 if killed else (0.30 if heavy else 0.20)
	_shot_time = _shot_duration
	_shot_offset = ((contact - _cam.get_screen_center_position()) * (0.14 if heavy or killed else 0.035)).limit_length(26.0 if heavy or killed else 6.0)


func _trigger_camera_shake(strength: float, duration: float, dir: Vector2, gain: float = 1.0) -> void:
	_shake_strength = minf(strength * 0.52, 7.0) * gain
	_shake_duration = maxf(duration, _hitstop_timer)
	_shake_timer = _shake_duration
	_shake_dir = dir.normalized() if dir.length_squared() > 0.01 else Vector2.RIGHT
	if _cam:
		_update_camera_shake(0.0, Vector2.ZERO)


func _update_camera_shake(dt: float, framing: Vector2) -> void:
	_shake_timer = maxf(_shake_timer - dt, 0.0)
	var phase := 1.0 - _shake_timer / _shake_duration
	var kick := cos(TAU * phase) * pow(1.0 - phase, 1.5) * _shake_strength
	_cam.offset = _cam_base_offset + framing + _shake_dir * kick


func _hand_angle() -> float:
	return bone_hip.rotation + bone_torso.rotation + bone_arm1_upper.rotation + bone_arm1_lower.rotation + bone_hand1.rotation


func _apply_sword_pose(dt: float) -> void:
	_grip_weight = 0.0
	if not hk_sword_mode or _is_dashing:
		return
	var pose := SwordMotion.HIGH
	if _is_attacking:
		if not SwordMotion.CONTACT.has(_attack_kind):
			return
		var contact_time: float = SwordMotion.CONTACT[_attack_kind]
		var pose_time := _attack_timer
		if _attack_hit_stage == 0 or _hitstop_timer > 0.0:
			pose_time = minf(pose_time, contact_time)
		pose = SwordMotion.sample(_attack_kind, pose_time)
		var windup := smoothstep(-EXTRA_WINDUP, 0.014, _attack_timer)
		if _attack_kind == "charged_finisher":
			windup = 1.0
		_grip_weight = windup * (1.0 - smoothstep(_attack_duration - 0.12, _attack_duration, _attack_timer))
	else:
		var charging := _attack_hold_time >= CHARGE_START_DELAY or _charge_ready
		var rate := 1.0 / CHARGE_RAISE_DURATION if charging else 5.2
		_charge_pose_blend = move_toward(_charge_pose_blend, 1.0 if charging else 0.0, rate * dt)
		_grip_weight = smoothstep(0.0, 1.0, _charge_pose_blend)
	if _grip_weight <= 0.0:
		return

	_grip_angle = pose.z
	bone_torso.rotation = lerp_angle(bone_torso.rotation, pose.w - bone_hip.rotation, _grip_weight)
	bone_head.rotation = lerp_angle(bone_head.rotation, -pose.w * 0.83, _grip_weight)
	var shoulder := pose.x - bone_arm1_lower.position.angle() - pose.w
	var elbow := pose.y + bone_arm1_lower.position.angle() - bone_hand1.position.angle()
	bone_arm1_upper.rotation = lerp_angle(bone_arm1_upper.rotation, shoulder, _grip_weight)
	bone_arm1_lower.rotation = lerp_angle(bone_arm1_lower.rotation, elbow, _grip_weight)
	bone_hand1.rotation = lerp_angle(bone_hand1.rotation, clampf(pose.z - PI * 0.5 - pose.x - pose.y, -0.36, 0.36), _grip_weight)


func _update_arm_z_order() -> void:
	# 袖山留在前披风和领结下。持剑时只让手、袖口与剑柄越过衣料。
	var raised := _grip_weight > 0.15 or (_is_attacking and not hk_sword_mode)
	var near_z := 33 if raised else 20
	dagger_mount.z_index = near_z
	sprite_hand1_fist.z_index = near_z + 1
	sprite_hand1_open.z_index = near_z + 1
	sprite_arm1_lower.z_index = near_z + 2
	sprite_arm1_upper.z_index = 23
	# 远肩始终在身后。合握时远手压住剑柄，近手仍在最上方。
	sprite_hand2_fist.z_index = 32 if _grip_weight > 0.85 else 7
	sprite_arm2_lower.z_index = 8
	sprite_arm2_upper.z_index = 9


func _solve_two_hand_sword_ik() -> void:
	if _grip_weight <= 0.0:
		return
	var target := bone_torso.to_local(dagger_mount.to_global(Vector2(0.0, 49.0)))
	var palm := bone_hand2.position + dagger_mount_2.position
	var angles := SwordMotion.solve_joint(bone_arm2_upper, bone_arm2_lower, palm, target, 1.0)
	bone_arm2_upper.rotation = lerp_angle(bone_arm2_upper.rotation, angles.x, _grip_weight)
	bone_arm2_lower.rotation = lerp_angle(bone_arm2_lower.rotation, angles.y, _grip_weight)
	bone_hand2.rotation = lerp_angle(bone_hand2.rotation, 0.0, _grip_weight)


func _update_dagger_grip(dt: float) -> void:
	var target_1 := 2.38 if hk_sword_mode else 2.52
	var target_2 := 2.48
	var snap_rate := 42.0 if hk_sword_mode else 26.0
	if _is_dashing:
		target_1 = -0.35
		target_2 = -0.35
	elif _is_attacking and (_grip_mode == "thrust" or _grip_mode == "air_thrust"):
		var aim_rad := deg_to_rad(14.0) if _grip_mode == "air_thrust" else 0.0
		var desired_rig_rot := PI * 0.5 + aim_rad
		target_1 = wrapf(desired_rig_rot - _hand_angle(), -PI, PI)
		target_2 = -0.25
		snap_rate = 48.0
	elif hk_sword_mode:
		target_1 = wrapf(2.32 - _hand_angle(), -PI, PI)
	elif _is_attacking and _grip_mode == "finisher":
		# 第4段终结大新月双斩：双匕顺势外展拉长斩击锋刃
		target_1 = 2.95
		target_2 = 2.88
		snap_rate = 34.0
	elif _is_attacking:
		# 第1/2段挥砍：贴合挥砍圆弧切向的锋利握角
		target_1 = 2.84 if _grip_mode == "slash_1" else 2.58
		target_2 = 2.52 if _grip_mode == "slash_1" else 2.86
		snap_rate = 34.0
	var k := 1.0 - exp(-snap_rate * dt)
	if dagger_mount:
		var hand := _hand_angle()
		if hk_sword_mode and not _is_attacking and not _is_dashing and _charge_pose_blend > 0.0:
			# 从收剑角度经身前抬剑。按骨架角度直接插值，避免手腕反向绕过背后。
			dagger_mount.rotation = lerpf(_charge_start_angle, _grip_angle, _grip_weight) - hand
		else:
			var resting := lerp_angle(dagger_mount.rotation, target_1, k)
			dagger_mount.rotation = lerp_angle(resting, _grip_angle - hand, _grip_weight)
			_charge_start_angle = wrapf(hand + dagger_mount.rotation, -PI, PI)
	if dagger_mount_2:
		dagger_mount_2.rotation = lerp_angle(dagger_mount_2.rotation, target_2, k)


func _update_dagger_glow(dt: float) -> void:
	# 长按蓄力 / 满蓄待发 / 满月处决起手期间双匕首积蓄灼热暗红光辉，其余时刻自然退回冷银色
	if _charge_ready:
		var pulse := 0.78 + 0.26 * sin(Time.get_ticks_msec() * 0.016)
		_dagger_glow = maxf(_dagger_glow, pulse)
	elif _attack_hold_time > CHARGE_START_DELAY:
		var prog := clampf((_attack_hold_time - CHARGE_START_DELAY) / maxf(CHARGE_READY_TIME - CHARGE_START_DELAY, 0.05), 0.0, 1.0)
		_dagger_glow = maxf(_dagger_glow, lerpf(0.15, 0.65, prog))
	elif _is_attacking and _attack_kind == "charged_finisher" and _attack_timer < 0.22:
		var charge_t := clampf(_attack_timer / 0.18, 0.0, 1.0)
		_dagger_glow = maxf(_dagger_glow, lerpf(0.35, 1.20, charge_t))
	else:
		_dagger_glow = maxf(_dagger_glow - dt * 3.6, 0.0)

	var g := clampf(_dagger_glow, 0.0, 1.25)
	for i in range(_dagger_sprites.size()):
		var spr: CanvasItem = _dagger_sprites[i]
		if not is_instance_valid(spr):
			continue
		var base_col := Color(1.0, 1.0, 1.0, 1.0) if i == 0 else Color(0.88, 0.86, 0.90, 1.0)
		var glow_col := Color(1.32, 1.40, 1.52, 1.0) if hk_sword_mode else (Color(2.05, 0.42, 0.48, 1.0) if i == 0 else Color(1.85, 0.38, 0.44, 1.0))
		spr.modulate = base_col.lerp(glow_col, clampf(g, 0.0, 1.0))


func _apply_skirt_impulse(power_back: float, power_up: float) -> void:
	# 外层黑罩裙(0)最轻薄最先扬起 -> 中层白裙(1)沉稳 -> 底层白蕾丝(2)柔和滞后 -> 暗色裙底(3)贴腿托底
	# 施加角速度冲量（弧度/秒），出刀瞬间扬摆，随后在重力与阻尼下自然回落垂顺，绝不僵硬卡死在身后！
	var m1 := [1.18, 0.82, 0.96, 0.72]
	var m2 := [1.45, 0.96, 1.28, 0.84]
	var pb := clampf(power_back, -2.5, 3.0)
	for idx in range(4):
		_skirt_vel1[idx] -= pb * 0.92 * m1[idx]
		_skirt_vel2[idx] -= pb * 1.35 * m2[idx]
	_skirt_flare_state.y += absf(power_up) * 0.85 + maxf(pb, 0.0) * 0.22


func _apply_slash_cloak_impulse(power: float, vertical: float) -> void:
	_drag_vel.x -= power * 125.0
	_drag_vel.y += vertical * 80.0
	_cloak_drag_vel.x -= power * 155.0
	_cloak_drag_vel.y += vertical * 95.0
	_apply_skirt_impulse(power * 0.92, vertical * 0.85)
	_spr_cloak_front.y += power * 0.55
	_spr_cloak_back.y += power * 0.65
	_spr_hair_back.y += power * 0.48
	_spr_hair_side_back.y += power * 0.52


func _set_facing(new_facing: int) -> void:
	if new_facing == _facing:
		return
	_facing = new_facing
	# 站立/奔跑/跳落时启用正面全身中割闪切（45ms），随后顺滑弹性展开为反方向侧身；
	# 攻击或冲刺中保持侧身战斗剪影以免打断挥刀连贯性！
	_turn_anim_timer = TURN_ANIM_DURATION
	if turn_front_sprite and not _is_attacking and not _is_dashing:
		_turn_front_timer = TURN_FRONT_DURATION
		turn_front_sprite.visible = true
		if skeleton_2d:
			skeleton_2d.visible = false
	else:
		_turn_front_timer = 0.0
		if turn_front_sprite:
			turn_front_sprite.visible = false
		if skeleton_2d:
			skeleton_2d.visible = true
	if rig_root:
		# 有正面中割图时 100% 保持等比原画比例（绝不挤扁拉长！）；仅在攻击/冲刺无中割时用轻微窄缩过渡
		var init_sx := 1.0 if _turn_front_timer > 0.0 else 0.82
		rig_root.scale = Vector2(_rig_base_scale.x * init_sx * float(_facing), _rig_base_scale.y)
	_drag_pos.x = -_drag_pos.x * 0.45 - 18.0
	_drag_vel.x = -_drag_vel.x * 0.4 - 160.0
	_cloak_drag_pos.x = -_cloak_drag_pos.x * 0.40 - 24.0
	_cloak_drag_vel.x = -_cloak_drag_vel.x * 0.35 - 320.0
	# 转身瞬间翻转四层裙摆摆角并给予旋身甩摆角冲量，让裙摆自然旋转追随，柔和遮掩镜像接缝！
	var flip_retain := [0.68, 0.54, 0.46, 0.50]
	for idx in range(4):
		var r: float = flip_retain[idx]
		_skirt_ang1[idx] = clampf(-_skirt_ang1[idx] * r, -0.75, 0.65)
		_skirt_ang2[idx] = clampf(-_skirt_ang2[idx] * (r * 1.08), -0.92, 0.78)
		_skirt_vel1[idx] = -_skirt_vel1[idx] * (r * 0.65) - 1.35 * r
		_skirt_vel2[idx] = -_skirt_vel2[idx] * (r * 0.75) - 2.10 * r
	_skirt_flare_state.y += 1.25
	_spr_hair_back = Vector2(-_spr_hair_back.x * 0.45, _spr_hair_back.y + 0.85)
	_spr_hair_side_back = Vector2(-_spr_hair_side_back.x * 0.45, _spr_hair_side_back.y + 0.95)
	_spr_cloak_front = Vector2(-_spr_cloak_front.x * 0.35, _spr_cloak_front.y + 1.15)
	_spr_cloak_back = Vector2(-_spr_cloak_back.x * 0.40, _spr_cloak_back.y + 1.25)


func _update_rig_turn_and_lean(dt: float, input_dir: float, on_floor: bool) -> void:
	if not rig_root:
		return

	# 1. 正面中割帧管理（仅在平时自由转身时触发，攻击与重击全程锁定帅气侧身战斗剪影，绝不再突然扭头看镜头！）
	var showing_front := false
	if _turn_front_timer > 0.0:
		_turn_front_timer = maxf(_turn_front_timer - dt, 0.0)
		if _turn_front_timer > 0.0 and not _is_attacking and not _is_dashing and turn_front_sprite:
			showing_front = true
		else:
			_turn_front_timer = 0.0
	if turn_front_sprite:
		turn_front_sprite.visible = showing_front
	if skeleton_2d:
		skeleton_2d.visible = not showing_front

	# 2. 丝滑转身形态曲线：正面中割期 100% 保持原画等比比例（绝不变细长！），切回侧身时极轻柔 0.92 -> 1.00 舒展
	var sx_mult := 1.0
	var sy_mult := 1.0
	if _turn_anim_timer > 0.0:
		_turn_anim_timer = maxf(_turn_anim_timer - dt, 0.0)
		if showing_front:
			sx_mult = 1.0
			sy_mult = 1.0
		else:
			var rem_dur := maxf(TURN_ANIM_DURATION - TURN_FRONT_DURATION, 0.03)
			var p := clampf(1.0 - (_turn_anim_timer / rem_dur), 0.0, 1.0)
			var smooth_p := p * p * (3.0 - 2.0 * p)
			sx_mult = lerpf(0.92, 1.0, smooth_p)
			sy_mult = 1.0

	rig_root.scale = Vector2(_rig_base_scale.x * sx_mult * float(_facing), _rig_base_scale.y * sy_mult)

	# 3. 起步前倾与急停后仰加速度微倾角（赋予 2D 骨骼真实的物理重心感，告别直挺挺滑行）
	var target_lean := 0.0
	if not _is_attacking and not _is_dashing:
		var accel_x := (velocity.x - _prev_velocity.x) / maxf(dt, 0.004)
		if on_floor:
			# 加速往前倾，松手急刹时微微向后稳重心
			target_lean = clampf(accel_x * 0.000022 + velocity.x * 0.00008, -0.055, 0.055)
		else:
			target_lean = clampf(velocity.x * 0.00010, -0.06, 0.06)
	elif absf(input_dir) < 0.01:
		target_lean = 0.0
	_dynamic_lean = lerpf(_dynamic_lean, target_lean, 1.0 - exp(-18.0 * dt))
	rig_root.rotation = _dynamic_lean


func _trigger_blink(speed_mult: float = 1.0, allow_double: bool = false) -> void:
	if _blink_stage >= 0 and _blink_stage <= 2:
		return
	_blink_stage = 0
	_blink_stage_timer = 0.0
	_blink_speed_mult = maxf(speed_mult, 0.5)
	_blink_double_pending = allow_double and (randf() < 0.18)


func _apply_blink_frame(frame_id: int) -> void:
	if frame_id == _blink_active_frame:
		return
	_blink_active_frame = frame_id
	if sprite_blink_1:
		sprite_blink_1.visible = (frame_id == 1)
	if sprite_blink_2:
		sprite_blink_2.visible = (frame_id == 2)
	if sprite_blink_closed:
		sprite_blink_closed.visible = (frame_id == 3)


func _update_blink(dt: float) -> void:
	if not sprite_blink_1 and not sprite_blink_2 and not sprite_blink_closed:
		return
	if _blink_stage >= 0:
		_blink_stage_timer += dt * _blink_speed_mult
		while _blink_stage >= 0 and _blink_stage_timer >= BLINK_STAGE_DURS[_blink_stage]:
			_blink_stage_timer -= BLINK_STAGE_DURS[_blink_stage]
			_blink_stage += 1
			if _blink_stage >= BLINK_STAGE_DURS.size():
				_blink_stage = -1
				_blink_stage_timer = 0.0
				if _blink_double_pending:
					_blink_double_pending = false
					_blink_cooldown = randf_range(0.11, 0.16)
				else:
					_blink_cooldown = randf_range(2.4, 5.2)
				break
		if _blink_stage >= 0:
			_apply_blink_frame(BLINK_STAGE_FRAMES[_blink_stage])
			return
	else:
		_blink_cooldown -= dt
		if _blink_cooldown <= 0.0:
			_trigger_blink(1.0, true)
			_apply_blink_frame(BLINK_STAGE_FRAMES[0])
			return

	# 满蓄或满月处决起手期间自动微眯眼（专注杀意神态），其余时刻恢复自然睁眼
	var is_finisher_charge := _charge_ready or (_is_attacking and _attack_kind == "charged_finisher" and _attack_timer < 0.19)
	_apply_blink_frame(1 if is_finisher_charge else 0)


func _apply_vertical_impulse(strength: float) -> void:
	_drag_vel.y += strength * 32.0
	_cloak_drag_vel.y += strength * 38.0
	if velocity.y < -80.0:
		# 起跳瞬间：气流自上而下，裙摆微微收束下垂
		_skirt_flare_state.y -= clampf(strength, 0.5, 3.0) * 0.48
		for idx in range(4):
			_skirt_vel2[idx] -= 0.25 * (1.0 + float(idx) * 0.08)
	else:
		# 落地瞬间：惯性让裙摆优雅轻蓬散开再缓缓垂落
		_skirt_flare_state.y += clampf(strength, 0.5, 4.0) * 0.72
		for idx in range(4):
			_skirt_vel2[idx] -= clampf(strength, 0.4, 3.5) * 0.16 * (1.2 if idx == 0 else 0.85)
	_spr_hair_back.y -= strength * 0.42
	_spr_hair_side_back.y -= strength * 0.50
	_spr_cloak_front.y -= strength * 0.22
	_spr_cloak_back.y -= strength * 0.26


func _update_animation(on_floor: bool, input_dir: float, did_jump: bool) -> void:
	if not anim_player or _is_attacking or _is_dashing:
		return

	var target := "idle"
	var blend := 0.16
	var speed_scale := 1.0

	if not on_floor:
		if velocity.y < 55.0:
			target = "jump_rise"
			blend = 0.07 if did_jump else 0.12
		else:
			target = "fall"
			blend = 0.20
	elif _is_landing:
		target = "land"
		blend = 0.05
	elif absf(velocity.x) > 36.0:
		target = "run"
		blend = 0.09
		# 步频严格正比于真实地面移速，彻底杜绝起步刚按键时“原地大步搓脚”的滑步感！
		speed_scale = clampf(absf(velocity.x) / move_speed, 0.45, 1.18)
	else:
		target = "idle"
		blend = 0.14

	anim_player.speed_scale = speed_scale
	if anim_player.has_animation(target) and anim_player.current_animation != target:
		anim_player.play(target, blend)
	elif target == "jump_rise" and did_jump and anim_player.has_animation("jump_rise"):
		anim_player.play("jump_rise", 0.06)


func _step_spring_1d(state: Vector2, target: float, omega: float, zeta: float, dt: float) -> Vector2:
	var x := state.x
	var v := state.y
	var steps := 2 if dt > 0.018 else 1
	var h := dt / float(steps)
	for _s in range(steps):
		var accel := (target - x) * (omega * omega) - 2.0 * zeta * omega * v
		v += accel * h
		x += v * h
	return Vector2(x, v)


func _update_secondary_physics(dt: float) -> void:
	# 有机呼吸感自然夜风阵风包络（静立时轻拂停歇、有节奏起伏，而非机械等幅正弦晃动）
	_gust_time = fmod(_gust_time + dt, 1000.0)
	var raw_gust := 0.52 + 0.28 * sin(_gust_time * 0.72) + 0.14 * sin(_gust_time * 1.67 + 1.3) + 0.06 * sin(_gust_time * 0.31 + 2.4)
	_wind_gust = lerpf(_wind_gust, clampf(raw_gust, 0.18, 1.0), 1.0 - exp(-2.8 * dt))

	var speed_ratio := clampf(velocity.length() / move_speed, 0.0, 1.35)
	if _is_dashing:
		speed_ratio = 1.65
	elif _is_attacking:
		speed_ratio = maxf(speed_ratio, 0.55)
	_wind_boost = lerpf(_wind_boost, speed_ratio, 1.0 - exp(-5.0 * dt))
	var target_rate := lerpf(1.75 + _wind_gust * 1.05, 6.40, _wind_boost)
	_wind_rate = lerpf(_wind_rate, target_rate, 1.0 - exp(-4.8 * dt))
	_wind_phase = fmod(_wind_phase + dt * _wind_rate, TAU * 100.0)

	var local_vx := velocity.x * float(_facing)
	var local_vy := velocity.y
	var raw_ax := ((velocity.x - _prev_velocity.x) / maxf(dt, 0.006)) * float(_facing)
	var raw_ay := (velocity.y - _prev_velocity.y) / maxf(dt, 0.006)
	var acc_k := 1.0 - exp(-14.0 * dt)
	_smooth_accel.x = lerpf(_smooth_accel.x, clampf(raw_ax, -4200.0, 4200.0), acc_k)
	_smooth_accel.y = lerpf(_smooth_accel.y, clampf(raw_ay, -4200.0, 4200.0), acc_k)

	var run_norm := clampf(local_vx / move_speed, -1.0, 1.2)
	var fall_norm := clampf(local_vy / 750.0, -1.0, 1.2)
	var run_abs := absf(run_norm)

	# 与动画使用同一相位。变速、急停和重新起步时，落脚声跟随接触帧。
	if anim_player and is_on_floor() and not _is_dashing and not _is_attacking and anim_player.current_animation == "run":
		var half_cycle := anim_player.current_animation_length * 0.5
		var support_leg := int(anim_player.current_animation_position >= half_cycle)
		if support_leg != _last_step_half:
			_last_step_half = support_leg
			_play_sfx("footstep", -11.5, 0.10)
	else:
		_last_step_half = -1

	var target_drag := Vector2(
		-run_norm * 32.0 - absf(fall_norm) * 8.0,
		-fall_norm * 30.0 - run_abs * 4.0
	)
	var dx_state := _step_spring_1d(Vector2(_drag_pos.x, _drag_vel.x), target_drag.x, 7.0, 0.78, dt)
	var dy_state := _step_spring_1d(Vector2(_drag_pos.y, _drag_vel.y), target_drag.y, 6.6, 0.76, dt)
	_drag_pos = Vector2(clampf(dx_state.x, -56.0, 42.0), clampf(dy_state.x, -48.0, 40.0))
	_drag_vel = Vector2(dx_state.y, dy_state.y)

	# 红披风风压后掠物理（融合自然阵风）
	var cloak_speed_norm := clampf(local_vx / move_speed, -1.3, 3.4)
	var cloak_breeze_x := -10.0 * _wind_gust * (1.0 - clampf(run_abs, 0.0, 1.0))
	var cloak_target_drag := Vector2(
		14.0 * (1.0 - clampf(run_abs, 0.0, 1.0)) + cloak_breeze_x - cloak_speed_norm * 42.0 - absf(fall_norm) * 12.0,
		lerpf(24.0, 2.0, clampf(run_abs, 0.0, 1.0)) - fall_norm * 46.0 - clampf(absf(cloak_speed_norm), 0.0, 2.6) * 10.0
	)
	if _is_dashing:
		cloak_target_drag.x = minf(cloak_target_drag.x, -148.0)
		cloak_target_drag.y = minf(cloak_target_drag.y, -26.0)
	elif _is_attacking and (_attack_kind == "dash_thrust" or (_attack_kind == "charged_finisher" and _attack_timer >= 0.16)):
		cloak_target_drag.x -= 72.0
		cloak_target_drag.y -= 16.0
	var cdx := _step_spring_1d(Vector2(_cloak_drag_pos.x, _cloak_drag_vel.x), cloak_target_drag.x, 6.2, 0.72, dt)
	var cdy := _step_spring_1d(Vector2(_cloak_drag_pos.y, _cloak_drag_vel.y), cloak_target_drag.y, 5.6, 0.72, dt)
	_cloak_drag_pos = Vector2(clampf(cdx.x, -178.0, 56.0), clampf(cdy.x, -72.0, 50.0))
	_cloak_drag_vel = Vector2(cdx.y, cdy.y)

	# ==================== 进阶裙摆物理：实时双腿撑开 + 4层2节耦合摆链 ====================
	# 1. 读取当前双腿真实骨骼位置（大腿/膝盖/脚踝），计算前腿前撑与后腿后撑角，弓步/奔跑/跳跃全自动贴合不穿模！
	var raw_front_push := 0.0
	var raw_back_push := 0.0
	if bone_thigh1 and bone_shin1 and bone_foot1 and bone_thigh2 and bone_shin2 and bone_foot2:
		var skirt_origin := bone_skirt_root.position if bone_skirt_root else Vector2(0.0, -110.0)
		if not _skirt_rest_ready:
			var rk1 := bone_thigh1.rest.origin + bone_shin1.rest.origin
			var rk2 := bone_thigh2.rest.origin + bone_shin2.rest.origin
			var ra1 := rk1 + bone_foot1.rest.origin
			var ra2 := rk2 + bone_foot2.rest.origin
			var rp1 := rk1.lerp(ra1, 0.25) - skirt_origin
			var rp2 := rk2.lerp(ra2, 0.25) - skirt_origin
			var r_ang1 := atan2(rp1.x, maxf(rp1.y, 40.0))
			var r_ang2 := atan2(rp2.x, maxf(rp2.y, 40.0))
			_skirt_rest_back_ang = minf(r_ang1, r_ang2)
			_skirt_rest_front_ang = maxf(r_ang1, r_ang2)
			_skirt_rest_ready = true

		var k1 := bone_thigh1.position + bone_shin1.position.rotated(bone_thigh1.rotation)
		var k2 := bone_thigh2.position + bone_shin2.position.rotated(bone_thigh2.rotation)
		var a1 := k1 + bone_foot1.position.rotated(bone_thigh1.rotation + bone_shin1.rotation)
		var a2 := k2 + bone_foot2.position.rotated(bone_thigh2.rotation + bone_shin2.rotation)
		var p1 := k1.lerp(a1, 0.28) - skirt_origin
		var p2 := k2.lerp(a2, 0.28) - skirt_origin
		var ang1 := atan2(p1.x, maxf(p1.y, 40.0))
		var ang2 := atan2(p2.x, maxf(p2.y, 40.0))
		raw_front_push = clampf((maxf(ang1, ang2) - _skirt_rest_front_ang) * 1.05, 0.0, 0.62)
		raw_back_push = clampf((_skirt_rest_back_ang - minf(ang1, ang2)) * 0.95, 0.0, 0.52)

	var leg_k := 1.0 - exp(-22.0 * dt)
	_skirt_leg_front = lerpf(_skirt_leg_front, raw_front_push, leg_k)
	_skirt_leg_back = lerpf(_skirt_leg_back, raw_back_push, leg_k)

	# 2. 垂直气流鼓胀：下落时气流托举裙摆优雅撑开，起跳时微收流线
	var target_flare := 0.0
	if not is_on_floor():
		if local_vy > 40.0:
			target_flare = clampf((local_vy - 40.0) / 680.0, 0.0, 1.0) * 0.34
		elif local_vy < -60.0:
			target_flare = clampf((local_vy + 60.0) / 920.0, -0.14, 0.0)
	if _is_dashing:
		target_flare = maxf(target_flare, 0.14)
	_skirt_flare_state = _step_spring_1d(_skirt_flare_state, target_flare, 7.2, 0.62, dt)
	_skirt_flare_state.x = clampf(_skirt_flare_state.x, -0.22, 0.44)

	# 3. 2 节耦合摆链（上段 theta1 受重力+空气阻力+真实水平加速度惯性驱动，裙边 theta2 柔顺滞后形成 S 形余韵）
	# 不再在攻击期间硬锁巨大的静态负偏移！出刀冲量由 _apply_skirt_impulse 给予，定姿后在重力下自然垂顺贴合双腿！
	var aero_ang := -atan(local_vx / 640.0) * 0.44
	var inertia_ang := clampf(-_smooth_accel.x * 0.000105, -0.28, 0.28)
	var idle_breeze_ang := (-0.022 - _wind_gust * 0.042) + sin(_gust_time * 1.15) * 0.014 * _wind_gust
	var base_t1 := aero_ang + inertia_ang + idle_breeze_ang
	if _is_dashing:
		base_t1 = minf(base_t1, -0.76)
	elif _is_attacking and _attack_kind == "dash_thrust":
		base_t1 = minf(base_t1, -0.52)

	# 四层参差质感：0=外黑罩裙(轻盈大摆), 1=中白褶裙(沉稳), 2=底白蕾丝(柔长拖尾), 3=暗色裙底(贴腿稳重)
	var sk_aero_m := [1.12, 0.88, 1.04, 0.82]
	var sk_w1 := [8.2, 7.0, 6.2, 7.6]
	var sk_z1 := [0.64, 0.72, 0.66, 0.76]
	var sk_w2 := [5.8, 5.2, 4.4, 5.6]
	var sk_z2 := [0.48, 0.56, 0.46, 0.62]
	var sk_hem_trail := [1.18, 1.06, 1.24, 1.02]
	var sk_leg_m := [0.90, 0.96, 0.98, 1.04]

	for idx in range(4):
		var m: float = sk_aero_m[idx]
		var target1 := clampf(base_t1 * m, -0.95, 0.58)
		var st1 := _step_spring_1d(Vector2(_skirt_ang1[idx], _skirt_vel1[idx]), target1, sk_w1[idx], sk_z1[idx], dt)
		var prev_v1 := _skirt_vel1[idx]
		_skirt_ang1[idx] = clampf(st1.x, -1.02, 0.68)
		_skirt_vel1[idx] = clampf(st1.y, -9.0, 9.0)

		# 鞭梢耦合：上段减速/折返时，裙边因惯性继续摆出优雅 S 曲线
		var alpha1 := (_skirt_vel1[idx] - prev_v1) / maxf(dt, 0.008)
		var whip_bias := clampf(-alpha1 * 0.0075, -0.22, 0.22)
		var target2 := clampf(_skirt_ang1[idx] * sk_hem_trail[idx] + aero_ang * 0.16 * m + idle_breeze_ang * 0.6 + whip_bias, -1.12, 0.78)
		var st2 := _step_spring_1d(Vector2(_skirt_ang2[idx], _skirt_vel2[idx]), target2, sk_w2[idx], sk_z2[idx], dt)
		_skirt_ang2[idx] = clampf(st2.x, -1.16, 0.82)
		_skirt_vel2[idx] = clampf(st2.y, -11.0, 11.0)

	# 腰部 SkirtRoot 重力微补偿：骨盆前倾时腰线轻微回正并随上段摆角微动，衔接更自然
	if bone_skirt_root and bone_hip:
		var skirt_root_target := clampf(-bone_hip.rotation * 0.35 + _skirt_ang1[1] * 0.10, -0.18, 0.18)
		_spr_skirt_root = _step_spring_1d(_spr_skirt_root, skirt_root_target, 9.5, 0.78, dt)
		bone_skirt_root.rotation = clampf(bone_skirt_root.rotation * 0.35 + _spr_skirt_root.x, -0.22, 0.22)

	var gentle_breeze := (sin(_wind_phase * 0.55) * 0.018 + sin(_wind_phase * 0.95 + 1.1) * 0.008) * (0.45 + 0.75 * _wind_gust)
	var hair_target := clampf(run_norm * 0.16 + fall_norm * 0.14 + gentle_breeze, -0.14, 0.28)
	var hair_back_target := clampf(run_norm * 0.20 + fall_norm * 0.18 + gentle_breeze * 1.2, -0.15, 0.34)
	var hair_front_target := clampf(run_norm * 0.05 + fall_norm * 0.06 + gentle_breeze * 0.4, -0.07, 0.10)
	var cloak_target := clampf(-0.055 + cloak_speed_norm * 0.11 + fall_norm * 0.13 + gentle_breeze * 0.85, -0.14, 0.30)
	if _is_dashing:
		cloak_target = 0.30

	_spr_hair_side_back = _step_spring_1d(_spr_hair_side_back, hair_target, 7.6, 0.74, dt)
	_spr_hair_back = _step_spring_1d(_spr_hair_back, hair_back_target, 6.2, 0.76, dt)
	_spr_hair_side_front = _step_spring_1d(_spr_hair_side_front, hair_front_target, 9.0, 0.85, dt)
	_spr_cloak_front = _step_spring_1d(_spr_cloak_front, cloak_target, 6.2, 0.74, dt)
	_spr_cloak_back = _step_spring_1d(_spr_cloak_back, cloak_target + 0.014, 5.4, 0.72, dt)

	if bone_hair_side_back:
		bone_hair_side_back.rotation = clampf(_spr_hair_side_back.x, -0.18, 0.32)
	if bone_hair_back:
		bone_hair_back.rotation = clampf(_spr_hair_back.x, -0.20, 0.38)
	if bone_hair_side_front:
		bone_hair_side_front.rotation = clampf(_spr_hair_side_front.x, -0.09, 0.12)
	if bone_cloak_front:
		bone_cloak_front.rotation = clampf(_spr_cloak_front.x, -0.16, 0.34)
	if bone_cloak_back:
		bone_cloak_back.rotation = clampf(_spr_cloak_back.x, -0.16, 0.36)

	var flutter_base := clampf(0.32 + _wind_gust * 0.52 + _wind_boost * 0.78 + absf(fall_norm) * 0.45, 0.28, 1.95)
	for item in _wind_mats:
		var mat: ShaderMaterial = item["mat"]
		var ds: float = item["drag_scale"]
		var bs: float = item["boost_scale"]
		var sk_idx: int = item["skirt_layer"]
		var drag_vec: Vector2 = _drag_pos * ds
		if item["is_cloak"]:
			drag_vec = _cloak_drag_pos
		if sk_idx >= 0:
			var lm: float = sk_leg_m[sk_idx]
			var layer_flutter := flutter_base * (1.08 if sk_idx == 0 else (0.78 if sk_idx == 3 else 0.96))
			mat.set_shader_parameter("skirt_mode", 1.0)
			mat.set_shader_parameter("skirt_length", 410.0)
			mat.set_shader_parameter("skirt_swing", Vector2(_skirt_ang1[sk_idx], _skirt_ang2[sk_idx]))
			mat.set_shader_parameter("skirt_leg_spread", Vector2(_skirt_leg_back * lm, _skirt_leg_front * lm))
			mat.set_shader_parameter("skirt_flare", _skirt_flare_state.x * (1.12 if sk_idx == 0 else 0.92))
			mat.set_shader_parameter("skirt_flutter", layer_flutter)
			mat.set_shader_parameter("ruffle_strength", float(item["base_ruffle"]))
			mat.set_shader_parameter("strength", float(item["base_strength"]))
		else:
			mat.set_shader_parameter("strength", item["base_strength"] * (0.65 + 0.35 * _wind_gust + _wind_boost * bs))
			mat.set_shader_parameter("drag_offset", drag_vec)
		mat.set_shader_parameter("wind_phase", _wind_phase)


## 仅当鼠标悬停在按钮/滑条/输入框/面板等可交互 UI 上时才屏蔽左键攻击（全屏透明容器不算）
func _is_mouse_over_interactive_ui() -> bool:
	var c: Node = get_viewport().gui_get_hovered_control()
	while c != null and c is Control:
		if c is BaseButton or c is Range or c is LineEdit or c is TextEdit \
				or c is ItemList or c is TabBar or c is Tree or c is Panel or c is PanelContainer:
			return (c as Control).is_visible_in_tree()
		c = c.get_parent()
	return false


# ==================== 地面挥剑落脚 IK（防抽搐平滑弓步） ====================
# Skeleton2D 局部空间前方恒为 +X（左右镜像由 RigRoot.scale.x 完成），Thigh2 恒为前腿、Thigh1 恒为后腿。
# 目标站姿经连续平滑阻尼跟踪，连斩切换/起收招均无单帧跳变。
var _plant_w: float = 0.0
var _plant_ready: bool = false
var _plant_ground1: float = 0.0
var _plant_ground2: float = 0.0
var _plant_rest_x1: float = 0.0
var _plant_rest_x2: float = 0.0
var _plant_hip_rest: Vector2 = Vector2.ZERO
var _plant_cur_hip: Vector2 = Vector2.ZERO
var _plant_cur_hip_rot: float = 0.0
var _plant_cur_back_x: float = 0.0
var _plant_cur_front_x: float = 0.0
var _plant_cur_heel: float = 0.0

func _init_foot_planting() -> void:
	if not (bone_hip and bone_thigh1 and bone_shin1 and bone_foot1 and bone_thigh2 and bone_shin2 and bone_foot2):
		return
	_plant_hip_rest = bone_hip.rest.origin
	var a1 := _plant_hip_rest + bone_thigh1.rest.origin + bone_shin1.rest.origin + bone_foot1.rest.origin
	var a2 := _plant_hip_rest + bone_thigh2.rest.origin + bone_shin2.rest.origin + bone_foot2.rest.origin
	# 原画靴尖距踝骨分别为 106 和 91，按 RigRoot 的缩放换算地面高度。
	var ground_y := -rig_root.position.y / _rig_base_scale.y
	_plant_ground1 = ground_y - 106.0
	_plant_ground2 = ground_y - 91.0
	_plant_rest_x1 = a1.x
	_plant_rest_x2 = a2.x
	_plant_cur_hip = _plant_hip_rest
	_plant_cur_back_x = a1.x
	_plant_cur_front_x = a2.x
	_plant_ready = true


func _apply_attack_foot_planting(dt: float, on_floor: bool) -> void:
	if not _plant_ready:
		_init_foot_planting()
		if not _plant_ready:
			return
	var is_slash := _attack_kind == "slash_1" or _attack_kind == "slash_2"
	var moving_legs := absf(velocity.x) > 85.0 and _hit_recoil_timer <= 0.0
	var lunging := hk_sword_mode and _attack_kind in ["charged_finisher", "dash_thrust"]
	var release_time := SLASH_STEP_RELEASE if hk_sword_mode and is_slash else 0.24
	var active := on_floor and _is_attacking and (is_slash or lunging) and (not _attack_is_air) and (not _is_dashing) \
		and (_attack_timer < release_time or not moving_legs)
	var was_inactive := _plant_w < 0.01
	var rate := 56.0 if active else 21.0
	_plant_w = lerpf(_plant_w, 1.0 if active else 0.0, 1.0 - exp(-rate * dt))
	if not on_floor:
		_plant_w = 0.0
	if _plant_w < 0.01:
		return

	# 1. 目标弓步站姿（前方恒为 +X，Thigh2=前腿，Thigh1=后腿，绝不中途翻转！）
	var p := clampf(_attack_timer / maxf(_attack_duration, 0.05), 0.0, 1.0)
	var contact := float(SwordMotion.CONTACT.get(_attack_kind, 0.06))
	var advance := smoothstep(-EXTRA_WINDUP, contact * 0.64, _attack_timer)
	var recover := smoothstep(0.55, 0.96, p)
	# 连击时保留上一次已经跨出的距离，前脚不先撤回再迈出。
	var carry := 0.0
	if active and not was_inactive and _attack_timer < contact:
		carry = clampf((_plant_cur_front_x - _plant_rest_x2) / 242.0, 0.0, 1.0)
	var step_in := maxf(advance, carry) * (1.0 - recover)
	var impact := smoothstep(-0.01, contact, _attack_timer) * (1.0 - smoothstep(contact + 0.04, contact + 0.16, _attack_timer))
	var depth := 1.12 if lunging else (0.90 if _attack_kind == "slash_2" else 1.0)
	var front_stride := 242.0 * step_in * depth
	var back_stride := -122.0 * step_in * depth
	var hip_drop := (78.0 * step_in + 26.0 * impact) * depth
	var hip_fwd := (86.0 * step_in + 28.0 * impact) * depth

	var anim_hip_pos := bone_hip.position
	var anim_hip_rot := bone_hip.rotation
	var target_hip := Vector2(_plant_hip_rest.x + hip_fwd, _plant_hip_rest.y + hip_drop)
	var target_hip_rot := lerp_angle(anim_hip_rot, 0.04 * step_in, 0.6)
	var target_back_x := _plant_rest_x1 + back_stride
	var target_front_x := _plant_rest_x2 + front_stride
	var target_heel := 0.25 * step_in

	# 2. 连续阻尼平滑跟踪目标，确保一二段连斩切换时双脚丝滑过渡、零抽搐！
	if was_inactive:
		_plant_cur_hip = anim_hip_pos
		_plant_cur_hip_rot = anim_hip_rot
		_plant_cur_back_x = _plant_rest_x1
		_plant_cur_front_x = _plant_rest_x2
		_plant_cur_heel = 0.0
	var smooth_k := 1.0 - exp(-48.0 * dt)
	_plant_cur_hip = _plant_cur_hip.lerp(target_hip, smooth_k)
	_plant_cur_hip_rot = lerp_angle(_plant_cur_hip_rot, target_hip_rot, smooth_k)
	_plant_cur_back_x = lerpf(_plant_cur_back_x, target_back_x, smooth_k)
	_plant_cur_front_x = lerpf(_plant_cur_front_x, target_front_x, smooth_k)
	_plant_cur_heel = lerpf(_plant_cur_heel, target_heel, smooth_k)

	var t1 := Vector2(_plant_cur_back_x, _plant_ground1 - 65.0 * _plant_cur_heel)
	var lift := 32.0 * sin(PI * advance) * (1.0 - carry) + 19.0 * sin(PI * recover)
	var t2 := Vector2(_plant_cur_front_x, _plant_ground2 - lift)

	# 3. 腿长安全检查：预留 5 单位弯曲余量，避免伸直锁死导致膝盖微抖
	var reach1 := bone_shin1.position.length() + bone_foot1.position.length() - 5.0
	var reach2 := bone_shin2.position.length() + bone_foot2.position.length() - 5.0
	var final_hip := _plant_cur_hip
	for _iter in range(3):
		var hx := Transform2D(_plant_cur_hip_rot, final_hip)
		var o1 := hx * bone_thigh1.position
		var o2 := hx * bone_thigh2.position
		var deficit := maxf(o1.distance_to(t1) - reach1, o2.distance_to(t2) - reach2)
		if deficit <= 0.0:
			break
		final_hip.y += deficit + 0.5

	# 4. 使用实际混合后的骨盆变换反算双腿 IK，起招与收招全程脚底贴地不滑动
	var blended_hip_pos := anim_hip_pos.lerp(final_hip, _plant_w)
	var blended_hip_rot := lerp_angle(anim_hip_rot, _plant_cur_hip_rot, _plant_w)
	bone_hip.position = blended_hip_pos
	bone_hip.rotation = blended_hip_rot
	var inv := Transform2D(blended_hip_rot, blended_hip_pos).affine_inverse()
	var legs := [
		[bone_thigh1, bone_shin1, bone_foot1, inv * t1, _plant_cur_heel], # 后脚：脚跟微抬蹬地
		[bone_thigh2, bone_shin2, bone_foot2, inv * t2, 0.0],             # 前脚：全脚掌踩实
	]
	for leg in legs:
		var thigh: Bone2D = leg[0]
		var shin: Bone2D = leg[1]
		var foot: Bone2D = leg[2]
		var sol := SwordMotion.solve_joint(thigh, shin, foot.position, leg[3], -1.0)
		var th: float = sol[0]
		var sh: float = sol[1]
		var ft := -(blended_hip_rot + th + sh) + float(leg[4])
		thigh.rotation = lerp_angle(thigh.rotation, th, _plant_w)
		shin.rotation = lerp_angle(shin.rotation, sh, _plant_w)
		foot.rotation = lerp_angle(foot.rotation, ft, _plant_w)
