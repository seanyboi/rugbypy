"""Release numbering. See scripts/next-version.sh."""

import subprocess
from pathlib import Path

import pytest

SCRIPT = Path(__file__).parents[1] / "scripts" / "next-version.sh"


def next_version(declared, published):
    return subprocess.run(
        ["bash", SCRIPT, declared, published], capture_output=True, text=True
    )


@pytest.mark.parametrize(
    "declared, published, expected",
    [
        ("3.0.0", "3.0.0", "3.1.0"),
        ("3.0.0", "3.9.0", "3.10.0"),
        ("3.0.0", "3.1.2", "3.2.0"),
        ("4.0.0", "3.7.0", "4.0.0"),
        ("4.0.0", "4.0.0", "4.1.0"),
        ("10.0.0", "9.4.0", "10.0.0"),
    ],
)
def test_minor_by_default_and_major_when_declared(declared, published, expected):
    assert next_version(declared, published).stdout.strip() == expected


@pytest.mark.parametrize(
    "declared, published", [("3.0.0", "4.0.0"), ("4.0.0rc1", "3.0.0"), ("3.0.0", "")]
)
def test_refuses_to_guess(declared, published):
    result = next_version(declared, published)
    assert result.returncode != 0
    assert result.stdout == ""
