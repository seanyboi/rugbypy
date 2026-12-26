# AGENTS.md

`rugbypy` is a small Python package that fetches rugby data as pandas DataFrames. The data
is Parquet files in a separate repo, `seanyboi/rugbydata`, read over HTTPS from
`data/v3/`. There is no server, no database and no auth.

## Layout

| Path | What it is | Edit it? |
| --- | --- | --- |
| `rugbypy/{match,player,team,competition,venue}.py` | The package | Yes |
| `README.md` | Worked examples. Also the home page of the docs site | Yes |
| `docs/`, `zensical.toml` | Docs site. Reference pages are built from docstrings | Yes |
| `tests/` | Offline pytest suite | Yes |
| `pyproject.toml`, `uv.lock` | Metadata, dependencies and tool settings. Managed with uv | No |
| `scripts/check.sh` | The quality gate | No |
| `scripts/smoke.py` | Checks the live data repo. Not part of the gate | No |

## Commands

The project uses [uv](https://docs.astral.sh/uv/). `uv run` creates and updates `.venv` by itself.

```sh
uv run ./scripts/check.sh              # the gate: formatting + tests. Must pass before you finish
uv run pytest -q                       # tests only
uv run ruff format                     # fix formatting
uv run --group docs zensical serve     # preview the docs site
```

In the factory the tools are already on `PATH` and there is no network, so leave out `uv run`.

For the maintainer: `uv add <package>` (`--dev` for tools) changes dependencies and `uv.lock` together.
Runtime dependencies are ranges, so that `rugbypy` fits into other projects. Keep them to what the
package imports.

## Releases

Merging a change to `rugbypy/` or `pyproject.toml` into `main` publishes the next minor version to PyPI
(`.github/workflows/release.yml`). For a breaking change, the maintainer sets the new major version in
`pyproject.toml` in the same pull request. Nothing else needs a version bump.

## Conventions

- Public functions are named `fetch_*`, return a DataFrame, and take IDs and dates as strings.
  Dates are `YYYYMMDD`.
- On missing data a fetcher prints a helpful message and returns `None`. Callers rely on
  this, so do not start raising.
- Public signatures and returned column names are the API. Add optional arguments at the end;
  do not rename or remove anything unless the issue explicitly asks for a breaking change.
- Read data with `pd.read_parquet(url, engine="pyarrow")`, calling it as `pd.read_parquet` so
  tests can replace it.
- Player, team and match IDs are 8-character hashes that upstream can re-key. Look them up in
  a registry rather than hardcoding them.
- Give each new public function a docstring, an entry in its module's `__all__` and an example in
  `README.md`.

## Tests

- Every behaviour change needs a test that fails without the change. A bug fix starts with
  the failing test.
- Tests are offline. The `remote` fixture in `tests/conftest.py` stands in for the data repo:
  `remote.files["player/abc"] = df`; any other path behaves like a 404.
- Assert on returned data, not on source text. Never weaken, skip or delete a test to get green.

## Out of bounds without a human

These are enforced by `.github/factory/policy.sh` for factory changes:

- `.github/`, `.claude/`, `AGENTS.md`, `CLAUDE.md`, `scripts/`, `tests/conftest.py`: the factory does not
  rewire itself or its own gate.
- `pyproject.toml`, `uv.lock`: dependencies, versions and releases are human decisions.
- Claims about where the data comes from or its licensing: only the maintainer knows. Ask.

If the data itself is wrong or missing, the fix belongs in `rugbydata`. Say so; do not work
around it here.

## Definition of done

`./scripts/check.sh` passes, the change is the smallest one that satisfies the issue, and the
docs match the behaviour. How issues become pull requests: `.github/factory/README.md`.
