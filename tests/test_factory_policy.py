"""The factory's hard limits. See .github/factory/policy.sh."""

import os
import subprocess
from pathlib import Path

import pytest

POLICY = Path(__file__).parents[1] / ".github" / "factory" / "policy.sh"


@pytest.fixture
def repo(tmp_path):
    def git(*args):
        subprocess.run(
            ["git", "-c", "user.name=t", "-c", "user.email=t@t", *args],
            cwd=tmp_path,
            check=True,
            capture_output=True,
        )

    git("init", "-q")
    (tmp_path / "pyproject.toml").write_text("version = 1\n")
    git("add", "-A")
    git("commit", "-qm", "base")

    def check():
        git("add", "-A", "--force")
        return subprocess.run(
            ["bash", POLICY, "HEAD"], cwd=tmp_path, capture_output=True, text=True
        )

    return tmp_path, check


def test_ordinary_change_is_allowed(repo):
    root, check = repo
    (root / "tests").mkdir()
    (root / "tests" / "test_new.py").write_text("def test(): pass\n")
    result = check()
    assert result.returncode == 0, result.stdout + result.stderr


@pytest.mark.parametrize(
    "path",
    [
        ".github/workflows/x.yml",
        ".claude/settings.json",
        "AGENTS.md",
        "nbs/CLAUDE.md",
        "scripts/check.sh",
        "tests/conftest.py",
        "pyproject.toml",
        "uv.lock",
        "uv.toml",
        ".ruff.toml",
        "path with spaces/conftest.py",
    ],
)
def test_protected_paths_are_refused(repo, path):
    root, check = repo
    (root / path).parent.mkdir(parents=True, exist_ok=True)
    (root / path).write_text("changed\n")
    result = check()
    assert result.returncode == 1
    assert path in result.stdout


def test_deleting_or_moving_a_protected_file_is_refused(repo):
    root, check = repo
    (root / "pyproject.toml").rename(root / "other.toml")
    assert check().returncode == 1


def test_symlinks_binaries_and_huge_changes_are_refused(repo):
    root, check = repo
    os.symlink("/etc/passwd", root / "link")
    (root / "blob").write_bytes(b"\0\1\2")
    (root / "big.txt").write_text("x\n" * 1001)
    result = check()
    assert result.returncode == 1
    assert "symlinks" in result.stdout
    assert "binary" in result.stdout
    assert "limit 1000" in result.stdout
