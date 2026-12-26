"""Read files from the rugbydata repo. Every fetcher goes through here."""

from urllib.error import HTTPError

import pandas as pd

# The raw host serves files directly. github.com/.../blob/... URLs add two redirects and
# are reported to be throttled much harder for anonymous users.
BASE_URL = "https://raw.githubusercontent.com/seanyboi/rugbydata/main/data/v3"


def read(path: str) -> pd.DataFrame:
    """Read one file, e.g. `read("player/player_registry")`."""
    return pd.read_parquet(f"{BASE_URL}/{path}.parquet", engine="pyarrow")


def explain(error: Exception, missing: str) -> None:
    """Print why a read failed: `missing` unless the network was at fault."""
    code = error.code if isinstance(error, HTTPError) else None
    if code == 429:
        print(
            "GitHub is rate limiting your connection. The data is fine: wait a "
            "while and try again. To fetch a lot of data, see 'Fetching a lot of "
            "data' in the README."
        )
    elif (
        isinstance(error, OSError)
        and code != 404
        and not isinstance(error, FileNotFoundError)
    ):
        print(f"Could not download the data, please try again: {error}")
    else:
        print(missing)
