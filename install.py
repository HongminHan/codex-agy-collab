#!/usr/bin/env python3
"""Install only the agy skill, offline. Never replace a different installation."""

import argparse
import os
from pathlib import Path
import tempfile


ROOT = Path(__file__).resolve().parent
SOURCE = ROOT / "skills" / "agy"
FILES = {
    "SKILL.md": SOURCE / "SKILL.md",
    "agents/openai.yaml": SOURCE / "agents/openai.yaml",
    "scripts/consult.py": SOURCE / "scripts/consult.py",
    "LICENSE": ROOT / "LICENSE",
}


def matches(target):
    """Require an exact copy before declaring success or removing any file."""
    if target.is_symlink() or not target.is_dir():
        return False
    expected = set(FILES) | {"agents", "scripts"}
    for item in target.rglob("*"):
        if item.is_symlink() or item.relative_to(target).as_posix() not in expected:
            return False
    return all(
        (target / name).is_file() and (target / name).read_bytes() == source.read_bytes()
        for name, source in FILES.items()
    )


def manage(target, uninstall):
    if target.resolve() == SOURCE:
        raise ValueError("目标指向本仓库的技能源码，请检查 CODEX_HOME。")
    if target.exists() or target.is_symlink():
        if not matches(target):
            raise ValueError(f"{target} 已存在且与本版本不一致。未修改，请先检查并移出备份。")
        if not uninstall:
            return f"已安装相同版本，无需修改：{target}"
        for name in FILES:
            (target / name).unlink()
        (target / "agents").rmdir()
        (target / "scripts").rmdir()
        target.rmdir()
        return f"已卸载 agy：{target}"

    if uninstall:
        return f"未安装 agy：{target}"

    target.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=target.parent) as temp:
        staged = Path(temp) / "agy"
        for name, source in FILES.items():
            path = staged / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(source.read_bytes())
        staged.rename(target)
    return f"已安装 agy：{target}\n在 Codex 中输入 $agy 即可使用。"


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="仅安装 agy 技能，不下载依赖或修改 Codex 配置。")
    parser.add_argument("--uninstall", action="store_true", help="仅移除与本版本完全相同的副本")
    args = parser.parse_args()
    home = Path(os.environ.get("CODEX_HOME") or Path.home() / ".codex").expanduser()
    try:
        print(manage(home / "skills" / "agy", args.uninstall))
    except (OSError, ValueError, RuntimeError) as exc:
        parser.exit(1, f"{exc}\n")
