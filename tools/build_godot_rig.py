"""
根据 layers_meta.json 自动生成完整绑好骨骼、细分网格(Polygon2D)、无抖动柔体 Shader、
以及生物力学对齐的 RESET / idle / run / jump_rise / fall / land 动画的 player.tscn。
"""
import json
import math


# ==============================================================================
# 1. 精确校准后的骨骼坐标（全部对照 25 层像素重叠质心校准，foot_anchor = (0, 0)）
# ==============================================================================
BONES = [
    ("Hip",           "",                               (45.0,   -560.0)),
    ("Torso",         "Hip",                            (45.0,   -685.0)),
    ("Head",          "Hip/Torso",                      (32.0,   -902.0)),
    # 披风骨骼（锚在领口胸针/肩线处）
    ("CloakBack",     "Hip/Torso",                      (40.0,   -860.0)),
    ("CloakFront",    "Hip/Torso",                      (42.0,   -860.0)),
    # 头发独立物理骨骼（由 player.gd 二阶弹簧驱动，不与 AnimationPlayer 冲突）
    ("HairBack",      "Hip/Torso/Head",                 (-6.0,   -990.0)),
    ("HairSideBack",  "Hip/Torso/Head",                 (2.0,   -1036.0)),
    ("HairSideFront", "Hip/Torso/Head",                 (95.0,  -1045.0)),
    # 前臂（左侧，靠近镜头）
    ("Arm1Upper",     "Hip/Torso",                      (-6.0,   -845.0)),
    ("Arm1Lower",     "Hip/Torso/Arm1Upper",            (-51.0,  -706.0)),
    ("Hand1",         "Hip/Torso/Arm1Upper/Arm1Lower",  (-96.0,  -575.0)),
    # 后臂（右侧，远离镜头）
    ("Arm2Upper",     "Hip/Torso",                      (108.0,  -818.0)),
    ("Arm2Lower",     "Hip/Torso/Arm2Upper",            (139.0,  -697.0)),
    ("Hand2",         "Hip/Torso/Arm2Upper/Arm2Lower",  (189.0,  -570.0)),
    # 裙摆（锚在腰部蝴蝶结正中）
    ("SkirtRoot",     "Hip",                            (45.0,   -670.0)),
    # 左/近腿（精准对齐大腿根、膝盖与脚踝圆头中心）
    ("Thigh1",        "Hip",                            (6.0,    -555.0)),
    ("Shin1",         "Hip/Thigh1",                     (-33.0,  -328.0)),
    ("Foot1",         "Hip/Thigh1/Shin1",               (-88.0,  -66.0)),
    # 右/远腿（精准对齐膝盖与脚踝圆头中心）
    ("Thigh2",        "Hip",                            (96.0,   -552.0)),
    ("Shin2",         "Hip/Thigh2",                     (84.0,   -337.0)),
    ("Foot2",         "Hip/Thigh2/Shin2",               (95.0,   -74.0)),
]

# ==============================================================================
# 2. 部件绑定、Z-Index、细分网格柔体 Shader 参数
# wind dict:
#   strength, wave_freq, phase, anchor_y, anchor_x, radial_weight, radial_pin_radius,
#   v_min, v_max, drag_scale, grid=(nx, ny)
# ==============================================================================
# 四层裙摆统一纵向区间：腰部 y=-715 -> 蕾丝底边 y=-190（总高度 525px），确保四层完全同步零撕裂
SKIRT_Y_TOP = -715.0
SKIRT_Y_BOT = -190.0


def skirt_v_range(top_y: float, bot_y: float):
    span = SKIRT_Y_BOT - SKIRT_Y_TOP
    return (
        round(max(0.0, min(1.0, (top_y - SKIRT_Y_TOP) / span)), 4),
        round(max(0.0, min(1.0, (bot_y - SKIRT_Y_TOP) / span)), 4),
    )


# 按语义名匹配（不再死绑序号前缀，后续在 KRA 中增减图层也永远不会错位！）
PART_RULES = {
    "后披风": (
        "Hip/Torso/CloakBack", 1,
        dict(strength=24.0, wave_freq=7.4, phase=0.25, anchor_x=0.75, anchor_y=0.07,
             radial_weight=1.0, radial_pin_radius=0.16, v_min=0.0, v_max=1.0, grid=(14, 14))
    ),
    "后兜帽": ("Hip/Torso/Head", 2, None),
    "后发2": (
        "Hip/Torso/Head/HairSideFront", 3,
        dict(strength=5.5, wave_freq=4.2, phase=1.2, anchor_x=0.5, anchor_y=0.35,
             radial_weight=0.0, radial_pin_radius=0.2, v_min=0.0, v_max=1.0, grid=(6, 8))
    ),
    "后发": (
        "Hip/Torso/Head/HairBack", 4,
        dict(strength=15.0, wave_freq=5.8, phase=0.0, anchor_x=0.78, anchor_y=0.14,
             radial_weight=1.0, radial_pin_radius=0.18, v_min=0.0, v_max=1.0, grid=(8, 10))
    ),
    "裙底": (
        "Hip/SkirtRoot", 5,
        dict(strength=11.5, wave_freq=5.8, phase=1.32, anchor_x=0.5, anchor_y=0.16,
             radial_weight=0.0, radial_pin_radius=0.2, v_min=0.754, v_max=0.937,
             ruffle_strength=5.5, lift_ratio=0.26, grid=(12, 6))
    ),
    # 远臂严格按原画套娃：DaggerMount2(6) < 手2/握拳2(7) < 小臂2(8) < 大臂2(9)
    "大臂2": ("Hip/Torso/Arm2Upper", 9, None),
    "小臂2": ("Hip/Torso/Arm2Upper/Arm2Lower", 8, None),
    "手2":   ("Hip/Torso/Arm2Upper/Arm2Lower/Hand2", 7, None),
    "握拳2": ("Hip/Torso/Arm2Upper/Arm2Lower/Hand2", 7, None),
    "大腿2": ("Hip/Thigh2", 10, None),
    # 远腿：足2在下层(11)，小腿2靴筒盖在脚踝上层(12)，皮带扣完美遮挡圆头！
    "足2":   ("Hip/Thigh2/Shin2/Foot2", 11, None),
    "小腿2": ("Hip/Thigh2/Shin2", 12, None),
    "大腿1": ("Hip/Thigh1", 13, None),
    # 近腿：足1在下层(14)，小腿1靴筒盖在脚踝上层(15)，皮带扣完美遮挡圆头！
    "足1":   ("Hip/Thigh1/Shin1/Foot1", 14, None),
    "小腿1": ("Hip/Thigh1/Shin1", 15, None),
    "裙子3": (
        "Hip/SkirtRoot", 16,
        dict(strength=14.2, wave_freq=6.2, phase=1.68, anchor_x=0.5, anchor_y=0.16,
             radial_weight=0.0, radial_pin_radius=0.2, v_min=0.592, v_max=1.000,
             ruffle_strength=11.0, lift_ratio=0.34, grid=(14, 8))
    ),
    "裙子2": (
        "Hip/SkirtRoot", 17,
        dict(strength=12.0, wave_freq=5.6, phase=0.82, anchor_x=0.5, anchor_y=0.16,
             radial_weight=0.0, radial_pin_radius=0.2, v_min=0.050, v_max=0.709,
             ruffle_strength=7.2, lift_ratio=0.28, grid=(12, 10))
    ),
    "裙子1": (
        "Hip/SkirtRoot", 18,
        dict(strength=16.5, wave_freq=5.2, phase=0.0, anchor_x=0.5, anchor_y=0.16,
             radial_weight=0.0, radial_pin_radius=0.2, v_min=0.000, v_max=0.834,
             ruffle_strength=10.5, lift_ratio=0.42, grid=(14, 10))
    ),
    "躯干":  ("Hip/Torso", 19, None),
    # 近臂默认（待机/空手跑跳）藏于红披风(30)下方并严格按原画套娃：DaggerMount(20) < 手1/握拳1(21) < 小臂1(22) < 大臂1(23)
    # 蓄力/出招抬臂时由 player.gd 将整条近臂(含武器)整体提至前披风(30)/蝴蝶结(31)前方(32~35)！
    "大臂1": ("Hip/Torso/Arm1Upper", 23, None),
    "小臂1": ("Hip/Torso/Arm1Upper/Arm1Lower", 22, None),
    "手1":   ("Hip/Torso/Arm1Upper/Arm1Lower/Hand1", 21, None),
    "握拳1": ("Hip/Torso/Arm1Upper/Arm1Lower/Hand1", 21, None),
    "头":    ("Hip/Torso/Head", 24, None),
    # 3 阶无缝眨眼表情贴片：位于头(24)正上方、前发/刘海/兜帽(26~29)正下方！
    "眨眼1":   ("Hip/Torso/Head", 25, None),
    "眨眼2":   ("Hip/Torso/Head", 25, None),
    "闭眼脸1": ("Hip/Torso/Head", 25, None),
    "前发": (
        "Hip/Torso/Head/HairSideBack", 26,
        dict(strength=13.0, wave_freq=5.6, phase=0.65, anchor_x=0.76, anchor_y=0.24,
             radial_weight=1.0, radial_pin_radius=0.22, v_min=0.0, v_max=1.0, grid=(8, 10))
    ),
    "前发2": (
        "Hip/Torso/Head", 27,
        dict(strength=3.2, wave_freq=3.6, phase=1.5, anchor_x=0.5, anchor_y=0.45,
             radial_weight=0.0, radial_pin_radius=0.2, v_min=0.0, v_max=1.0, grid=(4, 5))
    ),
    "刘海": (
        "Hip/Torso/Head", 28,
        dict(strength=2.2, wave_freq=3.2, phase=2.0, anchor_x=0.5, anchor_y=0.50,
             radial_weight=0.0, radial_pin_radius=0.2, v_min=0.0, v_max=1.0, grid=(4, 5))
    ),
    "兜帽":  ("Hip/Torso/Head", 29, None),
    "前披风": (
        "Hip/Torso/CloakFront", 30,
        dict(strength=25.0, wave_freq=7.4, phase=0.0, anchor_x=0.75, anchor_y=0.07,
             radial_weight=1.0, radial_pin_radius=0.16, v_min=0.0, v_max=1.0, grid=(14, 14))
    ),
    # 独立领口黑蝴蝶结胸针：挂在 Torso 胸前纹丝不动，披风大风后扬时领口依然端正精致！
    "蝴蝶结": ("Hip/Torso", 31, None),
}

# ==============================================================================
# 3. 骨骼静态（Rest Pose）自然世界倾角（用于解剖学世界角 -> 局部旋转转换）
# 约定：0 = 竖直向下 (+Y)；+ = 顺时针向后(-X)；- = 逆时针向前(+X)
# 膝盖弯曲 knee_bend >= 0（只向后弯）；手肘弯曲 elbow_bend <= 0（只向前弯）
# ==============================================================================
REST_HIP_POS = (45.0, -560.0)
REST_TORSO_LOCAL_POS = (0.0, -125.0)

# Leg 1 (近/左腿): Thigh (6,-555)->(-33,-328), Shin (-33,-328)->ankle(-65,-70)
REST_THIGH1_W = math.atan2(39.0, 227.0)   # +0.1701 rad
REST_SHIN1_W  = math.atan2(32.0, 258.0)   # +0.1234 rad
REST_KNEE1_L  = REST_SHIN1_W - REST_THIGH1_W  # -0.0467 rad

# Leg 2 (远/右腿): Thigh (96,-552)->(84,-337), Shin (84,-337)->ankle(95,-70)
REST_THIGH2_W = math.atan2(12.0, 215.0)   # +0.0558 rad
REST_SHIN2_W  = math.atan2(-11.0, 267.0)  # -0.0412 rad
REST_KNEE2_L  = REST_SHIN2_W - REST_THIGH2_W  # -0.0970 rad

# Arm 1 (近/左臂): (-6,-845)->(-51,-706)->(-96,-575)
REST_ARM1U_W  = math.atan2(45.0, 139.0)   # +0.3131 rad
REST_ARM1L_W  = math.atan2(45.0, 131.0)   # +0.3310 rad
REST_ELBOW1_L = REST_ARM1L_W - REST_ARM1U_W

# Arm 2 (远/右臂): (108,-818)->(139,-697)->(189,-570)
REST_ARM2U_W  = math.atan2(-31.0, 121.0)  # -0.2508 rad
REST_ARM2L_W  = math.atan2(-50.0, 127.0)  # -0.3750 rad
REST_ELBOW2_L = REST_ARM2L_W - REST_ARM2U_W

# 脚底接触点（相对脚踝 Foot1/Foot2 的局部向量，用于 FK 精确解算脚掌贴地与 Hip.y）
LEG1_THIGH_VEC = (-39.0, 227.0)
LEG1_SHIN_VEC  = (-55.0, 262.0)   # Shin1(-33,-328) -> Foot1(-88,-66)
LEG1_HIP_OFF   = (6.0 - 45.0, -555.0 - (-560.0))
LEG1_SOLE_PTS  = [(-38.0, 102.0), (15.0, 105.0), (65.0, 106.0)]

LEG2_THIGH_VEC = (-12.0, 215.0)
LEG2_SHIN_VEC  = (11.0, 263.0)    # Shin2(84,-337) -> Foot2(95,-74)
LEG2_HIP_OFF   = (96.0 - 45.0, -552.0 - (-560.0))
LEG2_SOLE_PTS  = [(-35.0, 88.0), (35.0, 90.0), (108.0, 91.0)]


def rot2d(vx: float, vy: float, ang: float):
    c, s = math.cos(ang), math.sin(ang)
    return (vx * c - vy * s, vx * s + vy * c)


def leg_local_rots(leg_idx: int, thigh_w: float, knee_bend: float, hip_rot: float = 0.0, foot_w: float = 0.0):
    """把解剖学世界角 (thigh_w, knee_bend>=0, foot_w) 转为 Godot 局部骨骼旋转。
    foot_w: 期望脚掌的世界倾角（0.0 = 脚底严格水平贴地；+ = 绷脚尖/脚尖朝下；- = 脚跟先着地/勾脚）。
    """
    if leg_idx == 1:
        t_rot = (thigh_w - hip_rot) - REST_THIGH1_W
        s_rot = knee_bend - REST_KNEE1_L
    else:
        t_rot = (thigh_w - hip_rot) - REST_THIGH2_W
        s_rot = knee_bend - REST_KNEE2_L
    # 反算踝关节局部转角，使 Foot 世界倾角精确达到 foot_w（并限制在真实人体/军靴舒适范围内 [-0.62, +0.68]）
    raw_f = foot_w - (hip_rot + t_rot + s_rot)
    f_rot = max(-0.62, min(0.68, raw_f))
    return (round(t_rot, 4), round(s_rot, 4), round(f_rot, 4))


def arm_local_rots(arm_idx: int, upper_w: float, elbow_bend: float, wrist_rot: float, torso_world_rot: float):
    """把解剖学世界角 (upper_w, elbow_bend<=0) 转为 Godot 局部骨骼旋转（自动补偿躯干前倾）。"""
    if arm_idx == 1:
        u_rot = (upper_w - torso_world_rot) - REST_ARM1U_W
        l_rot = elbow_bend - REST_ELBOW1_L
    else:
        u_rot = (upper_w - torso_world_rot) - REST_ARM2U_W
        l_rot = elbow_bend - REST_ELBOW2_L
    return (round(u_rot, 4), round(l_rot, 4), round(wrist_rot, 4))


def fk_boot_lowest_y(hip_y: float, hip_rot: float, leg_idx: int, t_rot: float, s_rot: float, f_rot: float = 0.0):
    """前向运动学：计算某条腿在给定姿态（含踝关节转角）下靴底最低点的 rig Y 坐标（+Y 向下）。"""
    if leg_idx == 1:
        hoff, tvec, svec, spts = LEG1_HIP_OFF, LEG1_THIGH_VEC, LEG1_SHIN_VEC, LEG1_SOLE_PTS
    else:
        hoff, tvec, svec, spts = LEG2_HIP_OFF, LEG2_THIGH_VEC, LEG2_SHIN_VEC, LEG2_SOLE_PTS
    _, hy = rot2d(hoff[0], hoff[1], hip_rot)
    _, ky = rot2d(tvec[0], tvec[1], hip_rot + t_rot)
    _, ay = rot2d(svec[0], svec[1], hip_rot + t_rot + s_rot)
    ankle_y = hip_y + hy + ky + ay
    max_y = -1e9
    for sx, sy in spts:
        _, fy = rot2d(sx, sy, hip_rot + t_rot + s_rot + f_rot)
        y = ankle_y + fy
        if y > max_y:
            max_y = y
    return max_y


def solve_hip_y_for_ground(hip_rot: float, t1: float, s1: float, f1: float, t2: float, s2: float, f2: float, target_ground_y: float = 34.0):
    """反解 Hip.y，使当前最低的支撑靴底恰好贴住 target_ground_y。"""
    y1 = fk_boot_lowest_y(REST_HIP_POS[1], hip_rot, 1, t1, s1, f1)
    y2 = fk_boot_lowest_y(REST_HIP_POS[1], hip_rot, 2, t2, s2, f2)
    lowest = max(y1, y2)
    return round(REST_HIP_POS[1] + (target_ground_y - lowest), 1)


def build_polygon2d_grid(w: int, h: int, nx: int, ny: int):
    """生成 (nx x ny) 细分三角形网格的 polygon / uv / polygons 字符串，居中对齐与 Sprite2D 完全一致。"""
    poly_vals = []
    uv_vals = []
    hw, hh = w / 2.0, h / 2.0
    for iy in range(ny + 1):
        fy = iy / ny
        py = round(fy * h - hh, 2)
        vy = round(fy * h, 2)
        for ix in range(nx + 1):
            fx = ix / nx
            px = round(fx * w - hw, 2)
            vx = round(fx * w, 2)
            poly_vals.append(f"{px}, {py}")
            uv_vals.append(f"{vx}, {vy}")

    tris = []
    stride = nx + 1
    for iy in range(ny):
        for ix in range(nx):
            i00 = iy * stride + ix
            i10 = i00 + 1
            i01 = (iy + 1) * stride + ix
            i11 = i01 + 1
            tris.append(f"PackedInt32Array({i00}, {i10}, {i11})")
            tris.append(f"PackedInt32Array({i00}, {i11}, {i01})")

    return (
        f"PackedVector2Array({', '.join(poly_vals)})",
        f"PackedVector2Array({', '.join(uv_vals)})",
        f"[{', '.join(tris)}]",
    )


def build_animations(sk: str):
    """生成全部 6 组完整动画（所有动画统一给全部 16 根躯体骨骼打关键帧，绝无停步僵腿）。"""

    # 统一受 AnimationPlayer 控制的 18 条骨骼属性轨道（含左右脚踝 Foot1/Foot2，彻底告别僵尸踩高跷！）
    TRACK_PATHS = [
        ("hip_pos",      f"{sk}/Hip:position"),
        ("hip_rot",      f"{sk}/Hip:rotation"),
        ("torso_pos",    f"{sk}/Hip/Torso:position"),
        ("torso_rot",    f"{sk}/Hip/Torso:rotation"),
        ("head_rot",     f"{sk}/Hip/Torso/Head:rotation"),
        ("skirt_rot",    f"{sk}/Hip/SkirtRoot:rotation"),
        ("thigh1_rot",   f"{sk}/Hip/Thigh1:rotation"),
        ("shin1_rot",    f"{sk}/Hip/Thigh1/Shin1:rotation"),
        ("foot1_rot",    f"{sk}/Hip/Thigh1/Shin1/Foot1:rotation"),
        ("thigh2_rot",   f"{sk}/Hip/Thigh2:rotation"),
        ("shin2_rot",    f"{sk}/Hip/Thigh2/Shin2:rotation"),
        ("foot2_rot",    f"{sk}/Hip/Thigh2/Shin2/Foot2:rotation"),
        ("arm1u_rot",    f"{sk}/Hip/Torso/Arm1Upper:rotation"),
        ("arm1l_rot",    f"{sk}/Hip/Torso/Arm1Upper/Arm1Lower:rotation"),
        ("hand1_rot",    f"{sk}/Hip/Torso/Arm1Upper/Arm1Lower/Hand1:rotation"),
        ("arm2u_rot",    f"{sk}/Hip/Torso/Arm2Upper:rotation"),
        ("arm2l_rot",    f"{sk}/Hip/Torso/Arm2Upper/Arm2Lower:rotation"),
        ("hand2_rot",    f"{sk}/Hip/Torso/Arm2Upper/Arm2Lower/Hand2:rotation"),
    ]

    def fmt_val(key: str, val):
        if key.endswith("_pos"):
            return f"Vector2({val[0]}, {val[1]})"
        return f"{round(float(val), 4)}"

    def make_anim_block(anim_id: str, name: str, length: float, loop_mode: int, times: list, frames: list, interp: int = 2):
        tracks_txt = []
        t_str = ", ".join(str(round(t, 4)) for t in times)
        tr_str = ", ".join("1" for _ in times)
        for idx, (k, path) in enumerate(TRACK_PATHS):
            v_str = ", ".join(fmt_val(k, fr[k]) for fr in frames)
            tracks_txt.append(
                f'tracks/{idx}/type = "value"\n'
                f'tracks/{idx}/imported = false\n'
                f'tracks/{idx}/enabled = true\n'
                f'tracks/{idx}/path = NodePath("{path}")\n'
                f'tracks/{idx}/interp = {interp}\n'
                f'tracks/{idx}/loop_wrap = true\n'
                f'tracks/{idx}/keys = {{\n'
                f'"times": PackedFloat32Array({t_str}),\n'
                f'"transitions": PackedFloat32Array({tr_str}),\n'
                f'"update": 0,\n'
                f'"values": [{v_str}]\n'
                f'}}'
            )
        loop_line = f"loop_mode = {loop_mode}\n" if loop_mode else ""
        return (
            f'[sub_resource type="Animation" id="{anim_id}"]\n'
            f'resource_name = "{name}"\n'
            f'length = {length}\n'
            f'{loop_line}'
            + "\n".join(tracks_txt)
        )

    def rest_frame(**overrides):
        fr = {
            "hip_pos": REST_HIP_POS,
            "hip_rot": 0.0,
            "torso_pos": REST_TORSO_LOCAL_POS,
            "torso_rot": 0.0,
            "head_rot": 0.0,
            "skirt_rot": 0.0,
            "thigh1_rot": 0.0,
            "shin1_rot": 0.0,
            "foot1_rot": 0.0,
            "thigh2_rot": 0.0,
            "shin2_rot": 0.0,
            "foot2_rot": 0.0,
            "arm1u_rot": 0.0,
            "arm1l_rot": 0.0,
            "hand1_rot": 0.0,
            "arm2u_rot": 0.0,
            "arm2l_rot": 0.0,
            "hand2_rot": 0.0,
        }
        fr.update(overrides)
        return fr

    anims = []

    # ------------------------------------------------------------------
    # 0. RESET 轨道（保证 Godot 编辑器预览和重置基准完全干净）
    # ------------------------------------------------------------------
    anims.append(make_anim_block("Animation_reset", "RESET", 0.001, 0, [0.0], [rest_frame()], interp=1))

    # ------------------------------------------------------------------
    # 辅助：周期 C1 三次 Hermite 样条采样（消除循环首尾重复关键帧导致的切线顿挫）
    # ------------------------------------------------------------------
    def eval_periodic(arr: list, u: float) -> float:
        n = len(arr)
        x = (u % 1.0) * n
        i = int(math.floor(x)) % n
        t = x - math.floor(x)
        p0 = arr[(i - 1) % n]
        p1 = arr[i]
        p2 = arr[(i + 1) % n]
        p3 = arr[(i + 2) % n]
        m1 = 0.5 * (p2 - p0)
        m2 = 0.5 * (p3 - p1)
        t2 = t * t
        t3 = t2 * t
        return (2.0 * t3 - 3.0 * t2 + 1.0) * p1 + (t3 - 2.0 * t2 + t) * m1 + (-2.0 * t3 + 3.0 * t2) * p2 + (t3 - t2) * m2

    # ------------------------------------------------------------------
    # 1. IDLE（双脚 100% 稳踩地面不漂浮！胸腔 -> 肩大臂 -> 头部 -> 前臂指尖 逐级错相柔和呼吸）
    # ------------------------------------------------------------------
    idle_n = 16
    idle_len = 2.8
    idle_times = [round(k * (idle_len / idle_n), 4) for k in range(idle_n)]
    idle_frames = []
    for k in range(idle_n):
        phi = 2.0 * math.pi * (k / idle_n)
        # 吸气在 u=0.5 达顶峰 (-cos(phi) = +1)，各级关节带真实生物力学相位滞后（Overlapping Action）
        breath = 0.5 * (1.0 - math.cos(phi))
        b_torso = 0.5 * (1.0 - math.cos(phi - 0.24))
        b_shldr = 0.5 * (1.0 - math.cos(phi - 0.44))
        b_head  = 0.5 * (1.0 - math.cos(phi - 0.66))
        b_wrist = 0.5 * (1.0 - math.cos(phi - 0.96))
        idle_frames.append(rest_frame(
            torso_pos=(0.0, round(-125.0 - 6.0 * breath, 2)),
            torso_rot=round(0.004 - 0.026 * b_torso, 4),
            head_rot=round(-0.004 + 0.028 * b_head, 4),
            arm1u_rot=round(-0.015 + 0.046 * b_shldr, 4),
            arm1l_rot=round(-0.025 - 0.030 * b_wrist, 4),
            hand1_rot=round(0.010 - 0.034 * b_wrist, 4),
            arm2u_rot=round(0.015 - 0.044 * b_shldr, 4),
            arm2l_rot=round(-0.020 - 0.028 * b_wrist, 4),
            hand2_rot=round(-0.010 + 0.032 * b_wrist, 4),
        ))
    anims.append(make_anim_block("Animation_idle", "idle", idle_len, 1, idle_times, idle_frames))

    # ------------------------------------------------------------------
    # 2. RUN（16 采样 FK 精确接地短跑生物力学步态：
    #    触地 -> 屈膝吸震重心最低 -> 伸膝推进 -> 脚踝爆发蹬伸腾空顶点，零入地、零刮地、手肘手腕错相鞭摆！）
    # ------------------------------------------------------------------
    ctrl_thigh = [-0.45, -0.18,  0.14,  0.50,  0.48,  0.02, -0.44, -0.55]
    ctrl_knee  = [ 0.36,  0.64,  0.34,  0.16,  0.96,  1.18,  0.86,  0.48]
    ctrl_foot  = [-0.20,  0.00,  0.06,  0.50,  0.66,  0.44,  0.12, -0.12]

    ctrl_arm_u = [ 0.48,  0.24, -0.06, -0.36, -0.46, -0.22,  0.10,  0.38]
    ctrl_arm_l = [-0.50, -0.68, -0.90, -1.12, -1.16, -1.02, -0.80, -0.58]
    ctrl_wrist = [-0.15, -0.07,  0.03,  0.11,  0.14,  0.08, -0.01, -0.11]

    run_n = 16
    run_len = 0.48
    run_times = [round(k * (run_len / run_n), 4) for k in range(run_n)]
    g1_plane, g2_plane = 37.0, 22.5

    raw_run_hy = []
    run_sample_cache = []
    for k in range(run_n):
        u1 = k / run_n
        u2 = (u1 + 0.5) % 1.0
        phi2 = 2.0 * math.pi * (2.0 * u1)

        th1 = eval_periodic(ctrl_thigh, u1)
        kn1 = max(0.08, eval_periodic(ctrl_knee, u1))
        fw1 = eval_periodic(ctrl_foot, u1)
        th2 = eval_periodic(ctrl_thigh, u2)
        kn2 = max(0.08, eval_periodic(ctrl_knee, u2))
        fw2 = eval_periodic(ctrl_foot, u2)

        h_rot = round(0.076 + 0.016 * math.sin(phi2), 4)
        t_rot = round(0.278 + 0.026 * math.sin(phi2 - 0.28), 4)
        hd_rot = round(-0.292 - 0.024 * math.sin(phi2 - 0.55), 4)
        sk_rot = round(0.22 + 0.055 * math.sin(phi2 - 0.85), 4)

        t1, s1, f1 = leg_local_rots(1, th1 - 0.02, kn1, h_rot, fw1)
        t2, s2, f2 = leg_local_rots(2, th2,        kn2, h_rot, fw2)

        # 前臂与手腕相对大臂延迟约 30~55ms，消除木偶直摆臂
        a1_u = eval_periodic(ctrl_arm_u, u1)
        a1_l = eval_periodic(ctrl_arm_l, (u1 - 0.055) % 1.0)
        w1_w = eval_periodic(ctrl_wrist, (u1 - 0.105) % 1.0)
        a2_u = eval_periodic(ctrl_arm_u, u2)
        a2_l = eval_periodic(ctrl_arm_l, (u2 - 0.055) % 1.0)
        w2_w = eval_periodic(ctrl_wrist, (u2 - 0.105) % 1.0)

        torso_w = h_rot + t_rot
        a1u, a1l, w1 = arm_local_rots(1, a1_u, a1_l, w1_w, torso_w)
        a2u, a2l, w2 = arm_local_rots(2, a2_u, a2_l, w2_w, torso_w)

        y1_r = fk_boot_lowest_y(REST_HIP_POS[1], h_rot, 1, t1, s1, f1)
        y2_r = fk_boot_lowest_y(REST_HIP_POS[1], h_rot, 2, t2, s2, f2)
        hy_ceil = min(REST_HIP_POS[1] + (g1_plane - y1_r), REST_HIP_POS[1] + (g2_plane - y2_r))
        com_wave = -540.0 + 9.5 * math.sin(phi2)
        raw_run_hy.append(min(hy_ceil, com_wave))
        run_sample_cache.append((phi2, h_rot, t_rot, hd_rot, sk_rot, t1, s1, f1, t2, s2, f2, a1u, a1l, w1, a2u, a2l, w2, hy_ceil))

    run_frames = []
    for k in range(run_n):
        phi2, h_rot, t_rot, hd_rot, sk_rot, t1, s1, f1, t2, s2, f2, a1u, a1l, w1, a2u, a2l, w2, hy_ceil = run_sample_cache[k]
        hy_smooth = 0.22 * raw_run_hy[(k - 1) % run_n] + 0.56 * raw_run_hy[k] + 0.22 * raw_run_hy[(k + 1) % run_n]
        hip_y = round(min(hy_smooth, hy_ceil + 1.2), 1)
        hip_x = round(REST_HIP_POS[0] + 10.0 + 3.4 * math.sin(phi2 - 0.45), 1)
        torso_dy = round(-125.0 - 1.8 * math.sin(phi2 - 0.35), 2)
        run_frames.append(rest_frame(
            hip_pos=(hip_x, hip_y),
            hip_rot=h_rot,
            torso_pos=(0.0, torso_dy),
            torso_rot=t_rot,
            head_rot=hd_rot,
            skirt_rot=sk_rot,
            thigh1_rot=t1, shin1_rot=s1, foot1_rot=f1,
            thigh2_rot=t2, shin2_rot=s2, foot2_rot=f2,
            arm1u_rot=a1u, arm1l_rot=a1l, hand1_rot=w1,
            arm2u_rot=a2u, arm2l_rot=a2l, hand2_rot=w2,
        ))

    anims.append(make_anim_block("Animation_run", "run", run_len, 1, run_times, run_frames))

    # ------------------------------------------------------------------
    # 3. JUMP_RISE（轻盈跃起：脚踝爆发蹬伸 -> 躯干舒展上拔 -> 空中优雅提膝收腿）
    # ------------------------------------------------------------------
    def make_pose_frame(hip_dy, h_rot, t_rot, hd_rot, sk_rot, cf_rot,
                        leg1_wk, leg2_wk, arm1_wkw, arm2_wkw, ground_lock=False, foot1_w=None, foot2_w=None):
        torso_w = h_rot + t_rot
        f1_w = (0.0 if ground_lock else 0.46) if foot1_w is None else foot1_w
        f2_w = (0.0 if ground_lock else 0.42) if foot2_w is None else foot2_w
        t1, s1, f1 = leg_local_rots(1, leg1_wk[0], leg1_wk[1], h_rot, f1_w)
        t2, s2, f2 = leg_local_rots(2, leg2_wk[0], leg2_wk[1], h_rot, f2_w)
        a1u, a1l, w1 = arm_local_rots(1, arm1_wkw[0], arm1_wkw[1], arm1_wkw[2], torso_w)
        a2u, a2l, w2 = arm_local_rots(2, arm2_wkw[0], arm2_wkw[1], arm2_wkw[2], torso_w)
        if ground_lock:
            hy = solve_hip_y_for_ground(h_rot, t1, s1, f1, t2, s2, f2, target_ground_y=36.0)
        else:
            hy = round(REST_HIP_POS[1] + hip_dy, 1)
        return rest_frame(
            hip_pos=(REST_HIP_POS[0], hy),
            hip_rot=h_rot,
            torso_pos=REST_TORSO_LOCAL_POS,
            torso_rot=t_rot,
            head_rot=hd_rot,
            skirt_rot=sk_rot,
            thigh1_rot=t1, shin1_rot=s1, foot1_rot=f1,
            thigh2_rot=t2, shin2_rot=s2, foot2_rot=f2,
            arm1u_rot=a1u, arm1l_rot=a1l, hand1_rot=w1,
            arm2u_rot=a2u, arm2l_rot=a2l, hand2_rot=w2,
        )

    jump_times = [0.0, 0.045, 0.11, 0.18, 0.24]
    jump_frames = [
        # t=0.00 脚尖强力蹬地发力伸展
        make_pose_frame(
            hip_dy=-10.0, h_rot=-0.015, t_rot=0.08, hd_rot=-0.05, sk_rot=0.03, cf_rot=0.02,
            leg1_wk=( 0.20, 0.16), leg2_wk=(-0.18, 0.34),
            arm1_wkw=( 0.18, -0.26, -0.04), arm2_wkw=(-0.18, -0.34, 0.04),
            foot1_w=0.54, foot2_w=0.46,
        ),
        # t=0.045 离地冲刺拉伸
        make_pose_frame(
            hip_dy=-19.0, h_rot=-0.022, t_rot=0.06, hd_rot=-0.045, sk_rot=0.05, cf_rot=0.03,
            leg1_wk=( 0.22, 0.38), leg2_wk=(-0.34, 0.70),
            arm1_wkw=( 0.28, -0.31, -0.06), arm2_wkw=(-0.24, -0.40, 0.06),
            foot1_w=0.52, foot2_w=0.44,
        ),
        # t=0.11 提膝收腿上升
        make_pose_frame(
            hip_dy=-25.0, h_rot=-0.025, t_rot=0.048, hd_rot=-0.038, sk_rot=0.065, cf_rot=0.04,
            leg1_wk=( 0.21, 0.56), leg2_wk=(-0.45, 0.94),
            arm1_wkw=( 0.35, -0.35, -0.08), arm2_wkw=(-0.29, -0.44, 0.08),
        ),
        # t=0.18 接近顶点轻柔舒展
        make_pose_frame(
            hip_dy=-27.5, h_rot=-0.022, t_rot=0.042, hd_rot=-0.032, sk_rot=0.07, cf_rot=0.044,
            leg1_wk=( 0.22, 0.62), leg2_wk=(-0.48, 0.99),
            arm1_wkw=( 0.38, -0.37, -0.09), arm2_wkw=(-0.31, -0.46, 0.09),
        ),
        # t=0.24 空中跃起定格
        make_pose_frame(
            hip_dy=-28.0, h_rot=-0.020, t_rot=0.040, hd_rot=-0.030, sk_rot=0.07, cf_rot=0.045,
            leg1_wk=( 0.22, 0.64), leg2_wk=(-0.48, 1.00),
            arm1_wkw=( 0.39, -0.38, -0.10), arm2_wkw=(-0.31, -0.46, 0.10),
        ),
    ]
    anims.append(make_anim_block("Animation_jump_rise", "jump_rise", 0.24, 0, jump_times, jump_frames))

    # ------------------------------------------------------------------
    # 4. FALL（8 采样错相飘落循环：躯干、双臂与双腿非同步微浮，消除机械往复感）
    # ------------------------------------------------------------------
    fall_n = 8
    fall_len = 0.60
    fall_times = [round(k * (fall_len / fall_n), 4) for k in range(fall_n)]
    fall_frames = []
    for k in range(fall_n):
        phi = 2.0 * math.pi * (k / fall_n)
        w_body = 0.5 * (1.0 - math.cos(phi))
        w_arms = 0.5 * (1.0 - math.cos(phi - 0.55))
        w_legs = 0.5 * (1.0 - math.cos(phi - 0.32))
        fall_frames.append(make_pose_frame(
            hip_dy=round(-12.0 - 5.5 * w_body, 2),
            h_rot=round(0.020 - 0.010 * w_body, 4),
            t_rot=round(-0.040 - 0.020 * w_body, 4),
            hd_rot=round(0.070 + 0.020 * w_arms, 4),
            sk_rot=round(-0.030 - 0.015 * w_body, 4),
            cf_rot=-0.02,
            leg1_wk=(round(0.14 + 0.04 * w_legs, 4), round(0.42 + 0.06 * w_legs, 4)),
            leg2_wk=(round(-0.20 - 0.04 * w_legs, 4), round(0.44 + 0.06 * w_legs, 4)),
            arm1_wkw=(round(0.42 + 0.07 * w_arms, 4), round(-0.30 - 0.04 * w_arms, 4), round(-0.10 - 0.03 * w_arms, 4)),
            arm2_wkw=(round(-0.38 - 0.07 * w_arms, 4), round(-0.34 - 0.04 * w_arms, 4), round(0.10 + 0.03 * w_arms, 4)),
            foot1_w=0.38, foot2_w=0.32,
        ))
    anims.append(make_anim_block("Animation_fall", "fall", fall_len, 1, fall_times, fall_frames))

    # ------------------------------------------------------------------
    # 5. LAND（深屈膝砸地吸震缓冲：触地顺压 -> 屈膝最低点 -> 弹性撑起回稳，0.28s）
    # ------------------------------------------------------------------
    land_times = [0.0, 0.055, 0.125, 0.205, 0.28]
    land_frames = [
        make_pose_frame(
            hip_dy=0.0, h_rot=0.04, t_rot=0.14, hd_rot=-0.09, sk_rot=0.06, cf_rot=0.03,
            leg1_wk=(-0.22, 0.42), leg2_wk=(-0.28, 0.44),
            arm1_wkw=( 0.42, -0.30, -0.08), arm2_wkw=(-0.36, -0.30, 0.08),
            ground_lock=True,
        ),
        make_pose_frame(
            hip_dy=0.0, h_rot=0.082, t_rot=0.28, hd_rot=-0.21, sk_rot=0.14, cf_rot=0.07,
            leg1_wk=(-0.54, 0.82), leg2_wk=(-0.60, 0.86),
            arm1_wkw=( 0.60, -0.44, -0.14), arm2_wkw=(-0.50, -0.42, 0.12),
            ground_lock=True,
        ),
        make_pose_frame(
            hip_dy=0.0, h_rot=0.046, t_rot=0.16, hd_rot=-0.12, sk_rot=0.08, cf_rot=0.04,
            leg1_wk=(-0.32, 0.50), leg2_wk=(-0.36, 0.52),
            arm1_wkw=( 0.38, -0.34, -0.07), arm2_wkw=(-0.32, -0.32, 0.07),
            ground_lock=True,
        ),
        make_pose_frame(
            hip_dy=0.0, h_rot=0.014, t_rot=0.045, hd_rot=-0.035, sk_rot=0.025, cf_rot=0.01,
            leg1_wk=(-0.10, 0.16), leg2_wk=(-0.12, 0.16),
            arm1_wkw=( 0.12, -0.16, -0.02), arm2_wkw=(-0.10, -0.15, 0.02),
            ground_lock=True,
        ),
        rest_frame(),
    ]
    anims.append(make_anim_block("Animation_land", "land", 0.28, 0, land_times, land_frames, interp=2))

    def make_combat_frame(torso_rot, head_rot, hip_rot, leg1, leg2, arm1, arm2, hip_dx=0.0, hip_dy=0.0, grounded=True, skirt_rot=None):
        f1_w = 0.0 if grounded else 0.48
        f2_w = (0.18 if leg2[0] > 0.65 else 0.0) if grounded else 0.52
        t1, s1, f1 = leg_local_rots(1, leg1[0], leg1[1], hip_rot, f1_w)
        t2, s2, f2 = leg_local_rots(2, leg2[0], leg2[1], hip_rot, f2_w)
        tw = hip_rot + torso_rot
        a1u, a1l, h1 = arm_local_rots(1, arm1[0], arm1[1], arm1[2], tw)
        a2u, a2l, h2 = arm_local_rots(2, arm2[0], arm2[1], arm2[2], tw)
        hy = solve_hip_y_for_ground(hip_rot, t1, s1, f1, t2, s2, f2) if grounded else REST_HIP_POS[1]
        clamped_dx = round(hip_dx * 0.24, 1)
        if skirt_rot is None:
            auto_skirt = max(-0.12, min(0.28, hip_dx * 0.0018 + torso_rot * 0.14 - hip_rot * 0.15))
        else:
            auto_skirt = skirt_rot
        return rest_frame(
            hip_pos=(round(REST_HIP_POS[0] + clamped_dx, 1), round(hy + hip_dy, 1)),
            hip_rot=hip_rot,
            torso_rot=torso_rot,
            head_rot=head_rot,
            skirt_rot=round(auto_skirt, 4),
            thigh1_rot=t1, shin1_rot=s1, foot1_rot=f1,
            thigh2_rot=t2, shin2_rot=s2, foot2_rot=f2,
            arm1u_rot=a1u, arm1l_rot=a1l, hand1_rot=h1,
            arm2u_rot=a2u, arm2l_rot=a2l, hand2_rot=h2,
        )

    # ------------------------------------------------------------------
    # 6. ATTACK_DASH（冲刺派生双手长剑贴地疾风突刺：收剑腰侧蓄势 -> 极限平刺贯穿，0.50s）
    # ------------------------------------------------------------------
    atk_dash_times = [0.0, 0.044, 0.076, 0.195, 0.355, 0.50]
    atk_dash_frames = [
        make_combat_frame(
            0.54, -0.44, 0.18,
            (-0.72, 1.16), (0.94, 0.24),
            (0.92, -1.48, 0.24), (0.78, -1.36, 0.20),
            hip_dx=4.0, hip_dy=22.0, grounded=False,
        ),
        make_combat_frame(
            0.62, -0.50, 0.20,
            (-0.78, 1.22), (0.98, 0.26),
            (1.06, -1.56, 0.28), (0.92, -1.44, 0.24),
            hip_dx=-4.0, hip_dy=18.0, grounded=False,
        ),
        make_combat_frame(
            0.74, -0.60, 0.23,
            (-0.92, 1.08), (0.98, 0.12),
            (-1.42, -0.14, 0.04), (-1.28, -0.20, 0.04),
            hip_dx=118.0, hip_dy=8.0, grounded=True,
        ),
        make_combat_frame(
            0.70, -0.56, 0.22,
            (-0.92, 1.06), (0.94, 0.14),
            (-1.38, -0.18, 0.06), (-1.24, -0.24, 0.06),
            hip_dx=112.0, grounded=True,
        ),
        make_combat_frame(
            0.38, -0.30, 0.11,
            (-0.62, 0.74), (0.62, 0.26),
            (-0.82, -0.42, 0.08), (-0.70, -0.48, 0.08),
            hip_dx=58.0, grounded=True,
        ),
        rest_frame(),
    ]
    anims.append(make_anim_block("Animation_attack_dash", "attack_dash", 0.50, 0, atk_dash_times, atk_dash_frames, interp=2))

    # ------------------------------------------------------------------
    # 13. DASH（极限低掠凶猛暗影疾冲：身体近乎贴地滑掠，让每一道红色残影都极度锋利帅气！0.28s）
    # ------------------------------------------------------------------
    dash_times = [0.0, 0.04, 0.20, 0.28]
    dash_frames = [
        # t=0.00 瞬间极低蹬地起冲，裙摆开始向后掀扬
        make_combat_frame(
            0.60, -0.50, 0.18,
            (-0.72, 1.14), (0.98, 0.24),
            (1.18, -0.34, 0.32), (1.02, -0.32, 0.22),
            hip_dx=-12.0, hip_dy=30.0, grounded=False, skirt_rot=0.18,
        ),
        # t=0.04 极限低掠疾冲剪影（裙摆大角度顺风向后掀飞，与高折前膝/直伸后腿形成极佳流线！）
        make_combat_frame(
            0.72, -0.60, 0.22,
            (-0.56, 1.32), (1.12, 0.16),
            (1.48, -0.18, 0.40), (1.28, -0.22, 0.30),
            hip_dx=28.0, hip_dy=44.0, grounded=False, skirt_rot=0.30,
        ),
        # t=0.20 保持高速低掠残影姿态
        make_combat_frame(
            0.66, -0.54, 0.20,
            (-0.52, 1.26), (1.06, 0.20),
            (1.40, -0.22, 0.36), (1.20, -0.26, 0.26),
            hip_dx=24.0, hip_dy=38.0, grounded=False, skirt_rot=0.26,
        ),
        # t=0.28 顺滑收势
        make_combat_frame(
            0.28, -0.22, 0.08,
            (-0.34, 0.58), (0.46, 0.34),
            (0.48, -0.48, 0.10), (0.38, -0.44, 0.06),
            hip_dx=8.0, hip_dy=12.0, grounded=False, skirt_rot=0.10,
        ),
    ]
    anims.append(make_anim_block("Animation_dash", "dash", 0.28, 0, dash_times, dash_frames, interp=2))

    # ------------------------------------------------------------------
    # 14. SWORD_SLASH_1（第1段：黑骑士式「半蹲低伏前冲 · 双手握细长剑大顺劈」，0.38s）
    # ------------------------------------------------------------------
    sw1_times = [0.0, 0.042, 0.088, 0.148, 0.245, 0.38]
    sw1_frames = [
        # t=0.00 半蹲蓄势：重心瞬间压低、双臂齐聚脑后凝剑起手
        make_combat_frame(
            0.16, -0.14, 0.05,
            (-0.76, 1.06), (0.72, 0.56),
            (-2.16, -0.58, -0.22), (-2.02, -0.64, -0.18),
            hip_dx=-24.0,
        ),
        # t=0.042 深蹲反拉顶点：双手紧握剑柄拉至高后方
        make_combat_frame(
            0.06, -0.06, 0.02,
            (-0.84, 1.16), (0.80, 0.62),
            (-2.56, -0.50, -0.26), (-2.42, -0.56, -0.22),
            hip_dx=-36.0,
        ),
        # t=0.088 贴地前冲横扫中段：半蹲猎豹前扑、双手合力向前猛劈！
        make_combat_frame(
            0.52, -0.42, 0.17,
            (-0.94, 1.18), (0.90, 0.20),
            (-1.18, -0.06, 0.08), (-1.04, -0.12, 0.08),
            hip_dx=54.0,
        ),
        # t=0.148 低伏冲刺斩透定格：深半蹲压低身形、双手在身前下方稳稳握剑斩透（双臂全部在躯干前侧清晰可见！）
        make_combat_frame(
            0.66, -0.52, 0.21,
            (-0.98, 1.22), (0.94, 0.14),
            (-0.36, -0.14, 0.24), (-0.24, -0.20, 0.22),
            hip_dx=96.0,
        ),
        # t=0.245 沉稳低伏残心
        make_combat_frame(
            0.54, -0.42, 0.17,
            (-0.88, 1.10), (0.84, 0.20),
            (-0.26, -0.22, 0.22), (-0.14, -0.28, 0.20),
            hip_dx=78.0,
        ),
        rest_frame(),
    ]
    anims.append(make_anim_block("Animation_sword_slash_1", "sword_slash_1", 0.38, 0, sw1_times, sw1_frames, interp=2))

    # ------------------------------------------------------------------
    # 15. SWORD_SLASH_2（第2段：保持低伏冲刺重心 · 双手合握大弧反撩斩，0.38s）
    # ------------------------------------------------------------------
    sw2_times = [0.0, 0.044, 0.092, 0.152, 0.250, 0.38]
    sw2_frames = [
        # t=0.00 紧接1段低伏半蹲姿：双手在身前下方压剑起势
        make_combat_frame(
            0.58, -0.46, 0.18,
            (-0.92, 1.20), (0.88, 0.34),
            (-0.24, -0.24, 0.22), (-0.12, -0.30, 0.20),
            hip_dx=-10.0,
        ),
        # t=0.044 极限深伏压低重心蓄撩
        make_combat_frame(
            0.64, -0.50, 0.20,
            (-0.96, 1.26), (0.92, 0.40),
            (-0.10, -0.28, 0.26), (0.02, -0.34, 0.24),
            hip_dx=-20.0,
        ),
        # t=0.092 低重心前掠斜上撩：双臂齐力破空上斩！
        make_combat_frame(
            0.22, -0.18, 0.07,
            (-0.92, 1.08), (0.90, 0.20),
            (-1.34, -0.06, -0.06), (-1.20, -0.12, -0.06),
            hip_dx=54.0,
        ),
        # t=0.152 半蹲挺身反弓上撩顶峰：双手合握高举过头，下盘依旧稳压蓄势！
        make_combat_frame(
            -0.16, 0.14, -0.05,
            (-0.88, 0.98), (0.88, 0.16),
            (-2.62, -0.08, -0.30), (-2.48, -0.14, -0.26),
            hip_dx=94.0,
        ),
        # t=0.250 高位收锋残心
        make_combat_frame(
            -0.10, 0.08, -0.03,
            (-0.76, 0.86), (0.76, 0.20),
            (-2.44, -0.20, -0.26), (-2.30, -0.26, -0.22),
            hip_dx=72.0,
        ),
        rest_frame(),
    ]
    anims.append(make_anim_block("Animation_sword_slash_2", "sword_slash_2", 0.38, 0, sw2_times, sw2_frames, interp=2))

    # ------------------------------------------------------------------
    # 16. SWORD_UP（双手低蹲爆发防空上劈，0.34s）
    # ------------------------------------------------------------------
    swu_times = [0.0, 0.044, 0.105, 0.21, 0.34]
    swu_frames = [
        make_combat_frame(
            0.46, -0.36, 0.14,
            (-0.74, 1.04), (0.72, 0.44),
            (0.42, -0.42, 0.20), (0.54, -0.48, 0.16),
            hip_dx=-16.0,
        ),
        make_combat_frame(
            -0.02, 0.02, -0.01,
            (-0.66, 0.80), (0.68, 0.24),
            (-1.55, -0.10, -0.06), (-1.42, -0.16, -0.06),
            hip_dx=14.0,
        ),
        make_combat_frame(
            -0.26, 0.24, -0.08,
            (-0.64, 0.68), (0.66, 0.20),
            (-2.86, -0.06, -0.26), (-2.72, -0.12, -0.22),
            hip_dx=28.0,
        ),
        make_combat_frame(
            -0.12, 0.10, -0.03,
            (-0.38, 0.44), (0.40, 0.20),
            (-2.16, -0.24, -0.16), (-2.04, -0.30, -0.14),
            hip_dx=14.0,
        ),
        rest_frame(),
    ]
    anims.append(make_anim_block("Animation_sword_up", "sword_up", 0.34, 0, swu_times, swu_frames, interp=2))

    # ------------------------------------------------------------------
    # 17. SWORD_DOWN（双手空中大弧下劈 Pogo，0.34s）
    # ------------------------------------------------------------------
    swd_times = [0.0, 0.044, 0.105, 0.21, 0.34]
    swd_frames = [
        make_combat_frame(
            -0.18, 0.14, -0.05,
            (-0.68, 1.22), (0.36, 0.94),
            (-2.20, -0.44, -0.22), (-2.06, -0.50, -0.18),
            hip_dx=-10.0, grounded=False,
        ),
        make_combat_frame(
            0.26, -0.22, 0.08,
            (-0.62, 1.16), (0.52, 0.80),
            (-0.78, -0.10, 0.10), (-0.64, -0.16, 0.08),
            hip_dx=10.0, grounded=False,
        ),
        make_combat_frame(
            0.56, -0.46, 0.18,
            (-0.58, 1.12), (0.66, 0.68),
            (0.64, -0.06, 0.30), (0.76, -0.12, 0.26),
            hip_dx=24.0, grounded=False,
        ),
        make_combat_frame(
            0.28, -0.22, 0.08,
            (-0.42, 0.86), (0.44, 0.64),
            (0.18, -0.32, 0.12), (0.28, -0.38, 0.10),
            grounded=False,
        ),
        make_combat_frame(
            0.04, -0.02, 0.01,
            (-0.24, 0.62), (0.24, 0.56),
            (-0.20, -0.52, 0.0), (0.20, -0.48, 0.0),
            grounded=False,
        ),
    ]
    anims.append(make_anim_block("Animation_sword_down", "sword_down", 0.34, 0, swd_times, swd_frames, interp=2))

    # ------------------------------------------------------------------
    # 18. SWORD_HEAVY_SPIN（蓄力头顶举剑释放重击：双手在头顶正上方起势 -> 小幅轻跃前冲 -> 巨型半月圆弧狠劈至脚底 -> 深半蹲残心！0.46s）
    # ------------------------------------------------------------------
    swh_times = [0.0, 0.060, 0.125, 0.195, 0.320, 0.46]
    swh_frames = [
        # t=0.00 承接头顶正上方蓄力举剑姿
        make_combat_frame(
            -0.12, 0.10, -0.04,
            (-0.72, 1.06), (0.68, 0.56),
            (-2.68, -0.58, -0.15), (-2.54, -0.62, -0.12),
            hip_dx=-22.0, grounded=True,
        ),
        # t=0.060 小幅轻盈跃起：双腿微收贴空前扑、双手在头顶正上方把剑向后拉满蓄力！
        make_combat_frame(
            -0.18, 0.14, -0.06,
            (-0.70, 1.24), (0.40, 1.02),
            (-2.78, -0.46, -0.18), (-2.64, -0.52, -0.16),
            hip_dx=-12.0, hip_dy=-48.0, grounded=False,
        ),
        # t=0.125 凌空雷霆下劈中段：双手合力把长剑由头顶狠狠砸向前下方，划出贯穿头顶到脚底的巨大半月弧！
        make_combat_frame(
            0.48, -0.40, 0.16,
            (-0.78, 1.12), (0.76, 0.42),
            (-0.92, -0.06, 0.14), (-0.78, -0.12, 0.12),
            hip_dx=68.0, hip_dy=-18.0, grounded=False,
        ),
        # t=0.195 落地深半蹲斩透终点：全重压入石板地面、双手在身前低位贯地残心！
        make_combat_frame(
            0.70, -0.56, 0.23,
            (-1.00, 1.26), (0.96, 0.14),
            (-0.34, -0.12, 0.26), (-0.22, -0.18, 0.24),
            hip_dx=110.0, grounded=True,
        ),
        # t=0.320 沉稳低伏半蹲残心定格
        make_combat_frame(
            0.60, -0.48, 0.19,
            (-0.90, 1.14), (0.86, 0.18),
            (-0.24, -0.20, 0.24), (-0.12, -0.26, 0.22),
            hip_dx=92.0, grounded=True,
        ),
        rest_frame(),
    ]
    anims.append(make_anim_block("Animation_sword_heavy_spin", "sword_heavy_spin", 0.46, 0, swh_times, swh_frames, interp=2))

    # ------------------------------------------------------------------
    # 19. SWORD_CHARGE_HOLD（蓄力举剑姿：长按蓄力期间双手高举长剑过头顶微颤蓄势，循环呼吸 0.60s）
    # ------------------------------------------------------------------
    swc_times = [0.0, 0.30, 0.60]
    swc_frames = [
        make_combat_frame(
            -0.20, 0.16, -0.06,
            (-0.56, 0.80), (0.54, 0.44),
            (-2.64, -0.46, -0.26), (-2.50, -0.52, -0.22),
            hip_dx=-18.0, grounded=True,
        ),
        make_combat_frame(
            -0.24, 0.20, -0.07,
            (-0.60, 0.86), (0.58, 0.48),
            (-2.74, -0.42, -0.28), (-2.60, -0.48, -0.24),
            hip_dx=-22.0, grounded=True,
        ),
        make_combat_frame(
            -0.20, 0.16, -0.06,
            (-0.56, 0.80), (0.54, 0.44),
            (-2.64, -0.46, -0.26), (-2.50, -0.52, -0.22),
            hip_dx=-18.0, grounded=True,
        ),
    ]
    anims.append(make_anim_block("Animation_sword_charge_hold", "sword_charge_hold", 0.60, 1, swc_times, swc_frames, interp=2))

    return anims


def build_scene(meta_path, output):
    with open(meta_path, "r", encoding="utf-8") as f:
        meta = json.load(f)
    layer_by_name = {l["name"]: l for l in meta["layers"]}

    # 自动根据实际导出的裙子坐标刷新四层裙摆的 v_min / v_max（兼容重新导出 KRA）
    skirt_names = ["裙子1", "裙子2", "裙子3", "裙底"]
    if all(sn in layer_by_name for sn in skirt_names):
        global SKIRT_Y_TOP, SKIRT_Y_BOT
        SKIRT_Y_TOP = min(layer_by_name[sn]["center_offset"][1] - layer_by_name[sn]["size"][1] / 2.0 for sn in skirt_names)
        SKIRT_Y_BOT = max(layer_by_name[sn]["center_offset"][1] + layer_by_name[sn]["size"][1] / 2.0 for sn in skirt_names)
        for sn in skirt_names:
            info = layer_by_name[sn]
            top_y = info["center_offset"][1] - info["size"][1] / 2.0
            bot_y = info["center_offset"][1] + info["size"][1] / 2.0
            vmin, vmax = skirt_v_range(top_y, bot_y)
            PART_RULES[sn][2]["v_min"] = vmin
            PART_RULES[sn][2]["v_max"] = vmax

    # 计算每个骨骼的世界坐标与相对父骨骼的局部坐标
    bone_world = {}
    bone_local = {}
    for name, parent, wpos in BONES:
        full_path = f"{parent}/{name}" if parent else name
        bone_world[full_path] = wpos
        if parent:
            pw = bone_world[parent]
            bone_local[full_path] = (round(wpos[0] - pw[0], 2), round(wpos[1] - pw[1], 2))
        else:
            bone_local[full_path] = (round(wpos[0], 2), round(wpos[1], 2))

    ext_resources = [
        '[ext_resource type="Script" path="res://scripts/player.gd" id="1_player"]',
        '[ext_resource type="Shader" path="res://shaders/wind_sway.gdshader" id="2_wind"]',
    ]
    ext_id_map = {}
    rid = 3
    for pname in PART_RULES:
        if pname in layer_by_name:
            fname = layer_by_name[pname]["file"]
            key = f"{rid}_tex"
            ext_id_map[pname] = key
            ext_resources.append(
                f'[ext_resource type="Texture2D" path="res://assets/character/red_riding_hood/{fname}" id="{key}"]'
            )
            rid += 1
    front_tex_id = None
    if "正面" in layer_by_name:
        front_tex_id = f"{rid}_tex"
        front_file = layer_by_name["正面"]["file"]
        ext_resources.append(
            f'[ext_resource type="Texture2D" path="res://assets/character/red_riding_hood/{front_file}" id="{front_tex_id}"]'
        )
        rid += 1

    sub_resources = [
        '[sub_resource type="CapsuleShape2D" id="CapsuleShape2D_body"]\nradius = 34.0\nheight = 250.0'
    ]

    mat_id_map = {}
    mid = 1
    for pname, (_, _, wind) in PART_RULES.items():
        if wind and pname in layer_by_name:
            mat_key = f"ShaderMaterial_{mid}"
            mat_id_map[pname] = mat_key
            sub_resources.append(
                f'[sub_resource type="ShaderMaterial" id="{mat_key}"]\n'
                f'shader = ExtResource("2_wind")\n'
                f'shader_parameter/wind_phase = 0.0\n'
                f'shader_parameter/strength = {wind["strength"]}\n'
                f'shader_parameter/wave_frequency = {wind["wave_freq"]}\n'
                f'shader_parameter/phase_offset = {wind["phase"]}\n'
                f'shader_parameter/anchor_y = {wind["anchor_y"]}\n'
                f'shader_parameter/anchor_x = {wind["anchor_x"]}\n'
                f'shader_parameter/radial_weight = {wind["radial_weight"]}\n'
                f'shader_parameter/radial_pin_radius = {wind["radial_pin_radius"]}\n'
                f'shader_parameter/v_min = {wind["v_min"]}\n'
                f'shader_parameter/v_max = {wind["v_max"]}\n'
                f'shader_parameter/ruffle_strength = {wind.get("ruffle_strength", 0.0)}\n'
                f'shader_parameter/lift_ratio = {wind.get("lift_ratio", 0.0)}\n'
                f'shader_parameter/drag_offset = Vector2(0, 0)'
            )
            mid += 1

    sk = "RigRoot/Skeleton2D"
    sub_resources.extend(build_animations(sk))

    sub_resources.append(
        '[sub_resource type="AnimationLibrary" id="AnimationLibrary_main"]\n'
        '_data = {\n'
        '&"RESET": SubResource("Animation_reset"),\n'
        '&"attack_dash": SubResource("Animation_attack_dash"),\n'
        '&"dash": SubResource("Animation_dash"),\n'
        '&"fall": SubResource("Animation_fall"),\n'
        '&"idle": SubResource("Animation_idle"),\n'
        '&"jump_rise": SubResource("Animation_jump_rise"),\n'
        '&"land": SubResource("Animation_land"),\n'
        '&"run": SubResource("Animation_run"),\n'
        '&"sword_charge_hold": SubResource("Animation_sword_charge_hold"),\n'
        '&"sword_down": SubResource("Animation_sword_down"),\n'
        '&"sword_heavy_spin": SubResource("Animation_sword_heavy_spin"),\n'
        '&"sword_slash_1": SubResource("Animation_sword_slash_1"),\n'
        '&"sword_slash_2": SubResource("Animation_sword_slash_2"),\n'
        '&"sword_up": SubResource("Animation_sword_up")\n'
        '}'
    )

    # 组装节点树
    nodes = [
        '[node name="Player" type="CharacterBody2D"]\nscript = ExtResource("1_player")',
        '[node name="CollisionShape2D" type="CollisionShape2D" parent="."]\nposition = Vector2(0, -125)\nshape = SubResource("CapsuleShape2D_body")',
        # 微微抬高 7px，让双靴底恰好稳稳踩在地面线上（不再陷入地面 10px）
        '[node name="RigRoot" type="Node2D" parent="."]\ntexture_filter = 4\nposition = Vector2(0, -7)\nscale = Vector2(0.24, 0.24)',
        '[node name="Skeleton2D" type="Skeleton2D" parent="RigRoot"]',
    ]

    parent_bone_paths = {parent for _, parent, _ in BONES if parent}
    for name, parent, _ in BONES:
        full_path = f"{parent}/{name}" if parent else name
        lx, ly = bone_local[full_path]
        node_parent = f"RigRoot/Skeleton2D/{parent}" if parent else "RigRoot/Skeleton2D"
        extra = ""
        if full_path not in parent_bone_paths:
            # 末端骨骼显式关闭自动计算长度与角度，彻底消除 Godot 的 No Bone2D children 警告
            extra = "\nauto_calculate_length_and_angle = false\nlength = 60.0\nbone_angle = 0.0"
        nodes.append(
            f'[node name="{name}" type="Bone2D" parent="{node_parent}"]\n'
            f'position = Vector2({lx}, {ly})\n'
            f'rest = Transform2D(1, 0, 0, 1, {lx}, {ly}){extra}'
        )

    # 挂载部件：带柔体风效的部件使用细分 Polygon2D 网格（真正丝滑弯曲），其余用 Sprite2D
    # 默认展示握拳手（攥紧匕首刀柄），张开手作为备用节点随时可由 player.gd 切换！
    for pname, (bone_path, z_idx, wind) in PART_RULES.items():
        if pname not in layer_by_name:
            continue
        info = layer_by_name[pname]
        fname = info["file"]
        cx, cy = info["center_offset"]
        w, h = info["size"]
        bx, by = bone_world[bone_path]
        rx, ry = round(cx - bx, 2), round(cy - by, 2)
        node_name = pname
        if wind and pname in mat_id_map:
            nx, ny = wind["grid"]
            poly_str, uv_str, tris_str = build_polygon2d_grid(w, h, nx, ny)
            nodes.append(
                f'[node name="{node_name}" type="Polygon2D" parent="RigRoot/Skeleton2D/{bone_path}"]\n'
                f'z_index = {z_idx}\n'
                f'z_as_relative = false\n'
                f'material = SubResource("{mat_id_map[pname]}")\n'
                f'position = Vector2({rx}, {ry})\n'
                f'texture = ExtResource("{ext_id_map[pname]}")\n'
                f'polygon = {poly_str}\n'
                f'uv = {uv_str}\n'
                f'polygons = {tris_str}'
            )
        else:
            vis_line = "visible = false\n" if pname in ("手1", "手2", "眨眼1", "眨眼2", "闭眼脸1") else ""
            nodes.append(
                f'[node name="{node_name}" type="Sprite2D" parent="RigRoot/Skeleton2D/{bone_path}"]\n'
                f'{vis_line}'
                f'z_index = {z_idx}\n'
                f'z_as_relative = false\n'
                f'position = Vector2({rx}, {ry})\n'
                f'texture = ExtResource("{ext_id_map[pname]}")'
            )

    # 近手主武器挂载点：默认随近臂位于握拳1(21)内侧(z=20)；蓄力/出招时由 player.gd 随整条近臂动态提升至 z=32！
    nodes.append(
        '[node name="DaggerMount" type="Node2D" parent="RigRoot/Skeleton2D/Hip/Torso/Arm1Upper/Arm1Lower/Hand1"]\n'
        'z_index = 20\n'
        'z_as_relative = false\n'
        'position = Vector2(-6, 46)'
    )
    # 远手副匕首挂载点：置于握拳2(z=7)卷曲四指内侧(z=6)，避免浮在手掌表面！
    nodes.append(
        '[node name="DaggerMount2" type="Node2D" parent="RigRoot/Skeleton2D/Hip/Torso/Arm2Upper/Arm2Lower/Hand2"]\n'
        'z_index = 6\n'
        'z_as_relative = false\n'
        'position = Vector2(24, 38)'
    )

    # 转身中割正面全身图节点（等比缩放 0.925 对齐侧身身高与脚底线，绝不做任何细长拉伸变形！）
    if front_tex_id and "正面" in layer_by_name:
        finfo = layer_by_name["正面"]
        fcx, fcy = finfo["center_offset"]
        fh = finfo["size"][1]
        # 侧身鞋底约在 y=+36，正面图底边在 fcy + fh/2；以脚底为基准等比缩放到 0.925，对齐眼线与帽顶高度！
        front_scale = 0.925
        foot_y = 36.0
        aligned_cy = round(foot_y - (fh * 0.5) * front_scale, 1)
        nodes.append(
            '[node name="TurnFrontSprite" type="Sprite2D" parent="RigRoot"]\n'
            'visible = false\n'
            'z_index = 20\n'
            'z_as_relative = false\n'
            f'position = Vector2({round(fcx + 18.0, 1)}, {aligned_cy})\n'
            f'scale = Vector2({front_scale}, {front_scale})\n'
            f'texture = ExtResource("{front_tex_id}")'
        )

    nodes.append(
        '[node name="AnimationPlayer" type="AnimationPlayer" parent="."]\n'
        'libraries = {\n&"": SubResource("AnimationLibrary_main")\n}\n'
        'autoplay = "idle"'
    )

    total_steps = len(ext_resources) + len(sub_resources) + 1
    content = (
        f'[gd_scene load_steps={total_steps} format=3 uid="uid://c6eee6rpdfrn3"]\n\n'
        + "\n".join(ext_resources) + "\n\n"
        + "\n\n".join(sub_resources) + "\n\n"
        + "\n\n".join(nodes) + "\n"
    )
    with open(output, "x", encoding="utf-8") as f:
        f.write(content)
    print(f"Generated {output} with {len(ext_id_map)} parts bound to {len(BONES)} calibrated bones!")


if __name__ == "__main__":
    from kra_review import prepare
    prepare()
