# Model, checks and conformance checker

Material of the paper "Externalized state, authority on each transition, and locks that a system enforces" (working title). It lets a reader rerun every check the paper reports and read the model with its sources.

| Folder | What | Paper |
|---|---|---|
| `model/` | the formal model (states, transitions, invariants, each with the lines of the rules it comes from) and the list of points where the rules were ambiguous, with each decision | section 4 |
| `verification/` | the TLA+ specification, the configuration of every check and mutant, the scripts and the results | section 5 |
| `conformance/` | the checker that compares a table of recorded transitions with the model, its design, its tests on made-up rows, and the counts of the reported run | section 7 |

## Rerun

- Model checks: `cd verification && ./run-all.sh` (Java needed; it downloads the TLC model checker; about three hours on four cores). One check: `./run.sh <name>`; the names are the `.cfg` files. See `verification/README.md`.
- Cross-check with the second engine: `verification/apalache.sh`.
- Conformance checker: `cd conformance && python3 -m unittest test_check` (Python 3, no packages).

## What is not here

- **The rules themselves.** The model was extracted from the written rules of a small R&D team. They are private. Line codes such as `B20` point into them and are kept so that every row of the model can be traced by those who hold the rules.
- **The record of transitions.** Only counts are published. The checker can be run on any table of the shape described in `conformance/design.md`.

The rules, and so some words in the checker, are in Spanish where they are the words on the board; `conformance/design.md` gives the English state for each.

This folder is produced by a script from the working repository of the paper; commit codes such as `3cd1808` are versions of the private rules.

## Licence

Code (`.tla`, `.cfg`, `.py`, `.sh`): MIT, see `LICENSE`. Text and results (`.md`, `.txt`): CC BY 4.0, see `LICENSE-CC-BY-4.0.txt`.

An AI assistant was used to write the model, the specification and the checker, under the direction of the author, as the paper declares.
