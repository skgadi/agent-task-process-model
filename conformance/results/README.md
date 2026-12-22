# Results

Counts only. One file per run; the table itself is never here.

## Run reported in the paper (`counts.txt`)
First table: one stream, 21 cards, 61 rows, seven days from the first day of the record. Model v0.12. Small: read it as a first look, not as the paper's number.

| | Rows |
|---|---|
| read | 61 |
| conform | 49 |
| deviate | 12 |
| not decided by the rules | 0 |

**What the 12 are** (one row is in two categories):
- **7: derived rows that repair a parent.** When the record started, 9 parents stood in Ready, a state parents never have in the model. At the next check the agent moved 7 of them to the state their children give. The model has no such move, because it has no parent in Ready. 2 parents were still in Ready at the end of the table: a state outside the model that nobody repaired. Sent to the rules.
- **3: authority above the model's.** A failed review, a promotion and a block that the agent may make alone were made on the owner's word in a chat and recorded as "after asking". More of a human than needed, never less.
- **3: signal of another kind.** Two blocks on the owner's word with no signal on the code host, and one derived row with no card named.

**What was not found:** no row with less authority than the model asks; no move out of a final state; no break in a card's chain of rows (no unrecorded move); no run that ended with two tasks in progress for one person; no promotion above the limit; no child started without its parent's derived row.

**Moves by hand:** 2 found, both put back in the run that found them. 1 card stood in Cancelled when the record started, was taken as frozen, and was cancelled on the owner's yes.

**Limits of this run:** one member besides the owner, so every limit per person was tested on two people; the assignee is the one read on the day the table was built; `sensitive` is "no" on every row (no merge of the period needed the owner's approval), so the human-only merge was never exercised; no pause, no pre-emption, no unblock and no pruning happened in the period. What the check cannot see at all: `../design.md`.

The first 20 rows are start-of-record rows; 41 rows are moves.

**After the run** (same day): the owner decided the points the run raised. Rules commit `3cd1808` now says that the authority recorded is the one used (above the model's is allowed), that a block on the owner's word is first written on the issue, and how the actor is chosen. Every row of this table is older than that commit and stays checked by the rules of its time, so the counts above do not change. The two parents left in Ready were moved to Backlog on the owner's decision; they will be in the next table. A draft that would have made the repair of such parents a rule was withdrawn the same day, so the 7 rows stay deviations: repairs of a state older than the record.
