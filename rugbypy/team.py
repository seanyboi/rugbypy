"""Fetch team stats for individual games."""

import typing

from rugbypy import _data

__all__ = ["fetch_all_teams", "fetch_team_stats"]


def fetch_all_teams():
    """
    Fetches all team available
    """
    try:
        print("Fetching all teams available...")
        return _data.read("team/team_registry")
    except Exception as e:
        _data.explain(e, "No teams available. Please raise an issue!")


def fetch_team_stats(team_id: str, date: typing.Optional[str] = None):
    """
    Fetches all team stats for a particular team or if a date is passed (YYYYMMDD) then just for a particular game
    """
    try:
        if date:
            print(f"Fetching team stats for team_id: {team_id} on date: {date}...")
        else:
            print(f"Fetching all team stats for team_id: {team_id}...")
        team_stats = _data.read(f"team/{team_id}")
        return team_stats.query("game_date == @date") if date else team_stats
    except Exception as e:
        _data.explain(
            e,
            f"No team stats for {team_id} because the team id does not exist. Please raise an issue!",
        )
