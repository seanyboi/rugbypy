"""Fetch all competitions available."""

from rugbypy import _data

__all__ = ["fetch_all_competitions"]


def fetch_all_competitions():
    """Fetches all competition information that exists: \n
    * match_id \n
    * home_team_id \n
    * away_team_id \n
    * date
    """

    try:
        print("Fetching all competition...")
        return _data.read("competition/competition_registry")
    except Exception as e:
        _data.explain(
            e,
            "No match information either because no competition took place or rugbypy does not have access to the competition data. Please raise an issue if neither.",
        )
