# Verification: design (phase 2)

Approved by the author on 2026-12-14. The tool and the order of work were confirmed by the rules' control room the same day.

## Intent
Show, by machine, that the invariants of `../model/model.md` hold for every sequence of moves the model allows, or give the shortest sequence that breaks one. A reader must be able to rerun every check with one command and go from a row of the model to the formula that was checked.

The second purpose is robustness of the rules themselves: the last three rounds of points were found by reading rules written to close the round before. A violation found here is found before the next round of reading.

## Goals
- One specification that mirrors the model: every action carries its transition ID (T03, T22, …) and every invariant its ID (I01, I04, …).
- Three kinds of step: a run of the agent, a human signal on the host, a move by hand on the board. The gap between runs is in the model, as the paper states it.
- Invariants checked at the end of every run. The guard of the limit (I43) is checked at every write of the agent.
- The rules for moves by hand are checked first: they were written by hand and never checked.
- Results as plain text in this folder, per invariant: holds, or violated with the shortest trace.

## Non-goals
- Proving anything about the real task board or code host. Facts a system enforces are assumptions, named in the results.
- Checking the wording of the rules. The check is of the model extracted from them at the pinned commit.
- Unbounded proof. The check is exhaustive for a small world of stated size.

## Anti-goals
- A specification that passes because it leaves out the hard part. What is not encoded yet is listed in `README.md` of this folder, by transition and invariant ID.
- A violation fixed by changing the specification when the rules are at fault. A gap in the rules goes to the control room with its trace and stays open in `../model/ambiguities.md`.

## Constraints
- No company, client or product names, and no person names: people in the checked world are `p1`, `p2`; tasks are `t1`, `t2`, ….
- The tools are downloaded at run time and never committed.
- The model's pin is written in the header of the specification; moving the pin means rerunning every check.

## Approaches
| Approach | Trade-off | Chosen |
|---|---|---|
| TLA+ specification checked by TLC (explicit states) | each transition row becomes one action; environment steps and runs are natural; liveness can be stated; a second engine (Apalache) exists for the same language. Costs a specification language beside the tables | yes |
| Alloy 6 | strong on structure (parents, limits) and readable; runs and steps between runs are awkward, and full temporal checking needs an external checker | no |
| SPIN (Promela) | strong on interleaving; the transition tables would be buried in low-level code | no |

Chosen because the model is a table of guarded transitions with an environment that moves between the agent's runs, which is the shape TLA+ describes directly.

## How it is built (decided)
- **World:** two people, four tasks, one parent with two of the tasks as children, one stream that can be paused. Sizes are constants, reported with the number of distinct states.
- **State:** per task, the variables of section 2 of the model that the checked invariants read: `card`, `assignee`, `issue`, `pr`, `branch`, `scoring`, `blockedFrom`, the pending "done" signal, and the movement record reduced to what the rules read from it (its latest target, whether the card is frozen, whether its current state was reached by hand and not yet settled).
- **Steps:** `Run` (one atomic step: find moves by hand, settle them in the fixed order, then the normal work of a check); environment steps for each human signal; `MoveByHand(t, s)` for every task and state.
- **Assumptions (system-enforced, not checked):** only the bot merges; members cannot write the board; runs of the agent do not overlap.
- **Slices,** each ending with a run of the checker and a saved result:
  1. the task machine with limits, the lock, final states, and moves by hand with the settling order and the guard;
  2. frozen cards, parents, and chats that move cards;
  3. signals: done, out of turn, blocked, returned work, sensitive tasks;
  4. the stream lifecycle (pause, resume, archive) and progress properties.
- **Cross-check:** when slice 1 to 4 pass with TLC, the invariants are run once more with the second engine.

## Left to the builder
The shape of the TLA+ modules, the names of helper operators, symmetry sets and other ways of keeping the state space small, as long as each is stated in the results.
