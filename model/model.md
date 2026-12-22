# Formal model, v0.14 (model-checked: `../verification/`)

- **Extracted from:** the rules repo at commit `4d1fa90296736dc9efe10aa32080152ff703838f` (2026-12-22).
- **Source files and codes:** `B` = `playbook/board.md`, `H` = `playbook/handoff-review.md`, `K` = `playbook/blocked-tasks.md`, `C` = `conductor/capacity.md`, `L` = `conductor/lifecycle.md`; added in v0.2: `AF` = `playbook/ask-first.md`, `TT` = `playbook/task-template.md`, `CK` = `playbook/checks.md`, `SC` = `schedules/checks.md`, `RA` = root `AGENTS.md` (core rules only); added in v0.4, for structure only (attributes, guards, who decides, what is an output; no table value and no number): `TL` = `playbook/team-loop.md`, `TS` = `playbook/task-scores.md`, `FN` = `playbook/findings.md`, `HD` = `playbook/helpdesk.md`, `KP` = `playbook/kpis.md`, `AN` = `schedules/answers.md`, `GS` = `conductor/schedules.md`; added in v0.7, when the rule for moves by hand left the board file: `M` = `playbook/moves-by-hand.md`; added in v0.11, when three sections left `H` for files of their own, word for word: `BR` = `playbook/branches.md`, `RW` = `playbook/returned-work.md`, `CA` = `playbook/cancelling.md`. `B20` means line 20 of that file at the pinned commit.
- **Rule:** where the rules are ambiguous or contradict each other, the model does not choose. The point is marked `[A-nn]` and listed in `ambiguities.md`. Points A-01 to A-63 are decided and closed; a closed code is no longer marked in the tables. No point is open at this pin.

## 1. Vocabulary

| Term | Meaning |
|---|---|
| owner | the human with final authority |
| member | a human who executes tasks (the owner is also a member for the limits, B20, C9) |
| agent | the AI that runs the process; the only writer of the board (B12) |
| bot | the agent's identity on the code host; the only identity that can merge into the protected main branch (H15–16) |
| board | the task board: one card per task, one column per workflow state |
| host | the code host: issues, branches, pull requests (PRs), labels |
| stream | a body of work with one board and zero or more repos (B29); a stream that runs the team loop always has a repo (TL11) |
| team loop | a stream property: the periodic checks run on it and its tasks count for the limits (C14, SC10). The rules name two kinds of such streams, which differ only in outputs outside the model; both count (C14, since A-57 was decided), so the model has one property for both |
| check | a periodic run of the agent; a signal from a human changes nothing until a check handles it (B27) |
| run | a scheduled execution of the agent; the checks are the runs that compare each card with its movement comments (B47, SC17). A chat that is about to move a card makes the same comparison first, for that card and for every card of its person (M53). "At the end of every run" is where the invariants of section 6 are stated |
| signal | an act by a human on the host: a PR, a comment, a label |
| re-queued task | a task put back in Ready after it was started: returned, unblocked or pre-empted (B19, BR9) |
| movement comment | one dated line on the card for every change of its state, in fixed words: from, to, event, actor, authority, origin, signal; no task text and no names (B33–44) |
| move by hand | a change of a card's state made on the board by a human, with no movement comment; found at the next run, because the card then differs from the target of its latest movement comment (B47) |
| frozen | said of a card put in Cancelled by hand, until the owner answers: it is not final; it counts as open, in the state it came from, for everything except its own column; it is never assigned or started; signals on its issue are answered and move nothing (M45–46) |
| guard of the limit | the agent never moves a card to InProgress for a person who has another card InProgress: not in a run, not in a chat, not in a put-back. When a rule would send a card there, the returned-work rule places it instead (C10) |
| scored task | since 2026-12-18 every leaf task on a board (not a parent, not Cancelled), in every stream; its scoring block is set and posted by the agent (TS19, TT22) |
| output | something the agent writes that moves no card and changes no state: a finding, a score, a correction, a report, an answer (TS15) |
| out of turn | a PR or "done" comment made while the task was not the person's InProgress task; decided by when the report was made, not by where the card is at the check (H39, H43) |

**Authority** (claim 2) is about who decides, not who writes: the agent performs every board write and the bot every merge, so no transition is *performed* by a human. Actor (who writes) and authority (who decides) are separate columns.

| Code | Meaning |
|---|---|
| A | agent alone |
| Q | agent after asking the owner |
| H | human only: the decision is a human act; the agent can only record or execute it |

## 2. State variables (where the state lives)

| Variable | Domain | Lives on | Written by |
|---|---|---|---|
| `card(t)` | Backlog, Ready, InProgress, Blocked, InReview, Done, Cancelled, removed | board | agent only (B12). **The card is the state** (B27) |
| `assignee(t)` | a member, or none (optional in Backlog, B18) | board and issue | agent only (B12) |
| `templated(t)` | bool: description follows the task template | issue; card if the stream has no repo (B67, TT11) | agent |
| `issue(t)` | none, open, closed, closed-cancelled (closed with the cancel label) | host | anyone can close (H15); only the agent closes with the cancel label (H19) |
| `blockedLabel(t)` | bool; a signal, reconciled by the check (B27, K21) | host | counts only when set or removed by the assignee or the owner (K9); agent |
| `branch(t)` | none, exists, deleted | host | agent only (BR13) |
| `pr(t)` | none, open, merged, closed-unmerged | host | opened by member or agent (H24–25); merged by bot only (H16); closed unmerged by agent on cancel (CA9) |
| `doneSignal(t)` | bool: a valid "done" comment or an open PR by the member, not yet answered by a review | host | assignee (H28); consumed by the agent's review (H18, H38). May stay pending while the task is out of turn (H40–42) |
| `outOfTurn(t)` | bool: dated comment on the card and the issue; set once, never cleared; changes no state, only what reports count | board and host | agent, applying the owner's rule (H44) |
| `scoring(t)` | none, or a block: skill, optional new topic, complexity 1–5, expected hours, learning allowance, audience, the points line, rules version; plus `posted` (bool: the values are on record; until 2026-12-18 it was `confirmed`, the owner's confirmation) | issue, or the card while the task has no issue; for the owner's own tasks a private report, never the issue or card (TS19, TS23–38) | agent sets and posts the values, before the task is promoted to Ready or in the same step when it finds a task in Ready or InProgress without them; the owner may change any value at any time, recorded as a dated comment (TS23, TS27, AF15) |
| `moves(t)` | the ordered list of movement comments of the card (team streams, from the start of the record); every comment records a change of state except one, the owner's yes to a frozen card | board (B33) | whoever makes the move, in the same run: a scheduled run or a chat (B33, SC16) |
| `testsShown(t)` | bool: the "done" report shows the task's own tests done (scored tasks) | host | assignee (H22, FN67) |
| `rework(t)` | bool: dated comment marking a repair task; set once | board and host | agent (FN32) |
| `score(t)` | none, or one comment posted in the run that merges a scored task; never edited; corrections are new dated comments | host | agent (TS77–78, AF16) |
| `blockedFrom(t)` | Ready, InProgress or InReview: the state the task was blocked from | board comment | agent (K12) |
| `frozen(t)` | bool: the card was put in Cancelled by hand and the owner has not answered yet | board alone: the card is Cancelled and its record has a "manual" comment into Cancelled with no "cancelación" comment after it (M47) | set by a human's move by hand (T21, T24); cleared by the agent on the owner's yes, which it writes as a "cancelación" comment (M48), on his no (M49), or when another move by hand is kept (M50) |
| `sensitive(t)` | bool: client-facing, outside the team, or confidential | task text | agent classifies; owner approves (H45) |
| `approval(t)` | bool: comment on the PR recording the owner's approval, with date, where given and the commit approved (short hash): the one the agent named when it asked, the head of the PR then (since v0.14) | host | agent records; owner decides; a later push makes it lapse (H45) |
| `priority(t)` | includes "marked high by the owner" | board | owner decides; agent proposes (H48, AF19) |
| `parent(t)` | a task, or none (tree, B54) | board | agent (B59) |
| `level(t)` | N1, N2, N3 (label) | board | owner sets N1–N2 (B59) |
| `stream(s)` | proposed, active, paused, archived | rules repo registry (L10) | agent |
| `pausedAt(s)` | time of the last pause: the marker of the first check after a resume | rules repo and check logs (CK13) | agent |
| `teamLoop(s)`, `hasRepo(s)` | bool | rules repo registry | agent |

No variable lives in the agent's memory (claim 1; RA46).

## 3. Task states

Names in the rules: Backlog, Listo, En curso, Bloqueado, En revisión, Hecho, Cancelado (B16–24). A **leaf** is a task with no children; a **parent** is derived and has its own rule (T16).

| State | Meaning | issue | branch | pr | Limit |
|---|---|---|---|---|---|
| Backlog | next wave, not detailed; a card only (B18) | none; one exception: a card moved back to Backlog by hand keeps its issue, its branch and any open PR (M16, M27) | none (same exception) | none (same exception) | soft target of about 10 per stream, outside the invariants; flagged above 15 (B68) |
| Ready | fully written, waiting; every task has `scoring.posted` (B19, C13) | open | none if never started; exists if re-queued (BR9) | none, or open if returned or reported out of turn (H18, H40) | promotions only: none while the person holds 2 or more; re-queued tasks and tasks of a resumed stream sit above that with no fixed bound; above 3 the owner is told (B19, C13) |
| InProgress | being worked on (B20) | open | exists (BR9) | none, or open after a return (H18) | at most 1 per person (B20, C9) |
| Blocked | stopped by an outside dependency (B21); remembers `blockedFrom` (K12) | open, label set (K12) | as it was: none if blocked from never-started Ready, else exists (K16) | as it was | no cap and no stop; from the third per person the owner is told how many (K14, C15) |
| InReview | the person's InProgress task, reported done; agent reviewing (B22) | open | exists | open by the end of the run that moved the card (H38) | none (H35, C15) |
| Done | accepted (B23); PR merged by the bot (H15, H17) | closed | deleted (BR13) | merged | terminal (B28) |
| Cancelled | closed without doing it (B24) | closed-cancelled (CA9) | deleted (CA9) | none or closed-unmerged (CA9) | terminal (B28); a card put there by hand is `frozen`, not final, with its issue, branch and PR untouched, until the owner's yes (M45–48) |

A **parent** has three states only: Backlog, InProgress, Done (B62); see T16.

A stream with `hasRepo` = false never runs the team loop and runs a smaller machine (section 4b).

**Counting.** `InProgress(p)` and `ReadyPromoted(p)` count leaf tasks of person `p` over all streams with `teamLoop` and `stream` = active (C9, C13–14). Parents, Blocked and InReview tasks do not count (C9). A frozen card counts in the state it came from, except that one from InProgress does not hold the person and none is ever assigned or started (M46). The Ready queue is one per person across those streams (C12).

## 4. Task transitions

"Move" = the agent's board write at a check. In a team stream every transition that changes `card` also appends one movement comment to `moves(t)` in the same run, with its event, actor, authority, origin and signal (B33–44, SC16). Every transition has the implicit guard `stream(s)` = active; the pause itself is S3a–S3b. Signals on a paused stream stay on the host and change nothing (L33).

One change of `card` is not a transition of the agent: a **move by hand** (T21). It has no guard and no record when it happens; the next run, or a chat before it moves a card, records it (T19) and settles the state at once: the card is put back (T22, T25), or kept and completed (T23), or kept frozen (T24) (B47, M9, M53).

Every write of the agent into InProgress, whatever the transition, obeys the **guard of the limit** (C10): if the person has another card InProgress, the returned-work rule (R2, R3) places the card instead; within one run or chat, a move out of InProgress is written before a move into it.

| ID | From → To | Event | Guard | Actor | Auth. | Source |
|---|---|---|---|---|---|---|
| T01a | none → Backlog | agent adds one small N3 task | under an existing parent that is not Done; exactly one; reported in the log | agent | A | B60, B62, AF14 |
| T01b | none → Backlog | two or more tasks at once; any N1/N2 item; later work that belonged under a Done parent (goes under another open parent or a new one, linked to the finished one) | list proposed to the owner first; fits an existing stream (B63); parent is not Done (B62) | agent | Q | B59–60, B62–63, AF11–12, RA35 |
| T02 | Backlog → Ready | description completed | leaf task; `templated`; `scoring.posted`: the agent posts the values as it promotes (B61, TT9, C13); issue created, assigned, linked both ways (H11); the person holds fewer than 2 tasks in Ready, counting every Ready task of theirs in counted streams (B19, C13) | agent | A; order and priority Q (C16, AF19) | B19, B61, C13, TS23 |
| T03 | Ready → InProgress | check finds a person with nothing InProgress | `InProgress(p)` = 0; task is the top of the person's one queue across counted streams: re-queued first, then highest priority, earliest due date, never an N1/N2 parent (SC23). Blocked tasks never stop this (K14, C12); a task never waits for its scoring values: the agent posts missing ones in the same run, before the move (C11, TS27, SC22, SC23); a frozen card is not ready either (C12, M46) | agent; effect: branch `tarea/<N>-<slug>` from latest main on the first start only, written in the issue (BR9); the learning allowance of that day is written into the scoring block (TS60); if `doneSignal` is pending, T07c follows in the same run | A (AF13) | BR9, C9–12, K14, CK21, SC23 |
| T03b | (no move; output only) | a person has three or more Blocked, or more than 3 in Ready, or an empty Ready queue | — | agent tells the owner; an empty queue is the only stop | A | K14, C12, C15, B19, TS27, CK22, SC22, SC24 |
| T04 | Ready, InProgress or InReview → Blocked | signal: comment "blocked" with what and who, or label added | signal by the assignee or the owner (K9); clear (K18) | agent moves, sets label, records the reason and `blockedFrom`, answers, alerts owner; if from InProgress, then T03 for the person | A | K9–15 |
| T05 | Blocked → Ready (top) or InProgress | signal: comment "unblocked", or label removed | signal by the assignee or the owner; `blockedFrom` ≠ InReview; placement by the returned-work rule (R1–R3 below); under both guards of the place of writing: never a second InProgress (C10), never without scoring values, which the agent posts in the same step (C11, RW17, SC20) | agent moves, removes label; updates the branch if it has an open PR and no conflicts | A (AF18) | K17, RW17 |
| T05b | Blocked → InReview | same signal | `blockedFrom` = InReview | agent moves, removes label, and reviews at the same check; no new "done" comment needed | A | K17 |
| T06 | InProgress → Ready (top) | a returned or unblocked task of the same person goes first (R2) | that task was already marked high priority by the owner, or is linked to this one (same parent, or a recorded relation) | agent; this task keeps its branch | A, applying a rule; no judgement (RW9) | RW11, C18 |
| T07 | InProgress → InReview | (a) member opens a PR from the task branch; (b) valid "done" comment | the task is the person's InProgress task (H38); (a) PR matches the task by branch name; (b) by the assignee, whole task, scored task: `testsShown`; work is on the host (H27–31) | member signals; agent moves; in (b) the agent opens the PR in the same run (H38) | A | H24–32, H38 |
| T07b | (no move) | a PR or valid "done" comment for a task in Ready (a returned task included) or Blocked: work out of turn | the report was made while the task was not the person's InProgress task (H43). A report made in turn whose card left InProgress before the check (pre-empted in a chat, or moved by hand and kept) waits the same way but is not marked and keeps its credit | agent answers on that issue and names the current task; tells the owner in the log; sets `outOfTurn`; `doneSignal` stays pending; a PR the member opened stays open and unreviewed; for a comment the agent opens no PR now | A | H27, H39–41, H44 |
| T07c | InProgress → InReview | the task's turn has come (T03, T05 or R1) with `doneSignal` pending | `outOfTurn` | agent, in the same run, with no new signal; opens the PR on the member's behalf if none is open; review follows (T08–T10); on a failed review it is the person's current task | A | H42 |
| T07d | (no move) | "done" report on a scored task without its tests shown | scored task; not `testsShown` | agent asks on the issue; nothing is reviewed and no PR is opened; the card stays InProgress; recorded as a finding (output) | A | H30, FN68, SC18 |
| T08 | InReview → Done | review passes | every acceptance criterion met; `sensitive` = false | **bot**: merge, post the score comment (scored tasks), close issue with a comment linking the PR, card → Done, delete branch, all in the same run | A (AF12) | H17, BR13, H38 |
| T09 | InReview → Done | owner approves | criteria met; `sensitive` = true; `approval` recorded on the PR before the merge; the head of the PR is still the commit he approved | owner approves the commit the agent named; agent records; bot merges as in T08 | H | H45, TT27 |
| T09b | (no move) | a push to the PR of a sensitive task after the owner's approval (an update from `main` included) | `sensitive` = true; `approval` recorded; the head of the PR is not the commit approved | agent comments on the PR "Aprobación vencida: nuevo commit" with the hash, merges nothing (`approval` lapses), reviews the new commit and, if it passes, asks the owner again naming it; the card stays InReview | A | H45 |
| T10 | InReview → InProgress or Ready (top) | review fails | a criterion is not met | agent: issue comment with each finding and its type, and where the task goes: to InProgress, "fix it and comment when complete"; to Ready, "finish the current task first", with the warning that a "done" before its turn is out of turn; PR and issue stay open; same branch; placement by R1–R3; `doneSignal` cleared | A | H18, H38, RW9–15 |
| T10b | (no move) | push to a returned task's branch with no new "done" comment | — | none: a push alone does not ask for review | — | H18 |
| T11 | Backlog, Ready, InProgress, Blocked or InReview → Cancelled | owner decides not to do it | owner's confirmation | agent: closes an open PR unmerged with a comment, deletes the branch, closes the issue with the cancel label and a comment | Q (AF20) | B24, CA9 |
| T12 | (no board move) issue closed → open | someone other than the agent closes an issue with no merged PR | `pr` ≠ merged; issue not closed-cancelled | agent reopens with a comment | A | H19, SC19 |
| T13 | (no move) | unclear or invalid signal: partial "done", unclear "blocked", label set by someone else | — | agent asks on the issue; tells owner | A | K9, K18, H29 |
| T14a | none → Backlog | a member creates an issue; triage: makes sense | — | agent rewrites into the template, queues it, *proposes* a priority; owner confirms priority and order | A for the move; Q for priority | H48, AF15 |
| T14b | member's issue → closed-cancelled | triage: not needed | — | agent closes as a rejected suggestion with the cancel label and an explanation; tells owner | A | H19, H48 |
| T15 | Done → removed | pruning | N2 ancestor is Done; task is Done with an issue closed by a merged PR; task is not N1/N2 | agent; first writes count and issue numbers on the N2 item and copies each card's movement lines to its issue | A | B70, RA36 |
| T16 | parent follows children | a child changes state | Backlog (never Ready, no issue) until the first child goes InProgress; then InProgress until every child is Done or Cancelled, a frozen child counting as open; then Done; all children Cancelled → ask the owner | agent (derived); no PR, no branch, no limits; each change appends a movement comment with event "derivada", actor agent, authority agent alone, signal the child's card, in the run of the child's move that causes it; a parent above it that changes too gets its own | A; Q when all Cancelled | B62, SC24 |
| T17 | (repair) | check finds `pr` = merged with issue open or card not Done | — | agent closes the issue, moves the card: repair toward the merge; its movement comment has the event "fusión" | A | H17, B48, CK19, SC19 |
| T18 | (reconcile) | check finds label and card disagreeing on Blocked, with no valid signal pending | — | agent brings the label in line with the card | A | B27, K21 |
| T19 | (record) | a run, or a chat before it moves a card, finds a card whose state differs from the target of its latest movement comment: a move by hand (T21) | team stream. A run looks among the open cards changed since the last run and, by id and state only, the cards that reached Done or Cancelled since then; a chat looks at the card it will move, at every card of its person on the counted boards, and at every parent above a card it will move or settle, up to the top | agent appends a movement comment with event "manual", actor not recorded, authority human only; when several are found, every "manual" comment is written first. The cards are then settled in a fixed order: (i) the conditions that depend on the card alone (T22 cases 1, 3, 4, 5, 6, 7) and parents (T25); (ii) the limit (T22 case 2), per person, on the result; (iii) the kept cards are completed (T23, T24). Steps i and ii are decided first and the moves written after, those out of InProgress before those into it. The owner is told of every move by hand, in the log and the alert or in the chat: card, from → to, what was done, what the agent still needs from him | A (AF23 for a chat) | B47, M9, M53, M56–61, M67, CK14, SC17, SC31–32 |
| T20 | (record only) | first run after the record starts | open card outside Backlog with no movement comment; a card found in Cancelled got the line too and counted as frozen until the owner's answer | agent appends a "start of record" line with the current state | A | B49, SC17 |
| T21 | any state → any other state | a human moves the card on the board, between two runs | none: no guard, no signal and no movement comment; the state is unsettled until the next run (T19) | not recorded: someone with write access to the board, which members do not have (B11) | H | B12, B47 |
| T22 | target → source of the "manual" comment (put back) | T19 finds that the new state lacks something that only a person or the merge can give (the table of what each state needs) | seven cases follow from the table: (1) the card is Done and `pr` was not merged by the bot; (2) the card is InProgress and the person has another card InProgress: of the person's InProgress cards, those moved there by hand go back and one that was not stays (a card put back to InProgress under another case was not); when all of them were moved there by hand and there are two or more, all go back and the normal assignment (T03) picks the next task; (3) the card was taken out of Done or out of a final Cancelled; (4) none since 2026-12-18: an InProgress card without scoring values is completed, not put back (T23); the number is kept; (5) the card is InReview with nothing to review: no PR and no valid "done" comment made while it was the person's InProgress task; (6) the card is Ready, InProgress, InReview or Blocked and has no assignee; (7) the card is Blocked and came straight from Backlog. Not applied to parents (T25) | agent; a second movement comment with event "restauración", actor agent, authority agent alone, no signal. One exception, the guard of the limit: when the source is InProgress and the person has another card InProgress that was not moved there by hand, the returned-work rule places the card instead (R2, R3). Nothing else follows from a move that was put back: no score, no issue closed, no branch created or deleted, no email. The owner gets what the move was meant for by saying it in a chat; the agent then makes the move with its record | A (AF22) | M12–23, M29–36, M39–41, M58, M67, C10, H17, K20, TS27, AF22 |
| T23 | (no move: kept and completed) | T19 finds a move by hand whose new state has everything that must already be there, and whose target is not Cancelled | — | agent gives alone, in the same run or chat, what the normal move would have set; from then on the card is any card in its new state. **Ready** (needs an assignee): issue and template at the template check; scoring values, set and posted by the agent. **InProgress** (needs an assignee and no other InProgress card of the person): the start step: scoring values if missing, with the clock counting from their posting; template check, issue, branch from the latest main if it has none, the learning allowance of that day, next-task email; the scoring clock starts at the time of the "manual" comment. **InReview** (needs an assignee and a report): the PR if none is open, then the review in that run (T08–T10). **Blocked** (needs an assignee, and to come from Ready, InProgress or InReview): the label, a card comment with `blockedFrom` and "reason pending", T03 for the person if it was InProgress; the agent asks the owner what blocks it and who resolves it and records his answer. **Backlog** (needs nothing): the card keeps its issue, its branch and any open PR; T03 for the person if it was InProgress | A (AF22) | M12–22, M25–27, K20, TS27, TS53, SC22, AF22 |
| T24 | (kept, frozen) | T19 finds a card moved by hand into Cancelled from an open state (out of Done is case 3 of T22) | — | `frozen`: the card stays Cancelled but is not final and counts as open in the state it came from; issue, branch and any PR stay as they are; signals on its issue are answered and move nothing; it is never assigned or started; T03 for the person if it was InProgress. The agent asks the owner. **Yes** → the agent finishes the cancellation as in T11 and writes a comment Cancelled → Cancelled with event "cancelación", actor owner, authority agent after asking: the one movement comment with no change of column; the card is final from then on. **No** → the card leaves Cancelled with a "restauración" comment and goes to the state it came from, under the guard of the limit; the agent says on the issue where the task is now. **Moved again by hand while frozen:** it is not final, so not case 3; it gets a new "manual" comment and the table decides: kept, the question lapses and the owner is told; put back, it returns to Cancelled and is still frozen | Q (AF20) | M44–50, B33, C10, CA9 |
| T25 | parent: found state → source of the "manual" comment, then the derived state | T19 finds a parent whose state differs from the target of its latest movement comment | the card is a parent; the table of T22 is not applied to it; a parent that is Done by derivation has no PR and is not case 1 | agent; the "manual" comment, then a "restauración" comment back to the source of that comment, like any card; when that state is not the one derived from its children, a "derivada" comment then moves it there, in the same run or chat (T16). In a chat the parent is settled before the child's move | A | M53, M64, H17, B62 |

**Returned-work rule** (RW7–17), used by T05 and T10; the agent applies it and does not judge priority:

| Case | Condition | Effect |
|---|---|---|
| R1 | the person has nothing InProgress | the task goes InProgress |
| R2 "first" | the owner already marked the task high priority, or it is linked to the person's current task | the task takes InProgress; the current task goes to the top of Ready (T06) |
| R3 "next" | every other case, and in doubt | top of Ready, above the promotion limit if needed; in doubt the agent also tells the owner |

## 4b. Streams with no code repo

A smaller machine (B29, B67, TT11). Such a stream never runs the team loop: its tasks are the owner's alone and count for nobody's limits (TL11, C14). There is no issue, branch, PR or label, and InReview is not used. The owner is the only person and the only signal source: each signal ("done", "blocked", "unblocked") is the owner's own word in a chat, recorded by the agent as a dated comment on the card.

| ID | From → To | Event | Actor | Auth. | Source |
|---|---|---|---|---|---|
| N1 | Backlog → Ready → InProgress | as T02 and T03, with the full text on the card and no issue or branch | agent | A | B29, B67 |
| N2 | Ready or InProgress → Blocked; Blocked → Ready or InProgress | the owner says so | agent records a dated card comment and moves | H | B29 |
| N3 | InProgress → Done | the owner confirms | agent records a dated card comment and moves | H | B29 |
| N4 | open state → Cancelled | the owner confirms | agent | Q | B24 |

## 5. Stream lifecycle

Seven moves; **every one asks the owner first** (L10, AF11, AF14). Pausing is one move in two steps (S3a, S3b).

| ID | From → To | Guard and effect | Actor | Auth. | Source |
|---|---|---|---|---|---|
| S1 | none → proposed | owner agrees to record an idea; a folder and a registry line, nothing set up | agent | Q | L14 |
| S2 | proposed → active | creation steps complete: name, goal, owner room, people, repos, board agreed; template copied; board and repo created or linked; registry line, routing row, links | agent | Q | L15, L37–41 |
| S3a | active, final review pass | the owner confirms the pause. First the chat makes the by-hand comparison for every card of the stream (the open cards, and those that reached Done or Cancelled since its cards were last compared) and settles what it finds as a run would (L25). Then every InReview task is reviewed before the state changes: passes → merged, Done (T08); fails → top of the person's Ready, keeping branch and open PR, findings on the issue right away; `sensitive` → the owner approves (T09) or returns it as part of confirming the pause. Every frozen card is answered the same way, yes or no, so that none stays frozen through a pause | agent; owner for sensitive tasks | Q; H for sensitive tasks | L24–31, M53 |
| S3b | active → paused | guard: no task InReview. Effect: InProgress tasks → top of Ready keeping their branches; Blocked tasks stay Blocked; registry set to paused; `pausedAt` recorded. From here: no checks, no assignments, tasks count for nobody's limits | agent | Q | L17, L22, L31 |
| S4 | paused → active | work resumes. Effect: its tasks count again; a person may hold more than 2 in Ready (temporary excess, nothing goes back to Backlog, no promotion until back to 2); the first check uses `pausedAt` as its marker, so every signal left during the pause is handled then | agent | Q | L18, L35, CK13, SC10 |
| S5 | active or paused → archived | no open tasks: each remaining one first finished, cancelled or moved, with the owner's confirmation; the by-hand comparison comes first, for a paused stream too: a card put in Done or Cancelled by hand is settled before the tasks are counted, and the stream is archived only if none is open afterwards (L62). In a paused stream the comparison settles only the cards found in Done or Cancelled; the others are left, with no movement comment, for the first check after a resume (L63). Effect: registry, final summary, links removed; nothing deleted | agent | Q | L19, L61–64 |
| S6 | proposed → archived | the idea is dropped | agent | Q | L16 |
| S7 | archived → active | reopened | agent | Q | L20 |

Outside the state graph (unchanged from v0.1): a stream gains a section when its folder passes about 15 files or an area has its own people, repos, deadlines or rules, at most one level, proposed by the agent (Q; L52–55); when a phase closes its notes are rolled into one archive summary (L57–59).

## 5b. Outputs and signals outside the task machine

None of these moves a card or changes a state variable of sections 2 to 5 (TS15). They are listed because they are written on the same systems and by the same runs.

| ID | What | When | Actor | Auth. | Source |
|---|---|---|---|---|---|
| O1 | finding: a typed record on the task's issue (four types) | at a review, or at any time after the merge | agent | A | H38, FN13–23 |
| O2 | score comment on the issue | in the run that merges a scored task | agent | A (AF16) | H17, TS77 |
| O3 | correction: a new dated comment with the old and new value; the first comment is never edited | a finding after the merge, a settled disagreement, a mistake of the agent | agent; owner where the record cannot settle it | A or H | TS78, FN34, FN74 |
| O4 | repair task: a new, ordinary task linked to the finished one (T01), marked `rework` | a mistake found after the merge; Done stays final | agent | as T01 | CA10, FN32 |
| O5 | marking a false report deliberate, and a penalty | the owner's call each time (a mistake the member reports first carries no charge: a rule, not a call, FN46) | agent records | H (AF16) | FN41, FN71 |
| O6 | monthly report, computed from the board and the host only | last calendar day of the month, after the last check; reads only | agent | A | KP23–27, TS14 |
| O7 | helpdesk issue (question, suggestion, own mistake, mistake, disagreement): not a task, no card, no branch, no limits | opened by a member | member signals; agent answers alone or passes it to the owner | A, or H for the cases in HD30–35 | HD13–15, HD26–36 |
| O8 | answers run: answers questions only, every 30 minutes in working hours; leaves every state-changing signal ("done", PR, block, unblock, label, closed issue) to the checks | between checks | agent | A | AN9, AN17–19, AN22 |

## 6. Invariants

Enforcement (claim 3): **S** = enforced by a system setting, the agent cannot break it; **G** = guarded by the agent before a move; **R** = restored by the agent at the next check (holds eventually, not always).

| ID | Invariant | Enf. | Source | Open |
|---|---|---|---|---|
| I01 | For every person, over all counted streams, at most 1 leaf task is InProgress, at the end of every run | G: the guard of the limit at every write of the agent into InProgress (I43); R in the finding run or chat for moves by hand (T22 case 2, in the order of T19) | B20, C9, C10, C14, BR9, M18, M40, M58, M61 | |
| I02 | A promotion Backlog → Ready (T02) fires only when the person holds fewer than 2 tasks in Ready. The size of Ready itself has no bound: re-queued tasks and tasks of a resumed stream may exceed 2 | G | B19, C13, L35 | |
| I03 | *(dropped in v0.2)* The Backlog target of about 10 is soft and outside the invariants. Kept as outputs: a Backlog above 15, a person with more than 3 in Ready, or with three or more Blocked, is reported at the next check | R | B19, B68, CK22 | |
| I04 | **Lock:** every task that counts for a limit lives in a stream with a repo; there, at the end of every run, a leaf `card` = Done implies `pr` = merged, and the merge was done by the bot | S for the merge (H16); G for the agent's card moves; R in the finding run for a card put in Done by hand (T22, case 1) | H15–17, TL11, C14, M21, M30 | |
| I04b | In a stream with no repo, `card` = Done implies a dated comment on the card recording the owner's confirmation; no task is ever InReview there, and the stream never has `teamLoop` | G | B29, TL11 | |
| I04c | A parent is Done only by T16; it has no PR, no branch and no issue requirement, and is never Ready. No task is created under a Done parent | G | B62 | |
| I05 | `pr` = merged implies, by the end of the next check at the latest, `issue` = closed and `card` = Done. While they disagree, the merge defines done | R | H17, CK19 | |
| I06 | `issue` = closed implies `pr` = merged, or the issue is closed-cancelled by the agent | R | H19 | |
| I07 | The main branch changes only by a bot merge of a PR | S | H16 | |
| I08 | Members cannot write the board; only the agent changes tasks, assignees, comments and cards. A move made by hand (T21) is found at the next run, or by a chat before it moves a card of that person, recorded (T19) and settled at once: put back (T22, T25), kept and completed (T23) or kept frozen (T24) | S for members (read-only sharing); R for a move by hand | B11–12, B47, M9, M53 | |
| I09 | `branch` exists exactly when the task has been InProgress at least once and is not Done or Cancelled; a frozen card keeps its branch until the owner's yes (T24) | G; R in the finding run for a card kept in InProgress by hand (T23) | BR9, BR13, M18, M45 | |
| I10 | At most one branch per task; only the agent creates or deletes task branches | G (not a system lock) | BR10, BR13 | |
| I11 | Per person, at most one branch whose task is InProgress; other existing branches belong to tasks that are InReview, Blocked or re-queued in Ready (the three exceptions) | G | BR9, BR11, K16 | |
| I12 | Ready, InProgress, Blocked or InReview implies `templated`, an open issue, an assignee, and links both ways (streams with a repo); a card moved by hand into one of them with no assignee is put back (T22, case 6). Backlog implies no issue, except for a card moved back to Backlog by hand, which keeps its issue (T23) | G; R in the finding run for a move by hand | B18–19, B61, H11, SC22, M16–20, M35 | |
| I13 | Blocked implies, after the check that moved it, `blockedLabel` and a board comment with what blocks it and who resolves it; for a card put in Blocked by hand the comment says "reason pending" until the owner answers (T23). The card is the state; the label follows | R | B21, B27, K12, K20, K21, M20 | |
| I14 | InReview implies, by the end of the run that moved the card or found it moved by hand, an open PR from the task branch | G; R in the finding run for a card kept in InReview by hand (T23) | B22, H38, M19, M34 | |
| I15 | `sensitive` and `pr` = merged implies `approval` was recorded on the PR before the merge | G | H45 | |
| I16 | `card` = Cancelled and not `frozen` implies the owner confirmed; then `pr` ≠ merged, `branch` = deleted, `issue` = closed-cancelled. A frozen card has none of this until the owner's yes (T24) | G | B24, M44–48, CA9 | |
| I17 | A parent is Backlog until its first child's start, InProgress from then until every child is Done or Cancelled (a frozen child counts as open), and then Done; a parent found moved by hand is put back to its recorded state and then derived again, in the same run or chat (T25) | R | B62, M46, M64 | |
| I18 | A task is removed only if Done, with an issue closed by a merged PR, under a Done N2 ancestor; N1 and N2 items are never removed | G | B70 | |
| I19 | A stream's state changes only along S1–S7, each with the owner's agreement. `archived` is entered only with zero open tasks, counted after the by-hand comparison of every card of the stream; a frozen card is open | G | L10–20, L25, L30, L62–63 | |
| I20 | Progress: after a check, no person has `InProgress` = 0 while their Ready queue (one queue across counted streams) holds a task that can start; the scoring values never stop a task (C11). Blocked tasks are no exception; an empty queue is the only stop | R | C12, K14, TS27, CK21, SC23 | |
| I21 | Progress: every valid signal on an active stream is handled at the next check, and changes nothing before it. A signal on a paused stream is handled at the first check after the resume | R | B27, CK13, CK19–20, L33 | |
| I22 | *(v0.2)* Done and Cancelled are terminal at the end of every run, a frozen card excepted (it is not final until the owner's yes, T24): no transition of the agent leaves them except pruning (T15); a card taken out of them by hand is put back in the run that finds it (T22, case 3) | G for the agent's moves; R in the finding run for a move by hand | B28, M23, M32, M45–50, CA10 | |
| I23 | *(v0.2)* InReview has one source for a new signal: InProgress (T07). The only other entries carry an earlier report: T07c (pending out-of-turn signal, at the task's turn), T05b (blocked from InReview) and a card kept in InReview by hand, which stays only with a report to review (T23; without one it is put back, T22 case 5). A returned task is reviewed again only after a new valid "done" comment, made while it is the person's InProgress task | G; R in the finding run for a move by hand | H18, H38–42, K17, M19, M34 | |
| I24 | *(v0.2)* A paused stream has no task InProgress or InReview and no frozen card: every open task is Backlog, Ready or Blocked; its tasks count for nobody's limits | G | L22, L26–31, C14 | |
| I25 | *(v0.2)* A label change by anyone other than the assignee or the owner moves nothing | G | K9 | |
| I26 | *(v0.3)* `outOfTurn` is set only by T07b and never cleared; it changes no state and no guard | G | H44 | |
| I27 | *(v0.3)* Blocked implies `blockedFrom` is recorded, and it is Ready, InProgress or InReview (for a card blocked by hand: the source of its "manual" comment; from Backlog it is put back, T22 case 7); unblocking returns to InReview exactly when `blockedFrom` = InReview | G; R in the finding run for a move by hand | K12, K17, K20, M20, M36 | |
| I28 | *(v0.4)* A PR is opened on a member's behalf only for the person's InProgress task (T07, T07c) | G | H27, H40, H42 | |
| I29 | *(v0.4)* A scored task enters InReview on a new signal only with `testsShown` | G | H30, FN68 | |
| I30 | *(v0.4; rewritten in v0.11)* No task goes InProgress without its scoring values posted, whichever way it gets there: the agent posts missing ones before the move, at the promotion, the assignment, a put-back, the returned-work rule, a chat, and when it finds a card in Ready or InProgress by hand (T23). So at the end of every run, and after every step of the agent that moves a card to InProgress, the task has them. The values never put a card back and never leave a person idle. (Until 2026-12-18: the owner confirmed the values, and a task to be scored waited for him.) | G | B19, C11, C13, TS23, TS27, M17, M18, M33 | |
| I31 | *(v0.4)* Outputs (O1–O3, O5–O8) change no state variable of a task or a stream; a repair (O4) enters only as a new task | G | TS15, HD15, CA10 | |
| I32 | *(v0.4)* `score` exists exactly for scored tasks that are Done by a merge; it is posted in the merging run and never edited | G | H17, TS77–78 | |
| I33 | *(v0.4)* The answers run performs no transition: it never reviews, merges, opens a PR, moves a card, assigns, or creates or deletes a branch | G | AN19, AN22 | |
| I34 | *(v0.4)* No two scheduled runs start less than 30 minutes apart, so runs of the agent do not overlap | G | GS32 | |
| I35 | *(v0.5)* In a team stream, every change of `card` appends exactly one movement comment in the same run, a parent's derived change included (event "derivada"); one more comment records no change of column, the owner's yes to a frozen card. After each run the target of the latest movement comment equals `card` | G for the agent's moves; R for moves by hand | B33, B47, B62, M39, M48, SC16–17, SC24 | |
| I36 | *(v0.5)* A movement comment carries no task text and no names; its event, actor and authority come from fixed word lists; the actor is fixed by the event and the authority, and the authority recorded is the one used, never less than the move needs | G | B35–42 | |
| I37 | *(v0.5)* Movement comments are never lost: before a card is pruned its lines are copied to its issue | G | B50, B70 | |
| I38 | *(v0.6)* Every "restauración" comment follows a "manual" comment on the same card, in the run or chat that recorded the move or, for a frozen card, after the owner's no. It returns the card to the source of that comment, a parent included (T25), with one exception: under the guard of the limit, when the source is InProgress and the person has another card InProgress that was not moved there by hand, the returned-work rule places the card (T22, T24). A move that was put back has no other effect: no score, no issue closed, no branch created or deleted, no email | G | M39–41, M49, M64, C10 | |
| I39 | *(v0.6)* The owner is told of every move by hand, put back or kept, in the log and the alert of the run that finds it or in the chat that finds it, with what the agent still needs from him | G | M67, SC31–32 | |
| I40 | *(v0.7)* A frozen card moves on no signal and is never assigned or started. It stops being frozen only by the owner's yes (a "cancelación" comment; final from then on), by his no (put back, under the guard), or by another move by hand that is kept | G | M45–50, C12, CA9 | |
| I41 | *(v0.7)* The table of what each state needs is the rule for a card moved by hand: it is kept when everything that only a person or the merge can give is already there, and the agent then gives the rest alone in the same run or chat; otherwise it is put back. The seven cases of T22 follow from the table | R in the finding run or chat | M12–23, M29–36 | |
| I42 | *(v0.8)* `frozen` is read from the card alone (a "manual" comment into Cancelled with no "cancelación" comment after it). A frozen card counts as open, in the state it came from, for its parent, for pausing and archiving its stream, for pruning and for the counts and warnings of the checks | G | M46–47, B62, L30, L62, SC24 | |
| I43 | *(v0.8)* **Guard of the limit:** no write of the agent moves a card into InProgress for a person who has another card InProgress, in a run, in a chat or in a put-back; within one run or chat, moves out of InProgress are written before moves into it. A card put in InProgress by hand counts only once the comparison has settled it | G | C10, M40, M61 | |
| I44 | *(new)* A "derivada" comment is never written on a parent whose state differs from its latest movement comment, in a run or in a chat: a parent found moved by hand is settled first (T25) | G | M53, M64, B62 | |
| I45 | *(new in v0.11)* `outOfTurn` is set only for a report made while the task was not the person's InProgress task; a report made in turn is never marked, wherever its card is at the check | G | H43, SC18 | |
| I46 | *(new in v0.14)* A sensitive task is merged only at the commit the owner approved: `pr` = merged implies the head of the PR at the merge is the commit named in his approval | G | H45 | |

**"At the end of every run" (claim 3).** I01, I04, I22 and I30 do not hold at every instant. Between a move by hand and the next run a card can sit in a state that no rule put it in (B47: the move happened after the previous run); the run that finds it, or a chat before it moves a card of that person (M53), puts it back whenever the new state lacks what only a person or the merge can give (M12), in a fixed order, so that the agent never writes a second InProgress and each person has at most one card InProgress at the end of every run, whatever was moved by hand, in a chat or in whatever order (M56–61, C10). A paused stream has no checks (CK13), so there the gap lasts until the first check after the resume. For the lock this means: a Done that no merge made is a recorded deviation, undone by the next run, and "the merge is the lock" is claimed as "always, at the end of every run of the agent", with the gap between runs stated. Decision records in the rules repo: `conductor/decisions/20261214-rule-points-v05.md`, `20261214-rule-points-v06.md`, `20261214-rule-points-v07.md` in the same folder.
