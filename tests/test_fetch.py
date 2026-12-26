"""Public fetchers: right file, right rows, and None (not an exception) on a miss."""

from urllib.error import HTTPError, URLError

import pandas as pd
import pytest

from rugbypy.competition import fetch_all_competitions
from rugbypy.match import fetch_all_matches, fetch_match_details, fetch_matches_by_date
from rugbypy.player import fetch_all_players, fetch_player_id, fetch_player_stats
from rugbypy.team import fetch_all_teams, fetch_team_stats
from rugbypy.venue import fetch_all_venues

FETCHERS = [
    (fetch_all_competitions, (), "competition/competition_registry"),
    (fetch_all_matches, (), "match/match_registry"),
    (fetch_all_players, (), "player/player_registry"),
    (fetch_all_teams, (), "team/team_registry"),
    (fetch_all_venues, (), "venue/venue_registry"),
    (fetch_matches_by_date, ("20250101",), "dates/20250101"),
    (fetch_match_details, ("m1",), "match/m1"),
    (fetch_player_stats, ("p1",), "player/p1"),
    (fetch_team_stats, ("t1",), "team/t1"),
]
IDS = [fetcher.__name__ for fetcher, _, _ in FETCHERS]


@pytest.mark.parametrize("fetcher, args, path", FETCHERS, ids=IDS)
def test_returns_the_remote_frame(remote, fetcher, args, path):
    remote.files[path] = pd.DataFrame({"date": ["20250101"], "value": [1]})

    result = fetcher(*args)

    pd.testing.assert_frame_equal(result, remote.files[path])
    assert remote.requested == [path]


@pytest.mark.parametrize("fetcher, args, path", FETCHERS, ids=IDS)
def test_missing_file_prints_and_returns_none(remote, capsys, fetcher, args, path):
    assert fetcher(*args) is None
    assert remote.requested == [path]
    assert "raise" in capsys.readouterr().out


def test_matches_are_sorted_by_date(remote):
    remote.files["match/match_registry"] = pd.DataFrame(
        {"match_id": ["b", "a"], "date": ["20250201", "20250101"]}
    )
    assert fetch_all_matches()["match_id"].to_list() == ["a", "b"]


@pytest.mark.parametrize(
    "fetcher, path", [(fetch_player_stats, "player/x"), (fetch_team_stats, "team/x")]
)
def test_date_filter_keeps_only_that_game(remote, fetcher, path):
    remote.files[path] = pd.DataFrame(
        {"game_date": ["20250101", "20250201"], "points": [5, 10]}
    )
    assert fetcher("x", date="20250201")["points"].to_list() == [10]


def test_player_id_search_finds_close_names_only(remote):
    remote.files["player/player_registry"] = pd.DataFrame(
        {"player_id": ["1", "2"], "player_name": ["Jac Morgan", "Bob Fizz"]}
    )
    assert fetch_player_id("jac morgan")["player_id"].to_list() == ["1"]
    assert fetch_player_id("qqqq") is None


@pytest.mark.parametrize("fetcher, args, path", FETCHERS, ids=IDS)
def test_reads_from_the_raw_host_without_redirects(monkeypatch, fetcher, args, path):
    urls = []

    def read_parquet(url, **kwargs):
        urls.append(url)
        return pd.DataFrame({"date": ["20250101"]})

    monkeypatch.setattr(pd, "read_parquet", read_parquet)
    fetcher(*args)

    base = "https://raw.githubusercontent.com/seanyboi/rugbydata/main/data/v3"
    assert urls == [f"{base}/{path}.parquet"]


@pytest.mark.parametrize(
    "error, expected",
    [
        (HTTPError("url", 429, "Too Many Requests", None, None), "rate limiting"),
        (URLError("no route to host"), "no route to host"),
    ],
    ids=["rate-limited", "offline"],
)
@pytest.mark.parametrize("fetcher, args, path", FETCHERS, ids=IDS)
def test_network_failures_are_not_reported_as_missing_data(
    monkeypatch, capsys, fetcher, args, path, error, expected
):
    def read_parquet(url, **kwargs):
        raise error

    monkeypatch.setattr(pd, "read_parquet", read_parquet)

    assert fetcher(*args) is None
    out = capsys.readouterr().out
    assert expected in out
    assert "raise" not in out


def test_missing_team_message_names_the_team(remote, capsys):
    assert fetch_team_stats("t9") is None
    assert "No team stats for t9" in capsys.readouterr().out


def test_player_id_search_returns_none_when_the_registry_is_unavailable(remote):
    assert fetch_player_id("jac morgan") is None


def test_player_id_search_can_reuse_a_fetched_registry(remote):
    players = pd.DataFrame(
        {"player_id": ["1", "2"], "player_name": ["Jac Morgan", "Bob Fizz"]}
    )
    found = fetch_player_id("jac morgan", players=players)
    assert found["player_id"].to_list() == ["1"]
    assert remote.requested == []
