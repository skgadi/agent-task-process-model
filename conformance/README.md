# Conformance on the transition record (phase 4)

Checks the recorded moves of the cards against `../model/model.md`. Design, what is checked and what cannot be: `design.md`.

**State: first run done, on the first table.** The team was told, the table was built outside this repo (61 rows, 21 cards, one stream, seven days), and the checker ran on it at model v0.12: 49 rows conform, 12 deviate, none is left undecided; no row has less authority than the model asks, no limit was broken at the end of a run, and both moves by hand were put back in the run that found them. Counts and what they mean: `results/counts.txt`, `results/README.md`. The run is repeated when the model next changes (a draft about approvals is being checked on another branch; it does not touch what a movement comment shows) and when the record is longer. Six points went to the rules; five were decided and written the same day (rules commit `3cd1808`) and the checker applies them to rows written from then on; the sixth, on parents found in Ready, was left as it is: those rows are reported as repairs of a state older than the record (`design.md`).

## How to run
```
python3 -m unittest            # the tests, on made-up rows
python3 check.py TABLE.csv     # counts only; --json for the same as JSON
python3 check.py TABLE.csv --detail FILE   # also the verdict of every row, for whoever holds the table
```
Python 3.11 or later, standard library only.

## What enters this repo
The checking code and the counts it prints. Never the table, a row of it, or a `--detail` file: those stay where the table lives.

## Files
| File | What |
|---|---|
| `design.md` | columns of the table, the relation checked, the categories of deviation, the limits of the check |
| `check.py` | the checker; `parse_line` reads one movement comment, for whoever builds the table |
| `test_check.py` | 40 tests, one or more per category |
| `results/` | the counts of each run, and how to read them |
