"""Fetch match stats for individual games."""

from rugbypy import _data

__all__ = [
    "fetch_all_matches",
    "fetch_matches_by_date",
    "fetch_match_details",
    "fetch_matches",
]


def fetch_all_matches():
    """Fetches all match information that exists: \n
    * match_id \n
    * home_team \n
    * away_team \n
    * date
    """

    try:
        print("Fetching all matches...")
        return _data.read("match/match_registry").sort_values(by="date", ascending=True)
    except Exception as e:
        _data.explain(
            e,
            f"No match information either because no matches took place or rugbypy does not have access to the match data - {e}. Please raise an issue if neither.",
        )


def fetch_matches_by_date(date: str):
    """Fetches all match information on a particular date in the format YYYYMMDD that includes: \n
    * match_id \n
    * competition_id \n
    * home_team_id \n
    * home_team_name \n
    * away_team_id \n
    * away_team_name \n
    """

    try:
        print(f"Fetching matches on date: {date}...")
        return _data.read(f"dates/{date}")
    except Exception as e:
        _data.explain(
            e,
            f"No match information for matches played on {date} either because no matches took place or rugbypy does not have access to the match data. Please raise an issue if neither.",
        )


def fetch_match_details(match_id: str):
    """Fetches match data for a certain match_id"""
    print(f"Fetching match details for match_id: {match_id}...")
    try:
        return _data.read(f"match/{match_id}")
    except Exception as e:
        _data.explain(e, "Error fetching match data. Please raise an issue!")


def fetch_matches(date: str):
    print("Deprecated, please use the fetch_matches_by_date() function instead")
