# AGENTS.md

`rugbypy` is a small Python package that fetches rugby data as pandas DataFrames. The data
is Parquet files in a separate repo, `seanyboi/rugbydata`, read over HTTPS from
`data/v3/`. There is no server, no database and no auth.

## The one thing to know: this is an nbdev project

Notebooks in `nbs/` are the source of truth. `rugbypy/*.py` is generated from them.
Both are committed and must match.

| Path | What it is | Edit it? |
| --- | --- | --- |
| `nbs/{match,player,team,competition,venue}.ipynb` | Source for each module, plus rendered examples | Yes |
| `rugbypy/*.py` | Generated modules | Only via `nbdev_update`, see below |
| `rugbypy/_modidx.py`, `rugbypy/__init__.py` | Generated | Never |
| `nbs/index.ipynb` | Source of `README.md` | Yes, and make the same text change in `README.md` |
| `tests/` | Offline pytest suite | Yes |
| `scripts/check.sh` | The quality gate | No |
| `scripts/smoke.py` | Checks the live data repo. Not part of the gate | No |

**Changing an existing function:** edit it in `rugbypy/<module>.py`, leave the `# %%` marker
lines alone, then run `nbdev_update` to copy the edit back into the notebook.

**Adding a function or import:** insert a code cell in the notebook whose first line is
`#| export` (or `#| exporti` for a private helper), then run `nbdev_export`.

Never run `nbdev_export` while you have unsynced edits in `rugbypy/*.py`: it overwrites them.

## Commands

```sh
pip install -e ".[dev]"   # setup, Python 3.11+
nbdev_update              # rugbypy/*.py -> notebooks
nbdev_export              # notebooks -> rugbypy/*.py
nbdev_clean               # strip notebook metadata
pytest -q                 # tests only
./scripts/check.sh        # the gate: clean + in sync + tests. Must pass before you finish
```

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
- Give each new public function a docstring, an example cell and an entry in `nbs/index.ipynb`.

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
- `settings.ini`, `setup.py`, `pyproject.toml`: dependencies, versions and releases are human decisions.
- Claims about where the data comes from or its licensing: only the maintainer knows. Ask.

If the data itself is wrong or missing, the fix belongs in `rugbydata`. Say so; do not work
around it here.

## Definition of done

`./scripts/check.sh` passes, the change is the smallest one that satisfies the issue, and the
docs match the behaviour. How issues become pull requests: `.github/factory/README.md`.
