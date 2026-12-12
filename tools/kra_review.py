"""Create an isolated, reviewable candidate. No automatic apply or deletion."""
from datetime import datetime
import hashlib
import json
from pathlib import Path
import subprocess
import tempfile

from build_godot_rig import build_scene, PART_RULES

ROOT = Path(__file__).resolve().parent.parent
LIVE = ROOT / "godot_project"
ART = Path("assets/character/red_riding_hood")
SCENE = Path("scenes/player.tscn")


def digest(path):
    if not path.is_file():
        return None
    with path.open("rb") as f:
        sha = hashlib.sha256()
        for data in iter(lambda: f.read(1024 * 1024), b""):
            sha.update(data)
        return sha.hexdigest()


def revision():
    try:
        return subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT,
                                       stderr=subprocess.DEVNULL, text=True).strip()
    except (OSError, subprocess.CalledProcessError):
        return None


def prepare(export_layers=None):
    source = ROOT / "小红帽.kra" if export_layers else LIVE / ART / "layers_meta.json"
    source_hash = digest(source)
    if not source_hash:
        raise FileNotFoundError(source)
    base = ROOT / "exports"
    base.mkdir(exist_ok=True)
    if base.resolve() != base:
        raise RuntimeError("exports 目录不能重定向至其他位置。")
    mode = "KRA" if export_layers else "RIG"
    folder = Path(tempfile.mkdtemp(prefix=datetime.now().strftime(mode + "_%Y%m%d_%H%M%S_"), dir=base))
    print("待审目录（以最后生成的 REVIEW.md 为完成标记）", folder, flush=True)
    candidate = folder / "godot_project"
    if export_layers:
        export_layers(candidate / ART)
        meta = candidate / ART / "layers_meta.json"
    else:
        meta = source
    data = json.loads(meta.read_text(encoding="utf-8-sig"))
    names = {layer["name"] for layer in data["layers"]}
    missing = sorted((set(PART_RULES) | {"正面"}) - names)
    (candidate / SCENE).parent.mkdir(parents=True)
    build_scene(meta, candidate / SCENE)
    if digest(source) != source_hash:
        raise RuntimeError("源文件在导出期间已变化，请重新导出。")

    paths = {p.relative_to(candidate) for p in candidate.rglob("*") if p.is_file()}
    if export_layers:
        paths.update(p.relative_to(LIVE) for p in (LIVE / ART).glob("*.png"))
    records = []
    for path in sorted(paths):
        old, new = digest(LIVE / path), digest(candidate / path)
        state = "相同" if old == new else "仅正式版有" if not new else "新增" if not old else "有变化"
        records.append({"path": path.as_posix(), "status": state, "live_sha256": old, "candidate_sha256": new})
    manifest = {"git_head": revision(), "source": source.relative_to(ROOT).as_posix(),
                "source_sha256": source_hash, "mode": mode, "missing_layers": missing,
                "layers": len(data["layers"]), "files": records}
    changed = [f"- {r['status']}  {r['path']}" for r in records if r["status"] != "相同"]
    with (folder / "manifest.json").open("x", encoding="utf-8") as f:
        json.dump(manifest, f, ensure_ascii=False, indent=2)
    summary = "缺少图层 " + "、".join(missing) if missing else "已找到绑定所需图层"
    with (folder / "REVIEW.md").open("x", encoding="utf-8") as f:
        print("# 小红帽候选文件\n", file=f)
        print(f"{mode} · {len(names)} 个图层 · {summary}。正式工程未修改。\n", file=f)
        print("## 与正式工程的差异\n", file=f)
        print("\n".join(changed) or "候选文件和正式文件完全一致。", file=f)
        print("\n## 给 AI 的处理说明\n", file=f)
        print("先读 manifest.json，按项目根目录下 godot_project 对应路径比较。检查当前 SHA-256 和 Git 工作区，"
              "若基线已变，请重新比较。仅正式版有的文件保留。检查图层尺寸、偏移、眨眼、裙摆与绑定；"
              "另用临时副本预览。只处理用户要求的差异，不要整目录覆盖。候选目录不是完整游戏。", file=f)
    print(summary, "；差异项", len(changed))
    print("请把此文件路径交给 AI：", folder / "REVIEW.md")
