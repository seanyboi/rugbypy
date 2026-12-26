"""Fetch player starts for individual games."""

import pandas as pd
import typing
from collections import Counter
from math import sqrt

__all__ = ["fetch_all_players", "fetch_player_id", "fetch_player_stats"]


def fetch_all_players():
    """Fetches all players in the rugbypy manifest file."""
    try:
        player_manifest_url = "https://raw.githubusercontent.com/seanyboi/rugbydata/main/data/v3/player/player_registry.parquet"
        players = pd.read_parquet(player_manifest_url, engine="pyarrow")
        return players
    except Exception as _:
        print("No player manifest exists. Please raise an issue!")


def word2vec(word):

    # Count the number of characters in each word.
    count_characters = Counter(word)

    # Gets the set of characters and calculates the "length" of the vector.
    set_characters = set(count_characters)

    length = sqrt(sum(c * c for c in count_characters.values()))

    return count_characters, set_characters, length, word


def cosine_similarity(vector1, vector2, ndigits):

    # Get the common characters between the two character sets
    common_characters = vector1[1].intersection(vector2[1])

    # Sum of the product of each intersection character.
    product_summation = sum(
        vector1[0][character] * vector2[0][character] for character in common_characters
    )

    # Gets the length of each vector from the word2vec output.
    length = vector1[2] * vector2[2]

    # Calculates cosine similarity and rounds the value to ndigits decimal places.
    if length == 0:
        # Set value to 0 if word is empty.
        similarity = 0
    else:
        similarity = round(product_summation / length, ndigits)

    return similarity


def fetch_player_id(name: str):
    """Uses a similarity tool to fetch a players id

    Args:
        name: the name of the rugby player you wish to fetch the id for.
    """
    players = fetch_all_players()
    all_players = players["player_name"].to_list()
    # Initiate an empty list to store results.
    results_list = []

    # Apply word2vec function to each name and store them in a list.
    vector_list = [word2vec(str(i)) for i in all_players]
    vector_name = word2vec(str(name))
    # Two loops to compare each vector with another vector only once.
    for i in range(len(vector_list)):
        # Get first vector
        vector1 = vector_list[i]

        # Calculate cosine similarity
        similarity_score = cosine_similarity(vector1, vector_name, 3)

        # Append to results list if similarity score is between 1 and the threshold.
        # Note that scores of 1 can be ignored here if we want to exclude people with the same name.
        if 1 >= similarity_score >= 0.75:
            results_list.append([vector1[3], vector_name[3], similarity_score])

        else:
            pass
    # Convert list to dataframe.
    results_df = pd.DataFrame(results_list)
    if len(results_df) != 0:
        results_df.columns = ["player_name", "comparison_name", "similarity_score"]
        results_df = results_df.sort_values(
            by="similarity_score", ascending=False
        ).head(3)
        player_id = players.loc[
            players["player_name"].isin(results_df["player_name"].to_list())
        ]
        return player_id
    else:
        # Can add error here if there's no results to return if desired.
        print(
            f"Apologies, we could not find a match for {name}. Please try again or raise an issue!"
        )


def fetch_player_stats(player_id: str, date: typing.Optional[str] = None):
    """
    Fetches all player stats for a particular player or if a date is passed (YYYYMMDD) then just for a particular game.

    Args:
        player_id: the player id of a particular player.
        date: the date of a particular match you wish to fetch the player stats for.
    """
    try:
        if date:
            print(
                f"Fetching player stats for player_id: {player_id} on date: {date}..."
            )
            player_url = f"https://raw.githubusercontent.com/seanyboi/rugbydata/main/data/v3/player/{player_id}.parquet"
            player_stats = pd.read_parquet(player_url, engine="pyarrow")
            player_stats = player_stats.query("game_date == @date")
            return player_stats
        else:
            print(f"Fetching all player stats for player_id: {player_id}...")
            player_url = f"https://raw.githubusercontent.com/seanyboi/rugbydata/main/data/v3/player/{player_id}.parquet"
            player_stats = pd.read_parquet(player_url, engine="pyarrow")
            return player_stats
    except Exception as _:
        print(
            f"No player stats for {player_id} because the player id does not exist. Please raise an issue!"
        )
