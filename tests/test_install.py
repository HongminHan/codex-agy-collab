"""Exercise the public commands in disposable home directories."""

import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]


class InstallTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.home = Path(temp.name)
        self.codex = self.home / "测试 Codex Home"
        self.dest = self.codex / "skills" / "agy"
        self.env = dict(os.environ, HOME=str(self.home), USERPROFILE=str(self.home),
                        CODEX_HOME=str(self.codex), PYTHONUTF8="1", PATH="")

    def install(self, *args, success=True, root=ROOT):
        result = subprocess.run(
            [sys.executable, "-B", str(root / "install.py"), *args],
            cwd=self.home, env=self.env, capture_output=True, encoding="utf-8",
        )
        self.assertEqual(result.returncode, 0 if success else 1, result)

    def test_only_agy_is_installed_and_can_be_removed(self):
        other = self.codex / "skills" / "existing" / "SKILL.md"
        other.parent.mkdir(parents=True)
        other.write_bytes(b"untouched")
        config = self.codex / "config.toml"
        config.write_bytes(b"# existing")
        self.install()
        self.install()
        files = {p.relative_to(self.dest).as_posix() for p in self.dest.rglob("*") if p.is_file()}
        self.assertEqual(files, {"SKILL.md", "agents/openai.yaml", "scripts/consult.py", "LICENSE"})
        for mode in ("ask", "review"):
            result = subprocess.run(
                [sys.executable, "-B", str(self.dest / "scripts/consult.py"), mode, "--dry-run"],
                cwd=self.home, env=self.env, input="测试问题", capture_output=True,
                encoding="utf-8", check=True,
            )
            self.assertIn("测试问题", result.stdout)
        self.install("--uninstall")
        self.install("--uninstall")
        self.assertEqual(list(self.dest.parent.iterdir()), [other.parent])
        self.assertEqual(other.read_bytes(), b"untouched")
        self.assertEqual(config.read_bytes(), b"# existing")
        self.assertFalse((self.home / ".codex").exists())

    def test_default_location(self):
        self.env.pop("CODEX_HOME")
        self.install()
        self.assertTrue((self.home / ".codex/skills/agy/SKILL.md").is_file())

    def test_different_or_modified_install_is_preserved(self):
        self.install()
        for name in ("notes.txt", "SKILL.md"):
            path = self.dest / name
            path.write_bytes(b"local edits")
            self.install(success=False)
            self.install("--uninstall", success=False)
            self.assertEqual(path.read_bytes(), b"local edits")
            self.assertTrue((self.dest / "scripts/consult.py").exists())
            path.unlink()

    def test_symlink_is_not_followed(self):
        self.dest.parent.mkdir(parents=True)
        outside = self.home / "other"
        outside.mkdir()
        try:
            self.dest.symlink_to(outside, target_is_directory=True)
        except OSError as exc:
            self.skipTest(str(exc))
        self.install(success=False)
        self.install("--uninstall", success=False)
        self.assertTrue(self.dest.is_symlink())
        self.assertEqual(list(outside.iterdir()), [])

    def test_repository_cannot_uninstall_itself(self):
        self.install()
        for name in ("install.py", "LICENSE"):
            shutil.copyfile(ROOT / name, self.codex / name)
        self.install("--uninstall", root=self.codex, success=False)
        self.assertTrue((self.dest / "SKILL.md").is_file())
