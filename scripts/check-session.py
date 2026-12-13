"""Exercise the real just recipes with synthetic patches and Git history."""

from __future__ import annotations

from pathlib import Path
import os
import re
import shutil
import subprocess
import sys
import tempfile
import unittest


SOURCE = Path(sys.argv.pop(1)).resolve() if len(sys.argv) > 1 else Path.cwd()
FIRST = "9f00000000000001"
SECOND = "2e00000000000002"


class SessionChecks(unittest.TestCase):
    def setUp(self) -> None:
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        root = Path(temporary.name)
        self.source = root / "source"
        self.source.mkdir()
        self.state = root / "state"
        self.env = {
            **os.environ,
            "GIT_NO_REPLACE_OBJECTS": "1",
            "TALLY_DEMO_STATE": str(self.state),
            "TALLY_FAILURES": "",
            "SPOCK": str(root / "missing-spock"),
            "TMPDIR": str(root),
        }
        for name in (".gitattributes", "justfile", "run"):
            if (SOURCE / name).is_file():
                shutil.copy2(SOURCE / name, self.source / name)
        shutil.copytree(SOURCE / "scripts", self.source / "scripts")
        (self.source / "PRESENTER.md").write_text("The answer lives here.\n")
        self.payload = self.source / "counter.txt"
        self.payload.write_text("0\n")
        self.git("init", "-q", "--initial-branch=stage", "--template=")
        self.git("add", ".")
        self.git("-c", "user.name=Fixture", "-c", "user.email=fixture@localhost",
                 "-c", "core.hooksPath=/dev/null", "-c", "commit.gpgsign=false",
                 "commit", "-qm", "Fixture history must stay outside the exercise")
        self.git("remote", "add", "origin", "file:///unused")
        for identifier, value in ((FIRST, 1), (SECOND, 2)):
            case = self.state / "cases" / identifier
            case.mkdir(parents=True)
            self.payload.write_text(f"{value}\n")
            (case / "patch").write_text(self.git("diff", "--no-ext-diff", "--", "counter.txt"))
            (case / "answer").write_text(f"Counter = {value}\n")
        self.payload.write_text("0\n")

    def git(self, *args: str, cwd: Path | None = None) -> str:
        return subprocess.check_output(["git", *args], env=self.env, cwd=cwd or self.source, text=True)

    def recipe(self, *args: str, cwd: Path | None = None, code: int = 0) -> str:
        result = subprocess.run(["just", *args], cwd=cwd or self.source, env=self.env,
                                capture_output=True, text=True)
        output = result.stdout + result.stderr
        self.assertEqual(result.returncode, code, output)
        return output

    def stage(self, identifier: str) -> Path:
        output = self.recipe("bug", identifier, "headless")
        match = re.fullmatch(r"Workspace: (.+)\n", output)
        if match is None:
            self.fail(f"Unexpected launch output {output!r}")
        return Path(match[1])

    def test_checkout_contains_only_the_selected_snapshot(self) -> None:
        for identifier, value in ((FIRST, 1), (SECOND, 2)):
            with self.subTest(identifier=identifier):
                workspace = self.stage(identifier)
                self.assertEqual(int((workspace / "counter.txt").read_text()), value)
                self.assertEqual(self.git("for-each-ref", "--format=%(refname)", cwd=workspace).splitlines(),
                                 ["refs/heads/main"])
                objects = self.git("cat-file", "--batch-all-objects", "--batch-check=%(objecttype)",
                                   cwd=workspace).splitlines()
                self.assertEqual(objects.count("commit"), 1)
                self.assertEqual(self.git("log", "--all", "--format=%s", cwd=workspace).splitlines(),
                                 ["Initialize demo workspace"])
                self.assertEqual(self.git("status", "--porcelain", cwd=workspace), "")
                self.assertEqual(self.git("remote", cwd=workspace), "")
                self.assertFalse((workspace / "PRESENTER.md").exists())
                self.assertFalse((workspace / "scripts/session.py").exists())
                self.assertFalse((workspace / "scripts/seed-bug.sh").exists())
                self.recipe("bug-reveal", cwd=workspace, code=1)
        self.assertEqual(int(self.payload.read_text()), 0)

    def test_draw_stop_and_reveal(self) -> None:
        self.recipe("bug", "invalid", "headless", code=1)
        self.assertFalse((self.state / "active").exists())
        workspace = self.stage("")
        selected = int((workspace / "counter.txt").read_text())
        self.assertIn(selected, (1, 2))
        (workspace / "counter.txt").write_text("17\n")
        self.recipe("bug-stop")
        self.recipe("bug-stop")
        self.assertFalse((self.state / "active").exists())
        self.assertEqual(int((workspace / "counter.txt").read_text()), 17)
        self.assertEqual(self.recipe("bug-reveal").splitlines(), [f"Counter = {selected}"])

    def test_neutral_diagnostics(self) -> None:
        self.recipe("drive", "swift", "system", "867", code=150)
        diagnostics = [path.relative_to(self.source).parts
                       for path in (self.source / "failures").rglob("diagnostic.txt")]
        self.assertEqual(diagnostics, [("failures", "report", "swift-system-driver", "diagnostic.txt")])
        first, *_ = self.recipe("explain", code=1).splitlines()
        self.assertEqual(first, "Cannot explain failure: No saved divergence. Run just drive to look for one.")


if __name__ == "__main__":
    suite = unittest.defaultTestLoader.loadTestsFromTestCase(SessionChecks)
    if not suite.countTestCases():
        sys.exit("No exercise checks were collected.")
    result = unittest.TextTestRunner(verbosity=2).run(suite)
    sys.exit(not result.wasSuccessful())
