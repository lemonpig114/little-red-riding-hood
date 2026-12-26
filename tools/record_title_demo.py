"""Capture live-audio Vulkan deliverable videos, dual-resolution borderless Load UI screenshots,
and real-time AFTER transition profiling for Little Red.

Outputs (exports/title/):
  - empty_table.png              (1920x1080 real Vulkan live screenshot, no saves)
  - with_basket.png              (1920x1080 real Vulkan live screenshot, with basket & Continue)
  - load_single_720.png          (1280x720 borderless "读取旅程", 1 valid + 2 empty slots)
  - load_single_1080.png         (1920x1080 borderless "读取旅程", 1 valid + 2 empty slots)
  - load_full3_720.png           (1280x720 borderless "读取旅程", 3 full long-name slots + basket)
  - load_full3_1080.png          (1920x1080 borderless "读取旅程", 3 full long-name slots + basket)
  - load_states_1080.png         (1920x1080 recoverable backup / corrupt / unsupported version states)
  - pause_untouched_720.png      (1280x720 PauseMenu untouched check)
  - demo_load_preview.mp4        (1280x720 30fps + audio: borderless Load UI transitions & basket preview)
  - demo_new_journey.mp4         (1280x720 30fps + audio: quiet theme -> New Journey -> E canopy wind -> 0.3s birds -> 1.5s reveal)
  - demo_continue_journey.mp4    (1280x720 30fps + audio: borderless Load manual confirm -> canopy wind -> 0.3s birds -> 1.5s reveal)
  - demo_long_load_3s_climax.mp4 (1280x720 30fps + audio: climax theme + 3.0s simulated load -> persistent theme & non-looping wind -> reveal)
"""
from __future__ import annotations

import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
GODOT_PROJECT = ROOT / "godot_project"
GODOT_PATH_FILE = ROOT / "godot_path.txt"
OUT_DIR = ROOT / "exports" / "title"


def find_console_godot() -> Path:
    gui = Path(GODOT_PATH_FILE.read_text(encoding="utf-8-sig").strip().strip('"'))
    console = gui.with_name(gui.stem + "_console.exe")
    return console if console.exists() else gui


def record_mode(godot: Path, mode: str, out_name: str, extra_args: list[str] | None = None) -> None:
    iso = OUT_DIR / f"_iso_demo_{mode}"
    if iso.exists():
        shutil.rmtree(iso)
    iso.mkdir(parents=True, exist_ok=True)

    avi = OUT_DIR / f"_raw_{mode}.avi"
    wav = OUT_DIR / f"_raw_{mode}.wav"
    mp4 = OUT_DIR / out_name
    for p in (avi, wav, mp4):
        if p.exists():
            p.unlink()

    cmd = [
        str(godot),
        "--windowed",
        "--resolution", "1280x720",
        "--write-movie", str(avi),
        "--fixed-fps", "30",
        "--path", str(GODOT_PROJECT),
        "--script", "res://tests/title_demo_record.gd",
        "--",
        f"--mode={mode}",
        f"--save-root={iso.as_posix()}",
    ]
    if extra_args:
        cmd.extend(extra_args)

    print(f"Recording live Vulkan + audio demo ({mode} -> {out_name})...")
    res = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=360)
    print(res.stdout)
    if res.returncode != 0:
        print("STDERR:", res.stderr)
        raise RuntimeError(f"Godot demo recording failed for mode={mode}")

    if not avi.exists():
        raise FileNotFoundError(f"Expected MovieWriter AVI missing: {avi}")

    ff_cmd = ["ffmpeg", "-y", "-hide_banner", "-loglevel", "error", "-i", str(avi)]
    if wav.exists():
        ff_cmd += ["-i", str(wav), "-map", "0:v:0", "-map", "1:a:0"]
    ff_cmd += [
        "-c:v", "libx264", "-preset", "medium", "-crf", "17", "-pix_fmt", "yuv420p",
        "-c:a", "aac", "-b:a", "192k", "-ar", "44100",
        "-movflags", "+faststart",
        str(mp4),
    ]
    subprocess.run(ff_cmd, check=True)
    print(f"Encoded {mp4} ({mp4.stat().st_size} bytes)")
    avi.unlink(missing_ok=True)
    wav.unlink(missing_ok=True)
    shutil.rmtree(iso, ignore_errors=True)


def main() -> int:
    godot = find_console_godot()
    OUT_DIR.mkdir(parents=True, exist_ok=True)

    # 1. Refresh 1920x1080 main title stills
    print("Capturing 1920x1080 main title stills...")
    subprocess.run(
        [
            str(godot),
            "--audio-driver", "Dummy",
            "--windowed", "--resolution", "1920x1080",
            "--path", str(GODOT_PROJECT),
            "--script", "res://tests/title_visual_verify.gd",
        ],
        check=True,
        timeout=90,
    )
    shutil.copy2(OUT_DIR / "verify" / "01_empty_table.png", OUT_DIR / "empty_table.png")
    shutil.copy2(OUT_DIR / "verify" / "03_with_basket.png", OUT_DIR / "with_basket.png")

    # 2. Capture 1920x1080 & 1280x720 borderless Load UI screenshots + AFTER real-time Vulkan profile
    print("Capturing 1080p & 720p borderless Load UI screenshots + AFTER profile...")
    subprocess.run(
        [
            str(godot),
            "--audio-driver", "Dummy",
            "--windowed", "--resolution", "1920x1080",
            "--path", str(GODOT_PROJECT),
            "--script", "res://tests/title_load_and_profile_verify.gd",
            "--", "--tag=1080",
        ],
        check=True,
        timeout=90,
    )
    prof_res = subprocess.run(
        [
            str(godot),
            "--audio-driver", "Dummy",
            "--windowed", "--resolution", "1280x720",
            "--path", str(GODOT_PROJECT),
            "--script", "res://tests/title_load_and_profile_verify.gd",
            "--", "--tag=720", "--profile-transition",
        ],
        capture_output=True, text=True, encoding="utf-8", errors="replace",
        check=True,
        timeout=120,
    )
    print(prof_res.stdout)
    (OUT_DIR / "transition_profile_after.log").write_text(prof_res.stdout, encoding="utf-8")

    for name in [
        "load_single_720.png", "load_single_1080.png",
        "load_full3_720.png", "load_full3_1080.png",
        "load_states_1080.png", "pause_untouched_720.png",
    ]:
        src = OUT_DIR / "verify" / name
        if src.exists():
            shutil.copy2(src, OUT_DIR / name)

    # 3. Record all 4 live-audio Vulkan videos!
    record_mode(godot, "load_preview", "demo_load_preview.mp4")
    record_mode(godot, "new", "demo_new_journey.mp4")
    record_mode(godot, "continue", "demo_continue_journey.mp4")
    record_mode(
        godot,
        "long_load_climax",
        "demo_long_load_3s_climax.mp4",
        extra_args=["--simulate-load-delay=3.0", "--seek-theme=104.0"],
    )

    print("ALL DELIVERABLE SCREENSHOTS, PROFILE, AND 4 LIVE-AUDIO VIDEOS RECORDED!")
    return 0


if __name__ == "__main__":
    sys.exit(main())
