"""Offline test harness. No test may reach the network."""

import socket

import pandas as pd
import pytest


@pytest.fixture(autouse=True)
def no_network(monkeypatch):
    def refuse(*args, **kwargs):
        raise RuntimeError("Tests must be offline: use the `remote` fixture")

    monkeypatch.setattr(socket.socket, "connect", refuse)


@pytest.fixture(autouse=True)
def remote(monkeypatch):
    """Stand-in for the rugbydata repo.

    Register frames by path, e.g. `remote.files["player/abc"] = df`. Any other
    path behaves like a 404. `remote.requested` records what was asked for.
    """

    class Remote:
        def read_parquet(self, url, **kwargs):
            path = url.split("/data/v3/")[1].split("?")[0].removesuffix(".parquet")
            self.requested.append(path)
            if path not in self.files:
                raise FileNotFoundError(f"HTTP Error 404: {path}")
            return self.files[path].copy()

    fake = Remote()
    fake.files, fake.requested = {}, []
    monkeypatch.setattr(pd, "read_parquet", fake.read_parquet)
    return fake
