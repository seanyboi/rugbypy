"""The README examples work whatever IDs the registries hold, and match the notebook."""

import json
import re
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).parent.parent


def readme_examples():
    readme = (ROOT / "README.md").read_text(encoding="utf-8")
    return [
        block.rstrip()
        for block in re.findall(r"^``` python\n(.*?)^```$", readme, re.M | re.S)
    ]


def notebook_examples():
    notebook = json.loads((ROOT / "nbs/index.ipynb").read_text(encoding="utf-8"))
    sources = [
        "".join(cell["source"]).rstrip()
        for cell in notebook["cells"]
        if cell["cell_type"] == "code"
    ]
    return [source for source in sources if not source.startswith("#| hide")]


def test_readme_team_and_player_examples_return_the_right_rows(remote):
    remote.files["team/team_registry"] = pd.DataFrame(
        {"team_id": ["t-decoy", "t-new"], "team_name": ["Newcastle Women", "Newcastle"]}
    )
    remote.files["player/player_registry"] = pd.DataFrame(
        {"player_id": ["p-decoy", "p-new"], "player_name": ["Jac Morgans", "Jac Morgan"]}
    )
    for key in ("t-decoy", "t-new"):
        remote.files[f"team/{key}"] = pd.DataFrame(
            {"team_id": key, "game_date": ["20250103", "20251213"]}
        )
    for key in ("p-decoy", "p-new"):
        remote.files[f"player/{key}"] = pd.DataFrame(
            {"player_id": key, "game_date": ["20250101", "20250201"]}
        )

    namespace, results = {}, {"team_stats": [], "player_stats": []}
    for example in readme_examples():
        if not re.search(r"rugbypy\.(team|player) import", example):
            continue
        exec(example, namespace)
        for name, frames in results.items():
            if f"{name} = " in example:
                assert namespace[name] is not None, example
                frames.append(namespace[name])

    all_games, one_game = results["team_stats"]
    pd.testing.assert_frame_equal(all_games, remote.files["team/t-new"])
    assert one_game[["team_id", "game_date"]].values.tolist() == [["t-new", "20251213"]]

    all_games, one_game = results["player_stats"]
    pd.testing.assert_frame_equal(all_games, remote.files["player/p-new"])
    assert one_game[["player_id", "game_date"]].values.tolist() == [["p-new", "20250101"]]


def test_readme_and_notebook_examples_match():
    assert readme_examples()
    assert readme_examples() == notebook_examples()
