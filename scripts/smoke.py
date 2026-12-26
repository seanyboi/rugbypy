"""Live check: does the installed package still work against the real data repo?

The fetchers print and return None on failure, so nothing goes red by itself.
IDs come from the live registries because upstream IDs can be re-keyed.

    python scripts/smoke.py               # can every fetcher fetch?
    python scripts/smoke.py --freshness   # ...and is the data recent?
"""

import sys
from datetime import datetime

from rugbypy.competition import fetch_all_competitions
from rugbypy.match import fetch_all_matches, fetch_match_details, fetch_matches_by_date
from rugbypy.player import fetch_all_players, fetch_player_id, fetch_player_stats
from rugbypy.team import fetch_all_teams, fetch_team_stats
from rugbypy.venue import fetch_all_venues

MAX_AGE_DAYS = 30
failures = []


def check(label, frame):
    ok = frame is not None and len(frame) > 0
    print("ok  " if ok else "FAIL", label)
    if not ok:
        failures.append(f"{label} returned no data")
    return frame if ok else None


check("fetch_all_competitions", fetch_all_competitions())
check("fetch_all_venues", fetch_all_venues())

matches = check("fetch_all_matches", fetch_all_matches())
if matches is not None:
    latest = matches.iloc[-1]
    check("fetch_match_details", fetch_match_details(latest["match_id"]))
    check("fetch_matches_by_date", fetch_matches_by_date(latest["date"]))
    age = (datetime.now() - datetime.strptime(latest["date"], "%Y%m%d")).days
    print(f"newest match: {latest['date']} ({age} days old)")
    if "--freshness" in sys.argv and age > MAX_AGE_DAYS:
        failures.append(f"newest match is {age} days old (limit {MAX_AGE_DAYS})")

teams = check("fetch_all_teams", fetch_all_teams())
if teams is not None:
    check("fetch_team_stats", fetch_team_stats(teams.iloc[0]["team_id"]))

players = check("fetch_all_players", fetch_all_players())
if players is not None:
    player = players.iloc[0]
    check("fetch_player_stats", fetch_player_stats(player["player_id"]))
    check("fetch_player_id", fetch_player_id(player["player_name"]))

for failure in failures:
    print("SMOKE FAILURE:", failure)
sys.exit(bool(failures))
