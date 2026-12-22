# Design of the conformance check

## Question
Do the moves that were made follow the model? The record is the movement comment: one dated line on the card for every change of its state, in fixed words (model, section 1; B33–44). The check replays those lines card by card and compares each with the transitions of `../model/model.md`.

It answers with counts only: rows, rows that conform, deviations by category, per period of the rules. No task, person, stream, origin or date leaves the place where the table lives.

## The table
Built outside this repo by whoever holds the record; one row per movement comment, CSV, UTF-8, with a header.

| Column | Content | Needed for |
|---|---|---|
| `task`, `stream` | opaque ids | replaying a card |
| `from`, `to`, `event`, `actor`, `authority`, `origin`, `signal` | the words of the comment, unchanged | every check |
| `time` | time stamp of the comment, ISO 8601 with zone | order, period of the rules |
| `person` | opaque id of the assignee at the time of the move | the two limits; left empty, those checks are skipped |
| `kind`, `parent` | `leaf` or `parent`; opaque id of the parent | derived rows; left empty, skipped |
| `sensitive` | `yes` or `no`: the merge needs the owner's approval | authority of a merge; left empty, both are accepted |
| `signal_kind` | optional: `pr`, `comment`, `label`, `mail`, `card`, `none`; replaces `signal` | the signal check without the reference |

The last four were proposed to the rules repo on 2026-12-21 and agreed by the owner the same day; the first table carries them, with `signal` left empty and `origin` as an opaque id per run. A comment that cannot be read is a row all the same: it is counted, not dropped.

## What a row is checked against
States are checked in the words of the board (Backlog, Listo, En curso, Bloqueado, En revisión, Hecho, Cancelado = Backlog, Ready, InProgress, Blocked, InReview, Done, Cancelled).

| Event | From → To | Authority | Model | Actor fixed | Signal |
|---|---|---|---|---|---|
| promovida | Backlog → Ready | A | T02 | | |
| turno | Ready → InProgress | A | T03 | | |
| entrega | InProgress → InReview | A | T07, T07c | | PR or comment |
| revisión fallida | InReview → InProgress or Ready | A | T10, S3a | | |
| fusión | InReview → Done | A; H when sensitive | T08, T09 | | PR |
| bloqueo | Ready, InProgress or InReview → Blocked | A | T04 | | comment or label |
| desbloqueo | Blocked → Ready, InProgress or InReview; InReview exactly when it was blocked from there | A | T05, T05b | | comment or label |
| desplazada | InProgress → Ready | A | T06 | | |
| pausa | InProgress → Ready | Q | S3b | | |
| cancelación | open state → Cancelled | Q | T11 | | |
| cancelación | Cancelled → Cancelled, on a frozen card only | Q | T24, yes | owner | none |
| derivada | parent: Backlog → InProgress, InProgress → Done | A | T16 | agent | card |
| manual | any → any other | H | T19, T21 | not recorded | |
| restauración | undoes the card's pending "manual" row; a card that was InProgress may go to Ready (guard of the limit, C10) | A | T22, T24 no, T25 | agent | none |
| inicio del registro | first row of a card, into an open state other than Backlog; into Cancelled, see Readings | | T20 | | |

Across rows:
- **Chain.** A row starts where the card's last row ended; a card with no row is in Backlog (B48). A break is a move nobody recorded.
- **Final states.** After Done, or Cancelled that is not frozen, the only row the model allows is a move by hand, put back in the same run (T22, case 3).
- **Moves by hand.** A put-back carries the origin of its "manual" row: the state is settled in the run or chat that finds the move (M9). The owner's answer to a frozen card may come later.
- **Limit of one InProgress per person (I01),** at the end of every run. A run is a stretch of rows with one origin.
- **Promotions:** none while the person holds two or more Ready tasks (T02).
- **Authority** is compared in order: agent alone, agent after asking, human only. A row *below* the model's (less of a human than the transition needs) and a row *above* it are two categories; only the first touches claim 2.
- **Parents:** when a child goes InProgress and its parent is in Backlog, the parent gets its derived row in the same run (T16).

## Readings
Two places where the record showed something the table above did not foresee. Both are readings of the rules, named here and sent to the rules repo; neither changes a rule.
- **A card recorded in Cancelled when the record starts** (a rule since `3cd1808`, which says the same) is taken as frozen: only open cards get the start row (B48), and a card in Cancelled is open only while frozen (M46). Its source state is unknown. The owner's yes (a Cancelled → Cancelled row) or no (a put-back) then conforms. Counted apart, as a state.
- **A parent recorded at the start in a state parents never have** (Ready, Blocked, InReview; B61). The start row conforms: it records what was found. The state is counted apart, at the start and at the end of the table. A derived row that takes such a parent to the state its children give is not a transition of the model, which has no parent there: it is its own category of deviation, a repair of a state older than the record. A draft that would have made it a rule was withdrawn by the owner on 2026-12-21: after the start of the record a parent reaches such a state only by hand, and T25 already settles that. The paper reports these rows as repairs of a state older than the record.

## Verdicts
A row **conforms** when no check fails. A row that fails one or more **deviates** and is counted in each category it falls in (list: `DEVIATIONS` in `check.py`). The two limits at the end of a run and the missing derived row are counted per run, not per row. A row the rules do not decide is **not decided** and is counted apart; it is neither called conforming nor a deviation.

States outside the model are counted per card, not per row (the two readings above).

Moves by hand are reported apart as well: how many were found, put back, kept, frozen, and how the frozen ones ended. A move by hand is not a deviation of the agent: it is the case the model has rules for (T19–T25), and the counts show whether the record and the put-back followed them.

## Versions
The record starts under rules commit `7cc433d` (model v0.10). Three later commits in the period changed a guard: `136471e` (A-51 to A-54), `c9181c0` (every task scored; the last commit of that change is the pin of v0.11) and `e2762e3` (A-55 to A-57, v0.12). Each row is counted under the period its time falls in.

The relation of the table above is the same in all four periods: none of those changes added a state or a transition, and what they changed is not in a movement comment (whether scoring values were posted, whether a report was marked out of turn, which cards a chat compares before a pause or an archive). Should a later version change the relation itself, `RELATION` becomes one table per period.

**Rules commit `3cd1808` (2026-12-21 21:10 UTC) changed how the comment is written,** not a transition. The model's pin has not moved there yet (another branch is rerunning the model checks); the checker already applies it to rows written from that time on, as a fifth period:
- the actor is fixed on every row: a move by hand, not recorded; authority after asking or human only, the owner; a hand-in, a block or an unblock, who gave the signal; every other row, the agent;
- the authority recorded is the authority used: above the model's is no deviation, below it still is;
- a repair toward the merge (T17) is a "fusión" row from any open state, by the agent alone;
- "reanudación" is no longer a word of the comment;
- a block on the owner's word in a chat is first written as a comment on the issue, which is the signal: the signal check stays as it is.

Rows written before that commit are checked by the rules of their time: authority above the model's and a signal of another kind stay deviations there, and the actor is tested only on the four rows that had it fixed.

## What the check cannot see
- **Guards on data outside the comment:** the template, the scoring values, the acceptance criteria, whether a PR was merged by the bot, whether the owner's approval was recorded before a sensitive merge. A row can conform while one of these was missed. Rule misses noticed by other means are kept apart, outside this repo.
- **A move that left no trace at all:** a card moved by hand and moved back before the next run.
- **Whether a kept move by hand should have been put back:** the table of T22 needs the state of the code host.
- **Paused streams:** the promotion check counts every Ready task of the person; a task of a paused stream should not count. A deviation of that category needs a look by whoever holds the table.
- **Runs:** two chats in a row carry the same origin word and are taken as one run.
- **The record is written by the agent that is being checked.** Agreement between record and model shows that what was written is consistent, not that nothing else happened; the chain check and the moves by hand found are the part of the record the agent does not control (the card's state is read from the board).

## Points sent to the rules (2026-12-21; never resolved here)
Sent as a request to the rules repo; numbered A-58 to A-63 in `../model/ambiguities.md` (in this order). The owner decided the first five the same day and the rules were written in commit `3cd1808` (Versions, above); the sixth was left as it is (Readings).
1. **The actor word is fixed for four rows only** ("manual", "restauración", "derivada", the yes to a frozen card). For the others "who caused the move" can be read as the person who gave the signal or the agent that moved. The check tests the actor on the four and reports the words used on the others as counts.
2. **"reanudación" has no move:** on resume no card changes state (S4), and a comment is written only for a change of state. A row with it is counted in its own category.
3. **A repair toward the merge (T17) has no event word.** A "fusión" row from an open state other than InReview is counted as not decided.

4. **A move the agent may make alone, made on the owner's word in a chat.** The record writes it with the authority "after asking"; the model's column says agent alone. Counted as authority above the model's.
5. **A block on the owner's word in a chat has no signal on the code host,** and the model's T04 names a comment or a label. Counted as a signal of another kind.
6. **Parents found in Ready at the start of the record:** some were derived at the first check, some were not (the two readings above).

## Tests
`test_check.py`: made-up rows only; one or more tests per category, the two readings, the rules of `3cd1808`, and one that the output holds no id.
