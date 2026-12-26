"""Record a 1280x720 60fps Forward+ Vulkan + live engine audio MP4 demo of the 3-beat death cinematic.

Output:
  exports/valley/death_audio/Death_Cinematic_Demo.mp4
"""
from __future__ import annotations

import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
GODOT_PROJECT = ROOT / "godot_project"
GODOT_PATH_FILE = ROOT / "godot_path.txt"
OUT_DIR = ROOT / "exports" / "valley" / "death_audio"


def find_console_godot() -> Path:
    gui = Path(GODOT_PATH_FILE.read_text(encoding="utf-8-sig").strip().strip('"'))
    console = gui.with_name(gui.stem + "_console.exe")
    return console if console.exists() else gui


def main() -> int:
    godot = find_console_godot()
    OUT_DIR.mkdir(parents=True, exist_ok=True)

    iso = OUT_DIR / "_iso_record"
    if iso.exists():
        shutil.rmtree(iso)
    iso.mkdir(parents=True, exist_ok=True)

    avi = OUT_DIR / "_raw_death_demo.avi"
    wav = OUT_DIR / "_raw_death_demo.wav"
    mp4 = OUT_DIR / "Death_Cinematic_Demo.mp4"
    for p in (avi, wav, mp4):
        if p.exists():
            p.unlink()

    cmd = [
        str(godot),
        "--windowed",
        "--resolution", "1280x720",
        "--write-movie", str(avi),
        "--fixed-fps", "60",
        "--path", str(GODOT_PROJECT),
        "--script", "res://valley/death_demo_record.gd",
        "--",
        f"--save-root={iso.as_posix()}",
    ]
    print("Recording 1280x720 60fps Forward+ Vulkan + live audio death demo...")
    res = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=360)
    print(res.stdout)
    if res.returncode != 0:
        print("STDERR:", res.stderr)
        raise RuntimeError("Godot death demo recording failed")

    if not avi.exists():
        raise FileNotFoundError(f"Expected MovieWriter AVI missing: {avi}")

    ff_cmd = ["ffmpeg", "-y", "-hide_banner", "-loglevel", "error", "-i", str(avi)]
    if wav.exists():
        ff_cmd += ["-i", str(wav), "-map", "0:v:0", "-map", "1:a:0"]
    ff_cmd += [
        "-c:v", "libx264", "-preset", "medium", "-crf", "16", "-pix_fmt", "yuv420p",
        "-c:a", "aac", "-b:a", "192k", "-ar", "44100",
        "-movflags", "+faststart",
        str(mp4),
    ]
    subprocess.run(ff_cmd, check=True)
    print(f"Encoded {mp4} ({mp4.stat().st_size} bytes)")
    avi.unlink(missing_ok=True)
    wav.unlink(missing_ok=True)
    shutil.rmtree(iso, ignore_errors=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
