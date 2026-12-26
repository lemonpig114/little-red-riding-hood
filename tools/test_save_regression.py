"""Repeatable cross-process mainline save regression test runner.

Runs 5 separate Godot 4.4.1 child processes against an isolated temporary save root
so player saves in user://saves and standalone valley saves (user://whiteflowers_v1.json)
are NEVER touched.

Usage:
    py tools/test_save_regression.py
"""
from __future__ import annotations

import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
GODOT_PROJECT = ROOT / "godot_project"
GODOT_PATH_FILE = ROOT / "godot_path.txt"
ISO_ROOT = ROOT / "exports" / "title" / "save_regression_iso"
LOG_OUT = ROOT / "exports" / "title" / "save_regression.log"


def find_console_godot() -> Path:
    gui = Path(GODOT_PATH_FILE.read_text(encoding="utf-8-sig").strip().strip('"'))
    console = gui.with_name(gui.stem + "_console.exe")
    return console if console.exists() else gui


def main() -> int:
    godot = find_console_godot()
    if ISO_ROOT.exists():
        shutil.rmtree(ISO_ROOT)
    ISO_ROOT.mkdir(parents=True, exist_ok=True)
    LOG_OUT.parent.mkdir(parents=True, exist_ok=True)

    full_log: list[str] = []
    all_ok = True
    for phase in range(1, 6):
        cmd = [
            str(godot),
            "--headless",
            "--audio-driver", "Dummy",
            "--path", str(GODOT_PROJECT),
            "--script", "res://tests/save_regression_runner.gd",
            "--",
            f"--save-root={ISO_ROOT.as_posix()}",
            f"--phase={phase}",
        ]
        print(f"Running cross-process Phase {phase}...")
        res = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=90)
        header = f"\n--- PROCESS PHASE {phase} (exit={res.returncode}) ---\n"
        full_log.append(header + res.stdout + ("\nSTDERR:\n" + res.stderr if res.stderr.strip() else ""))
        for line in res.stdout.splitlines():
            if line.startswith(("PASS:", "FAIL:", "===")):
                print(" ", line)
        if res.returncode != 0 or f"PHASE {phase} ALL PASSED" not in res.stdout:
            all_ok = False
            print(f"PHASE {phase} FAILED! stderr:\n{res.stderr}")
            break

    LOG_OUT.write_text("\n".join(full_log), encoding="utf-8")
    print(f"\nFull log written to {LOG_OUT}")
    if all_ok:
        print("ALL 5 CROSS-PROCESS SAVE REGRESSION PHASES PASSED!")
        return 0
    return 1


if __name__ == "__main__":
    sys.exit(main())
