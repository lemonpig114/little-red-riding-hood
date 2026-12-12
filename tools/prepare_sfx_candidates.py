import json
import os
import re
import shutil
import subprocess

ROOT = r"C:\Users\11257\Documents\godotgame\小红帽"
RAW = os.path.join(ROOT, "sfx_library_raw")
GODOT_OUT = os.path.join(ROOT, "godot_project", "assets", "audio", "candidates")
AUDITION_OUT = os.path.join(ROOT, "sfx_audition_packs")


def raw_path(*parts: str) -> str:
    return os.path.join(RAW, *parts)


def run_ffmpeg_normalize(
    src: str,
    dst: str,
    start: float = None,
    duration: float = None,
    pitch_rate: float = 1.0,
    warm_lp: int = 5800,
    highshelf_db: float = -4.5,
    bass_db: float = 2.0,
    trim_silence: bool = True,
    target_peak_db: float = -1.5,
    max_len: float = None,
    fade_out: float = 0.025,
    is_loop: bool = False,
) -> float:
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    tmp = dst + ".tmp.wav"

    filters = []
    if pitch_rate != 1.0:
        # Clean tape-style pitch/speed shift -> deeper, warmer, zero formant artifacts
        filters.append(f"asetrate=44100*{pitch_rate:.4f},aresample=44100")
    else:
        filters.append("aresample=44100")

    if trim_silence and not is_loop:
        # Remove leading dead silence so combat SFX has 0ms latency
        filters.append("silenceremove=start_periods=1:start_threshold=-44dB:start_silence=0.002")

    if max_len is not None:
        filters.append(f"atrim=0:{max_len:.3f}")

    # Gentle dark-fantasy non-harsh tone shaping
    if bass_db != 0.0:
        filters.append(f"bass=g={bass_db:.1f}:f=135:w=0.8")
    if highshelf_db != 0.0:
        filters.append(f"treble=g={highshelf_db:.1f}:f=3800:w=0.9")
    if warm_lp is not None and warm_lp > 0:
        filters.append(f"lowpass=f={warm_lp}:poles=2")

    # Gentle highpass to remove DC / sub-30Hz rumble
    filters.append("highpass=f=32")

    cmd1 = ["ffmpeg", "-y", "-hide_banner", "-loglevel", "error"]
    if start is not None:
        cmd1 += ["-ss", f"{start:.3f}"]
    cmd1 += ["-i", src]
    if duration is not None:
        cmd1 += ["-t", f"{duration:.3f}"]
    cmd1 += ["-ac", "1" if not is_loop else "2", "-ar", "44100", "-af", ",".join(filters), "-c:a", "pcm_s16le", tmp]
    subprocess.run(cmd1, check=True)

    # Measure actual duration & peak
    r = subprocess.run(["ffmpeg", "-hide_banner", "-i", tmp, "-af", "volumedetect", "-f", "null", "-"], capture_output=True, text=True, encoding="utf-8", errors="ignore")
    dur_m = re.search(r"Duration:\s*(\d+):(\d+):(\d+\.\d+)", r.stderr)
    dur = float(dur_m.group(3)) + int(dur_m.group(2)) * 60 if dur_m else 0.3
    max_m = re.search(r"max_volume:\s*([-\d\.]+)", r.stderr)
    max_v = float(max_m.group(1)) if max_m else -6.0
    gain = max(min(target_peak_db - max_v, 18.0), -18.0)

    post = [f"volume={gain:.2f}dB"]
    if is_loop:
        fo = min(1.5, dur * 0.2)
        post.append(f"afade=t=in:st=0:d={fo:.3f}")
        post.append(f"afade=t=out:st={max(0.0, dur - fo):.3f}:d={fo:.3f}")
    else:
        fo = min(fade_out, dur * 0.35)
        post.append("afade=t=in:st=0:d=0.002")
        if dur > fo + 0.01:
            post.append(f"afade=t=out:st={max(0.0, dur - fo):.3f}:d={fo:.3f}")

    cmd2 = ["ffmpeg", "-y", "-hide_banner", "-loglevel", "error", "-i", tmp, "-af", ",".join(post)]
    if dst.lower().endswith(".ogg"):
        cmd2 += ["-c:a", "libvorbis", "-q:a", "5", dst]
    else:
        cmd2 += ["-c:a", "pcm_s16le", dst]
    subprocess.run(cmd2, check=True)
    if os.path.exists(tmp):
        os.remove(tmp)
    return round(dur, 3)


def mix_two_wavs(wav_a: str, wav_b: str, weight_a: float, weight_b: float, dst: str, target_peak_db: float = -1.5) -> float:
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    tmp = dst + ".mix.wav"
    fc = f"[0:a]volume={weight_a:.2f}[a];[1:a]volume={weight_b:.2f}[b];[a][b]amix=inputs=2:duration=longest:normalize=0,lowpass=f=5600"
    subprocess.run(
        ["ffmpeg", "-y", "-hide_banner", "-loglevel", "error", "-i", wav_a, "-i", wav_b, "-filter_complex", fc, "-ac", "1", "-ar", "44100", "-c:a", "pcm_s16le", tmp],
        check=True,
    )
    dur = run_ffmpeg_normalize(tmp, dst, trim_silence=False, warm_lp=None, highshelf_db=0.0, bass_db=0.0, target_peak_db=target_peak_db, fade_out=0.03)
    if os.path.exists(tmp):
        os.remove(tmp)
    return dur


def main():
    if os.path.exists(GODOT_OUT):
        shutil.rmtree(GODOT_OUT)
    if os.path.exists(AUDITION_OUT):
        shutil.rmtree(AUDITION_OUT)
    os.makedirs(GODOT_OUT, exist_ok=True)
    os.makedirs(AUDITION_OUT, exist_ok=True)

    swish = lambda n: raw_path("oga_swishes_sound_pack", "swishes", f"swish-{n}.wav")
    rpg = lambda *parts: raw_path("oga_rpg_sound_pack", "RPG Sound Pack", *parts)
    melee3 = lambda name: raw_path("oga_3_melee_sounds", "melee sounds", name)
    qimp = lambda name: raw_path("oga_impact", "qubodupImpact", name)
    s20 = lambda name: raw_path("oga_20_sword_sfx", name)
    crack = lambda name: raw_path("oga_35_cracks_hits", "wood_impact", name)
    stone_step = lambda name: raw_path("oga_fantozzi_footsteps", "Fantozzi-footsteps", "flac", name)
    still_blade = raw_path("still_north_medieval", "samples", "axe-norse-sword-blade-on-blade.ogg")
    dungeon_amb = raw_path("oga_dungeon_ambience", "dungeon002_0.ogg")
    wind_amb = raw_path("oga_wind-whoosh-loop", "wind woosh loop.ogg")

    specs = {
        "whoosh": {
            "title": "剑呼啸声",
            "folder_cn": "01_剑呼啸声_Whoosh",
            "items": [
                ("01_swish3_deep", "1. 丝滑低沉剑风 (Swish-3)", swish(3), dict(pitch_rate=0.92, warm_lp=5200, highshelf_db=-3.0, bass_db=3.0)),
                ("02_swish2_fast", "2. 干脆利落剑风 (Swish-2)", swish(2), dict(pitch_rate=0.90, warm_lp=5200, highshelf_db=-3.0, bass_db=2.5)),
                ("03_swish7_broad", "3. 宽厚双手剑风 (Swish-7)", swish(7), dict(pitch_rate=0.94, warm_lp=5400, highshelf_db=-3.0, bass_db=3.0)),
                ("04_swish8_clean", "4. 平衡冷冽挥剑 (Swish-8)", swish(8), dict(pitch_rate=0.92, warm_lp=5400, highshelf_db=-3.0, bass_db=2.5)),
                ("05_swish9_long", "5. 大弧沉重扫风 (Swish-9)", swish(9), dict(pitch_rate=0.90, warm_lp=5200, highshelf_db=-3.5, bass_db=3.0)),
                ("06_rpg_swing2", "6. 沉稳重刃空挥 (RPG-Swing2)", rpg("battle", "swing2.wav"), dict(pitch_rate=0.95, warm_lp=5200, highshelf_db=-3.0, bass_db=3.0)),
                ("07_rpg_swing1", "7. 压迫感双手挥砍 (RPG-Swing1)", rpg("battle", "swing.wav"), dict(pitch_rate=0.94, warm_lp=5000, highshelf_db=-3.0, bass_db=3.0)),
                ("08_remaxim_dark", "8. 极低暗黑重斩风 (Remaxim)", melee3("sword sound.wav"), dict(pitch_rate=0.96, warm_lp=4800, highshelf_db=-2.0, bass_db=2.5, max_len=0.34, fade_out=0.05)),
                ("09_swish7_heavy", "9. 深沉巨剑重呼啸 (Swish7降调)", swish(7), dict(pitch_rate=0.78, warm_lp=4600, highshelf_db=-4.0, bass_db=4.0)),
            ],
        },
        "hit": {
            "title": "剑命中声",
            "folder_cn": "02_剑命中声_Hit",
            "items": [
                ("01_meat02_deep", "1. 沉重血肉斩击 (Qubodup-Meat2)", qimp("qubodupImpactMeat02.flac"), dict(pitch_rate=0.94, warm_lp=5200, highshelf_db=-4.0, bass_db=3.0, max_len=0.36)),
                ("02_meat01_crisp", "2. 凌厉血肉切入 (Qubodup-Meat1)", qimp("qubodupImpactMeat01.flac"), dict(pitch_rate=0.90, warm_lp=5000, highshelf_db=-5.5, bass_db=3.0, max_len=0.36)),
                ("03_melee_heavy", "3. 极低沉重锤命中 (Remaxim-Melee)", melee3("melee sound.wav"), dict(pitch_rate=0.96, warm_lp=4800, highshelf_db=-2.5, bass_db=3.0, max_len=0.38)),
                ("04_animal_rend", "4. 暗黑深沉撕裂斩 (Remaxim-Rend)", melee3("animal melee sound.wav"), dict(pitch_rate=0.98, warm_lp=4800, highshelf_db=-2.5, bass_db=2.5, max_len=0.40)),
                ("05_wood_thwack", "5. 沉实躯干/木桩重击 (ImpactWood)", qimp("qubodupImpactWood.flac"), dict(pitch_rate=0.92, warm_lp=5000, highshelf_db=-4.0, bass_db=3.5, max_len=0.34)),
                ("06_crack10_bone", "6. 低沉脆裂斩断 (Crack10)", crack("crack10.mp3.flac"), dict(pitch_rate=0.95, warm_lp=4800, highshelf_db=-4.0, bass_db=3.5, max_len=0.34, fade_out=0.06)),
                ("07_sword5_steel", "7. 暖化暗钢切肉 (StarSword5)", s20(os.path.join("sword - StarNinjas", "sword.5.ogg")), dict(pitch_rate=0.80, warm_lp=4500, highshelf_db=-7.5, bass_db=3.5, max_len=0.38, fade_out=0.06)),
                ("08_meat_blood_mix", "8. 污血爆溅深斩 (Meat2+湿血层)", "__MIX_MEAT_SLIME__", {}),
            ],
        },
        "parry": {
            "title": "弹刀声",
            "folder_cn": "03_弹刀声_Parry",
            "items": [
                ("01_still_parry1", "1. 真钢沉稳弹刀A (StillNorth#1)", still_blade, dict(start=0.00, duration=0.36, pitch_rate=0.88, warm_lp=5200, highshelf_db=-6.5, bass_db=2.5, fade_out=0.05)),
                ("02_still_parry3", "2. 真钢清脆弹刀B (StillNorth#3)", still_blade, dict(start=1.35, duration=0.44, pitch_rate=0.88, warm_lp=5200, highshelf_db=-6.5, bass_db=2.5, fade_out=0.06)),
                ("03_still_parry5", "3. 真钢厚重拼刀C (StillNorth#5)", still_blade, dict(start=2.79, duration=0.46, pitch_rate=0.86, warm_lp=5000, highshelf_db=-6.5, bass_db=3.0, fade_out=0.06)),
                ("04_still_deep", "4. 超低沉重刃弹反 (StillNorth深沉)", still_blade, dict(start=2.79, duration=0.48, pitch_rate=0.74, warm_lp=4400, highshelf_db=-7.5, bass_db=4.0, fade_out=0.07)),
                ("05_impact_metal", "5. 低沉铁刃硬碰 (Qubodup-Metal)", qimp("qubodupImpactMetal.flac"), dict(pitch_rate=0.88, warm_lp=4800, highshelf_db=-5.0, bass_db=3.0, max_len=0.42)),
                ("06_star_clash1", "6. 暗黑双剑格挡1 (StarClash1暖化)", s20("sword_clash.1.ogg"), dict(pitch_rate=0.84, warm_lp=4600, highshelf_db=-7.5, bass_db=3.5, max_len=0.52, fade_out=0.08)),
                ("07_star_clash8", "7. 沉厚钢刃交锋8 (StarClash8暖化)", s20("sword_clash.8.ogg"), dict(pitch_rate=0.80, warm_lp=4400, highshelf_db=-8.5, bass_db=3.5, max_len=0.52, fade_out=0.08)),
                ("08_metal_ring", "8. 空灵冷铁弹鸣 (RPG-MetalRing)", rpg("inventory", "metal-ringing.wav"), dict(pitch_rate=0.78, warm_lp=4600, highshelf_db=-7.5, bass_db=2.5, max_len=0.48, fade_out=0.07)),
            ],
        },
        "footstep": {
            "title": "脚步与落地",
            "folder_cn": "04_脚步与落地_Footstep",
            "items": [
                ("01_stone_l1", "1. 沉稳石砖脚步A (Fantozzi-L1)", stone_step("Fantozzi-StoneL1.flac"), dict(pitch_rate=0.86, warm_lp=4200, highshelf_db=-6.0, bass_db=3.5, max_len=0.22)),
                ("02_stone_r2", "2. 低沉石板靴步B (Fantozzi-R2)", stone_step("Fantozzi-StoneR2.flac"), dict(pitch_rate=0.84, warm_lp=4200, highshelf_db=-6.0, bass_db=3.5, max_len=0.22)),
                ("03_stone_r1", "3. 扎实石地迈步C (Fantozzi-R1)", stone_step("Fantozzi-StoneR1.flac"), dict(pitch_rate=0.86, warm_lp=4200, highshelf_db=-6.0, bass_db=3.5, max_len=0.22)),
                ("04_stone_l2", "4. 轻沉石板快步D (Fantozzi-L2)", stone_step("Fantozzi-StoneL2.flac"), dict(pitch_rate=0.88, warm_lp=4200, highshelf_db=-6.0, bass_db=3.0, max_len=0.22)),
                ("05_impact_stone", "5. 厚重石砖闷响 (ImpactStone)", qimp("qubodupImpactStone.flac"), dict(pitch_rate=0.90, warm_lp=3800, highshelf_db=-5.0, bass_db=4.0, max_len=0.28)),
            ],
        },
        "dash": {
            "title": "冲刺与披风",
            "folder_cn": "05_冲刺与披风_Dash",
            "items": [
                ("01_cloth_heavy", "1. 沉厚红披风拂动 (ClothHeavy)", rpg("inventory", "cloth-heavy.wav"), dict(pitch_rate=0.88, warm_lp=4400, highshelf_db=-4.5, bass_db=3.0, max_len=0.28)),
                ("02_cloth_light", "2. 轻盈布料疾风 (Cloth)", rpg("inventory", "cloth.wav"), dict(pitch_rate=0.86, warm_lp=4400, highshelf_db=-5.0, bass_db=2.5, max_len=0.26)),
                ("03_swish6_air", "3. 低沉破风疾冲 (Swish-6)", swish(6), dict(pitch_rate=0.84, warm_lp=4600, highshelf_db=-3.5, bass_db=3.5)),
                ("04_swish1_deep", "4. 深沉暗影气浪 (Swish-1降调)", swish(1), dict(pitch_rate=0.76, warm_lp=4200, highshelf_db=-4.0, bass_db=4.0)),
                ("05_cloth_dash_mix", "5. 披风+低风混音 (Cloth+Swish6)", "__MIX_CLOTH_SWISH__", {}),
            ],
        },
        "ambience": {
            "title": "墓室暗夜底噪",
            "folder_cn": "06_墓室暗夜底噪_Ambience",
            "items": [
                ("01_dungeon_crypt", "1. 哥特墓室低频回响 (Dungeon)", dungeon_amb, dict(start=10.0, duration=20.0, pitch_rate=0.95, warm_lp=3200, highshelf_db=-5.0, bass_db=2.0, trim_silence=False, target_peak_db=-6.0, is_loop=True)),
                ("02_crypt_wind", "2. 极低暗夜冷风 (WindLoop)", wind_amb, dict(pitch_rate=0.85, warm_lp=2800, highshelf_db=-4.0, bass_db=2.5, trim_silence=False, target_peak_db=-6.0, is_loop=True)),
            ],
        },
    }

    manifest = {"categories": []}

    # Helper temp wavs for custom mixes
    tmp_dir = os.path.join(GODOT_OUT, "_tmp")
    os.makedirs(tmp_dir, exist_ok=True)
    slime_tmp = os.path.join(tmp_dir, "slime5_warm.wav")
    run_ffmpeg_normalize(rpg("NPC", "slime", "slime5.wav"), slime_tmp, pitch_rate=0.84, warm_lp=4200, highshelf_db=-5.0, bass_db=2.0, max_len=0.28)
    meat_tmp = os.path.join(tmp_dir, "meat2_warm.wav")
    run_ffmpeg_normalize(qimp("qubodupImpactMeat02.flac"), meat_tmp, pitch_rate=0.94, warm_lp=5000, highshelf_db=-4.0, bass_db=3.5, max_len=0.36)
    cloth_tmp = os.path.join(tmp_dir, "cloth_h.wav")
    run_ffmpeg_normalize(rpg("inventory", "cloth-heavy.wav"), cloth_tmp, pitch_rate=0.88, warm_lp=4400, highshelf_db=-4.5, bass_db=3.0, max_len=0.26)
    swish6_tmp = os.path.join(tmp_dir, "swish6.wav")
    run_ffmpeg_normalize(swish(6), swish6_tmp, pitch_rate=0.84, warm_lp=4400, highshelf_db=-3.5, bass_db=3.5)

    for cat_id, cat_info in specs.items():
        cat_dir = os.path.join(GODOT_OUT, cat_id)
        aud_dir = os.path.join(AUDITION_OUT, cat_info["folder_cn"])
        os.makedirs(cat_dir, exist_ok=True)
        os.makedirs(aud_dir, exist_ok=True)

        cat_entry = {"id": cat_id, "title": cat_info["title"], "items": []}
        ext = ".ogg" if cat_id == "ambience" else ".wav"
        for item_id, label, src, opts in cat_info["items"]:
            dst_godot = os.path.join(cat_dir, f"{item_id}{ext}")
            safe_cn = re.sub(r'[\\/:*?"<>|() ]+', "_", label).strip("_")
            dst_aud = os.path.join(aud_dir, f"{safe_cn}{ext}")

            if src == "__MIX_MEAT_SLIME__":
                dur = mix_two_wavs(meat_tmp, slime_tmp, 1.0, 0.42, dst_godot)
            elif src == "__MIX_CLOTH_SWISH__":
                dur = mix_two_wavs(cloth_tmp, swish6_tmp, 0.85, 0.72, dst_godot)
            else:
                if not os.path.exists(src):
                    print(f"[MISSING] {src}")
                    continue
                dur = run_ffmpeg_normalize(src, dst_godot, **opts)

            shutil.copy2(dst_godot, dst_aud)
            res_path = f"res://assets/audio/candidates/{cat_id}/{item_id}{ext}"
            cat_entry["items"].append({
                "id": item_id,
                "label": label,
                "res_path": res_path,
                "duration": dur,
            })
            print(f"[{cat_id:<8}] {item_id:<20} {dur:>5.2f}s -> {label}")
        manifest["categories"].append(cat_entry)

    shutil.rmtree(tmp_dir, ignore_errors=True)
    manifest_path = os.path.join(GODOT_OUT, "manifest.json")
    with open(manifest_path, "w", encoding="utf-8") as f:
        json.dump(manifest, f, ensure_ascii=False, indent=2)
    print(f"\nManifest written: {manifest_path}")


if __name__ == "__main__":
    main()
