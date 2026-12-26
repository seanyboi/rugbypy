"""Fetch all venues available."""

from rugbypy import _data

__all__ = ["fetch_all_venues"]


def fetch_all_venues():
    """Fetches all venue information that exists: \n
    * venue_id \n
    * venue_name
    """

    try:
        print("Fetching all venues...")
        return _data.read("venue/venue_registry")
    except Exception as e:
        _data.explain(
            e,
            "No match information either because no venue took place or rugbypy does not have access to the venue data. Please raise an issue if neither.",
        )
