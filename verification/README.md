# Verification (phase 2)

Model-checks the invariants of `../model/model.md` (v0.14, rules pin `4d1fa90`). Design: `design.md`. Results: `results/checks.txt`, `results/cross-check.txt`.

**State (2026-12-21): the four slices are built, checked and cross-checked, and no point is open.** The author accepted the phase on 2026-12-21 with three points open, A-55 to A-57; the owner decided them the same day (option (a) each, `../model/ambiguities.md`) and the pin moved to the rules commit that writes them. The main checks now run the rules as written:
- **A-55:** the rules say only the rule of 2026-12-18 (the agent sets and posts the values; nothing waits). The guard of 2026-12-15 is kept as the earlier reading and still checked on three worlds.
- **A-56:** before archiving a paused stream only the cards found in Done or Cancelled are settled. This is the reading the main checks already ran; the switch `ArchivePausedOn` is now a rule, and the rules before the decision are two mutants that must break the limit (I01).
- **A-57:** every stream on which the checks run counts for the limits. The model already had one property for both kinds of stream; nothing was encoded.

**2026-12-21, later:** the pin moved to `3cd1808` (model v0.13; the rule changes since `e2762e3` are words of comments, scores in hours and the task gate, and no action or invariant changed), and the rules' control room's draft "an approval names the commit it approves" was checked behind a switch, with a new property I46 (section Draft of 2026-12-21, below). The main checks still run the rules as written.

**2026-12-22:** the draft became a rule (rules commit `4d1fa90`, the owner's OK of the wording with the two changes the check suggested: an update from `main` lapses the approval too, and the agent reviews the new commit before it asks again). The pin moved there (model v0.14): `CommitOn` is TRUE in every main check, I46 is an invariant of every main check, and the two worlds with pushes are main checks (13 in all; section The approval names the commit, below).

The cross-check with the second engine was done at v0.11 for short sequences (at most 8 steps, the smaller worlds; see below): the two engines agree wherever the second one finished. The rules the main checks run did not change in v0.12 or v0.13, so it was not rerun; at v0.14 the change acts only in the worlds with pushes, which are larger than the second engine can hold.

## How to rerun
```
./run-all.sh          # every check, about three hours on 4 cores; writes results/checks.txt
PART=1 ./run-all.sh; PART=2 ./run-all.sh --reuse; PART=3 ./run-all.sh --reuse; PART=4 ./run-all.sh --reuse   # the same, in four parts
./run.sh blocks.cfg   # one configuration
./apalache.sh         # the cross-check with the second engine, after the checks above; writes results/cross-check.txt
```
Needs Java 11 or later and network access for the first run (the checker is downloaded into `.tools/`, which is not committed). The exit code is 0 only when the main checks pass, every action of the specification is taken in at least one of them, every mutant violates the property it must violate, the liveness properties hold and their mutants fail, and every open point behaves as recorded.

## Files
| File | What |
|---|---|
| `TaskMachine.tla` | the specification; every action and invariant carries its model ID in a comment |
| `MC.tla` | the checked worlds: who owns which task, which is scored, sensitive, high priority or a parent, and which stream it is in |
| `mkcfg.py` | writes every configuration below from one list of switches |
| `slice1-small-h1.cfg`, `slice1-small-nochat.cfg`, `slice1-small.cfg`, `family.cfg` | main checks of slices 1 and 2 (moves by hand, chats, parents) |
| `blocks.cfg`, `turn.cfg`, `first.cfg`, `approval.cfg`, `repair.cfg` | main checks of slice 3, one small world per feature |
| `life.cfg`, `archive.cfg` | main checks of slice 4 |
| `approval-push.cfg`, `life-push.cfg` | main checks of the approval that names the commit (v0.14): the approval world and the life world, with pushes |
| `slice1.cfg` | the full world of the first plan; used for random traces only |
| `mutants/*.cfg` | one rule switched off each; must fail |
| `live/*.cfg` | the liveness check and its three mutants |
| `open/*.cfg` | the earlier reading of a decided point and drafts of rules: the rules as written, and the other reading or the draft |
| `questions/*.cfg` | one rule switched off, to see whether it is needed; the outcome is recorded |
| `run.sh`, `run-all.sh`, `summarize.py` | runner and summary |
| `mkapa.py`, `apalache.sh` | the cross-check: a typed copy of the specification for the second engine, its runner and its summary |

## What the checker explores
- **A run of the agent** is a fixed sequence: find the moves by hand and settle them (T19, T22, T23, T24); repair a merged PR whose card or issue lags and reopen an issue closed with no merge (T17, T12); the owner's answers to frozen cards; confirmed cancellations (T11); reviews (T07 to T10, with T07b, T07c, T07d); block and unblock signals and the label (T04, T05, T05b, T18); at most one promotion (T02); assignments (T03). Whenever a task is in Ready or InProgress at the end of a step of the agent that handled it, its scoring values are posted (T02, T03, T22 case 4).
- **Parents** follow their children at the end of every run and of every chat (T16); a parent found moved by hand goes back to its recorded state (T25).
- **A chat** in which the owner asks the agent to start a task: the chat first compares that card, every card of its person and the parents above, and settles what it finds (M53), then starts the task under the guard of the limit, first only on the owner's word (C10).
- **The life of a stream** (S1 to S7), each move a step of a chat when the owner agrees. Pausing compares every card of the stream and settles what it finds (A-53), answers every InReview task and every frozen card (S3a), then moves the InProgress tasks to Ready and changes the state (S3b). Archiving compares first too, and archives only if no task is open afterwards (A-54; for a paused stream it settles only the cards found in Done or Cancelled, A-56). Only the tasks of an active stream count, are checked and are moved by the agent.
- **Humans act between runs and chats,** each kind only in the worlds that name it: a move by hand of any card to any state (T21); a "done" report, for the InProgress task or out of turn, with or without the tests; the owner confirming a cancellation, answering a frozen card, approving a sensitive task; a valid "blocked" or "unblocked" signal; a label changed by someone else; an issue closed by someone; and one fault, a run that stops right after a merge.
- **Invariants are stated at the end of every run,** for the tasks of active streams. The guard of the limit (I43) and the other step properties are checked at every step of the agent.

## Bounds and assumptions
- **Every main check is exhaustive** for its world: the checker visits every state that world can reach. No world contains every feature at once: the features are checked one or two at a time, each with moves by hand, and a fault that needs three features together would not be found.
- **Worlds.** Slices 1 and 2: three tasks, two of one person, one of them scored, the third with no assignee; the parent world: a parent and its two children. Slices 3 and 4: two tasks of one person, one of them scored; in the worlds that say so one is sensitive or marked high priority; one stream or two.

| Check | What humans can do beside moves by hand | Moves by hand between runs | Distinct states |
|---|---|---|---|
| `slice1-small-h1` | start a task in a chat | 1 | 1,228,518 |
| `family` | start a task in a chat | 2 | 1,149,523 |
| `slice1-small-nochat` | nothing else | 2 | 8,387,920 |
| `slice1-small` | start a task in a chat | 2 | 10,469,553 |
| `blocks` | signal blocked and unblocked; change a label (someone else) | 1 | 1,237,473 |
| `turn` | report out of turn; report without the tests; signal blocked and unblocked | 1 | 3,624,697 |
| `first` | signal blocked and unblocked; start a task in a chat | 1 | 334,485 |
| `approval` | approve a sensitive task; signal blocked and unblocked | 1 | 541,799 |
| `repair` | close an issue; (fault) a run stops after a merge | 1 | 395,434 |
| `life` | agree to the moves of a stream; approve a sensitive task | 1 | 1,636,795 |
| `archive` | agree to the moves of a stream | 1 | 4,046,586 |

- **Liveness:** block world without the label and without chats, at most one move by hand between runs, 319,916 distinct states; exhaustive. Fairness is asked of the agent only: its runs happen and go on. Nothing is asked of the humans.
- **Full world of the first plan** (four tasks, two people, chats, no signals): sampled with 240,000 random traces of 80 steps, no invariant violated. Evidence, not proof.
- **Sequences.** The checker searches breadth first, so the sequence it reports for a violation is short; with two workers it is not guaranteed to be the shortest. The liveness sequences are not short.
- **Assumptions, not checked** (a system enforces them, or the model takes them as given): only the bot merges; members cannot write the board; runs of the agent do not overlap; no human acts while a run or a chat is in progress; a signal counted as valid was made by the assignee or the owner. A settling is one step: the order of its single writes (out of InProgress before into it) is not represented, and the same holds for a task that goes first (the current task leaves InProgress in the same step).

## Result per invariant
Every line holds in the main checks. "Step" marks a property of every step of the agent; the others are stated at the end of every run.

| Invariant | Mutant that breaks it |
|---|---|
| I01 at most one InProgress per person | limit off; "before archiving a paused stream only Done or Cancelled is settled" off (in one stream, and with the person's other task in a second stream) |
| I04 the lock: Done implies merged | case 1 off |
| I05 a merged PR implies the card in Done and the issue closed, after the next run | repair off |
| I06 a closed issue implies a merge or a cancelling the agent carried out | reopening off |
| I12 an assignee outside Backlog (that part only) | case 6 off |
| I13 the label and the card agree on Blocked | the label reconciliation off |
| I15 a sensitive task is merged only with the owner's approval on record (at every state) | approval off |
| I46 (since v0.14) a sensitive task is merged only at the commit the owner approved (at every state) | the rules before `4d1fa90`, with pushes; the rule without its guard on the merge |
| I16 a final Cancelled implies the owner confirmed | freezing off |
| I17, I04c a parent is in its derived state, never Ready, Done exactly when its children are closed | derivation off |
| I19 (step) a stream moves only along S1 to S7; archived only when every task is Done by a merge or Cancelled with the owner's word | the archive guard off; the comparison before archiving off |
| I20 nobody idle while a task of theirs can start; as liveness: `Progress` | progress off (both forms) |
| I21 no valid signal left unhandled by a run; as liveness: `Handled` | signal handling off (both forms) |
| I22 Done and a final Cancelled are terminal, for parents too | case 3 off; "a frozen child counts as open" off |
| I23 (step) a merge, or an entry into InReview, only for the person's InProgress task; T05b the one other entry | "only the InProgress task is reviewed" off |
| I24 (step) a stream that becomes paused has no task InProgress or InReview and no frozen card | the final review pass off; the move to Ready off |
| I25 (step) a label changed by someone else moves nothing | "not a signal" off |
| I27 Blocked has a source that is Ready, InProgress or InReview; (step) unblocking returns to InReview exactly when blocked from it | case 7 off; the source condition of T04 off; T05b off |
| I29 (step) a report without the tests is not reviewed | T07d off |
| I30 no task to be scored in InProgress without posted values; (step, `I30s`) no write of the agent leaves one there | posting off (both forms); under the earlier reading of A-55: case 4 off, the guard at the place of writing off (both forms) |
| I35 the latest movement comment says where the card is | put-back comment off |
| I40, I42 a frozen card is in Cancelled and was never final | lapse off |
| I14, I23 nothing is left in InReview but a sensitive task that waits for the owner | case 5 off |
| I43 (step) the guard of the limit | guard after a no off; guard in a chat off; chat comparison and put-back guard both off; "the current task makes room" off; the comparison before a pause off |
| I44 (step) no "derivada" comment on a parent whose state differs from its latest movement comment | the chat's comparison of parents off |
| I45 (step) a report is marked out of turn only if it was made while the task was not the person's InProgress task | "decided by when the report was made" off (with a move by hand, and with a chat alone) |
| `RunEnds` (liveness) every run of the agent comes to its end | "a signal is handled once" off |

Every property has a mutant: with its rule switched off, the checker finds a violation, so none of them passes by accident. 43 mutants, all violated as expected. Three of them are the rules of the earlier guard of the values and run under that reading; two are for the draft of 2026-12-21 (below).

## What the checker found
Slices 1 and 2 (unchanged):
1. **Known gaps reproduced without help:** the sequences of points A-47, A-44 and A-48, each with its rule switched off.
2. **The chat's comparison is needed for more than the limit:** with it alone off, a chat starts a frozen card (I40).
3. **The put-back guard is a second line of defence:** with it alone off, nothing breaks while chats compare.
4. **Point A-50,** found by the encoding, decided, encoded and checked as I44.
5. **Not settled:** whether the guard alone keeps the limit when chats do not compare (stopped after ten minutes, no violation).

Slices 3 and 4 (points 6 to 9 are decided since, option (a) each, and are rules with a switch and a mutant now):

6. **A-51, found by the checker: the returned-work rule starts a task without confirmed scoring values.** A task to be scored is put in Ready by hand and kept (it waits); it is put in Blocked by hand and kept; an "unblocked" signal arrives while its person is idle; R1 sends it to InProgress. I30 is violated. With one guard at the place of writing ("R1 and R2 never start a task that cannot start") every check holds.
7. **A-52, found by the encoding: a report made in turn can be marked out of turn.** The member reports the InProgress task; before the next check the owner starts another task first in a chat, or the card is moved by hand to Ready; the check finds a "done" for a task in Ready and marks it out of turn. No invariant breaks under either reading (`outOfTurn` changes no state); what is at stake is the member's production credit.
8. **A-53, found by the checker: a pause does not compare the cards it does not move, and the limit breaks after the resume.** A card of the stream that was InProgress and was moved by hand to Done is not among the cards the pause moves; its record says InProgress through the pause; after the resume the put-back returns it there, and when the person's other task was also moved out by hand and is put back in the same run, the agent writes two InProgress (I43, I01). With "a pause first compares every card of the stream" every check holds.
9. **A-54, found by the checker: a stream can be archived with a task that is not closed.** The last open task is moved by hand to Cancelled, or to Done; the archive reads the board, finds no open task, and no run ever looks at that stream again. I19 is violated. With "a card moved by hand and not yet settled counts as open" every check holds.
10. **One mistake of the encoding,** found by the checker and fixed: a task that waited for the owner's approval could be returned while its stream was paused. The rules were not at fault.
11. **The older worlds did not change** when slices 3 and 4 were added: with the new features absent, the specification reached exactly the states of slices 1 and 2.

The pin move to `7f103dc` (model v0.11):

12. **A-56, found by the checker: archiving a paused stream can break the limit after the resume.** The decision on A-54 has the chat compare before archiving, "as a run would", for a paused stream too. A stream with two tasks of one person is paused; both cards are moved by hand to InProgress. The comparison keeps both (a run keeps a card moved by hand to InProgress when its person has no other that counts, and the tasks of a paused stream count for nobody); the archive is refused because a task is open; the records now say InProgress. After the resume no run sees a difference, and the person has two tasks InProgress (I01). With "before archiving a paused stream only cards found in Done or Cancelled are settled" every check holds; that reading is what the main checks run. The owner chose it on 2026-12-21 (A-56 (a)); since v0.12 it is a rule with two mutants.
13. **The draft A-53 (b) does not replace the comparison before a pause.** The draft: of two or more cards of one person that a run would put back to InProgress, only one goes there. With the comparison before a pause switched off and the draft on, the limit still breaks (I01): a card recorded InProgress is moved by hand to Backlog, the stream is paused without comparing, the person's other task is assigned, the card is moved by hand back to InProgress, the stream resumes, and no run finds a difference, so nothing is put back and the draft never applies. With the comparison on, the draft changes nothing: in no main check does a run ever find two cards of one person to put back with none of theirs InProgress (`QA53b`).
14. **The change of 2026-12-18 holds.** With the agent posting the values itself, no task is left InProgress without posted values after a run or a chat (I30), no write of the agent leaves one there (I30s), nobody is left idle with a task that can start (I20, `Progress`), and the guard of the limit is unchanged (I43). The values guard puts no card back: case 4 of the settling no longer exists.
15. **The earlier guard held too.** The guard of 2026-12-15 (a task to be scored waits for the owner's confirmation; point A-55 lists the sentences that still describe it) holds in three worlds, and its three rules each have a mutant that fails.
16. **The states changed, as they must:** with the values posted by the agent, the first main check reaches 1,228,518 distinct states; under the earlier guard it reaches 1,319,597, exactly as before the pin move.

The pin move to `e2762e3` (model v0.12, after the decisions on A-55 to A-57):

17. **Every check was rerun from scratch and comes out as before.** The 11 main checks reach exactly the same numbers of distinct states as at v0.11 (the specification's actions and invariants did not change), and every invariant and step property holds; 41 mutants each break the property they must break, the two new ones (the rules before A-56) breaking the limit I01 in one stream and with the person's other task in a second stream; the liveness properties hold and their three mutants fail; the earlier reading of A-55 still holds on its three worlds; every action is taken in at least one main check.

The pin move to `3cd1808` (model v0.13) and the draft of 2026-12-21:

18. **Every check was rerun and comes out as before.** With the draft switched off, the specification reaches exactly the same numbers of distinct states in the 11 main checks as at v0.12, every invariant and step property holds, the 41 earlier mutants break what they must, the liveness properties hold and their mutants fail, and every action of the rules as written is taken in a main check. The draft is reported in the section below: I46 holds with it, and breaks without it and without its guard on the merge (two new mutants).

The pin move to `4d1fa90` (model v0.14, the approval that names the commit becomes a rule):

19. **Every check was rerun with the rule on, and comes out as before.** The 11 earlier main checks reach exactly the same numbers of distinct states as at v0.13 (they have no push, so the rule changes nothing there) and now also check I46; the two worlds with pushes are main checks and hold: `approval-push` 4,315,023 distinct states, `life-push` 13,288,944 distinct states, the same as when they were checked as the draft. Every action of the specification is taken in a main check, `Push` and `Lapse` included. The 43 mutants break what they must: `CommitOn-off` (the rules before `4d1fa90`) and `CommitGuardOn-off` break I46. The liveness properties hold and their mutants fail.

## The approval names the commit (draft of 2026-12-21, a rule since `4d1fa90`)
At v0.13 this was a draft behind a switch, and this section reported its check; since v0.14 it is a rule: `CommitOn` is TRUE in every main check, `approval-push` and `life-push` are main checks, and the two mutants are `CommitOn-off` (the rules before `4d1fa90`) and `CommitGuardOn-off`. The rule as written adds two things the check suggested: an update from `main` makes the approval lapse too (the model never told kinds of push apart), and the agent reviews the new commit before it asks again (in the model the run that merges reviews the head, so the order adds no step). The text below is the check of the draft, as it was.

the rules' control room's draft for `handoff-review.md` (section Review, the bullet on what the owner approves himself), sent for checking before it is written: when the agent asks the owner for his approval it names the commit at the head of the PR; the approval comment records that commit; the bot merges only while the head of the PR is still that commit; any later push makes the approval lapse, and the agent says so on the PR, merges nothing and asks again, naming the new commit. The card stays in InReview.

- **Encoding.** The switch `CommitOn` (FALSE in every main check: the rules as written) and, inside the draft, `CommitGuardOn` (the guard on the merge). New in the specification: `head` (the commit at the head of the PR, 0 to 2), `asked` (the commit the agent named when it asked), `apprAt` (the commit the owner approved: the one named under the draft, the one at the head when he approved under the rules as written), the human step `Push` (the assignee pushes a commit to the PR of a sensitive task that is not merged, while its card is InProgress or InReview; at most two pushes) and the step `Lapse` of a run. A pause that merges a sensitive task records the commit at the head as the one approved (the owner approves it in the chat). New property **I46**: a sensitive task is merged only at the commit the owner approved.
- **Worlds.** `approval-push` and `life-push`: the approval world and the life world, with pushes. Every other world has no push, so the draft can change nothing there: `head`, `asked` and `apprAt` stay 0.
- **Result.** With the draft on, I46 and every invariant and step property of the main checks hold in both worlds, exhaustively: `approval-push` 4,315,023 distinct states, `life-push` 13,288,944 distinct states (stopped once by the time limit of a command and resumed from its checkpoint with the same fingerprint and seed; the log says so. While it ran, the specification changed only in comments and in a switch for a second draft that was added and taken out again). Every step of the draft is taken (`Push`, `Lapse`). With the rules as written and pushes, I46 breaks: the owner approves, the assignee pushes, the next run merges the new commit (`commit-rules-as-written`). With the draft but without its guard on the merge, I46 breaks: the owner approves a commit that is no longer the head (the assignee pushed after the one he was shown), and the run merges the head (`commit-draft-CommitGuardOn-off`). So the guard is needed; the lapse alone does not fix the order of the steps of a run.
- **The card need not move.** With the card left in InReview after a lapse, "nothing is left in InReview but a sensitive task that waits for the owner" still holds: after the lapse the task waits for him again.
- **Not covered.** A push is any new commit: the model cannot tell an update from `main` from other work. Pushes only to the sensitive task, at most two, and only while its card is InProgress or InReview. The commits the agent's own review saw are not tracked: in the model the run that merges reviews the head again. When a card moved by hand into InReview is kept, the model has no separate step in which the agent asks the owner, so the commit named is the one named last (at first the initial one); I46 does not depend on it, because the guard compares the head with the commit approved, and a lapse names the head again.

## Cross-check with the second engine
Results: `results/cross-check.txt`. The second engine (Apalache, bounded and symbolic, with the solver Z3) shares no code with the first. It reads a copy of the same specification to which `mkapa.py` adds only type comments.

- **What was run:** the eight worlds of two tasks or of a parent with two children, each with every invariant and every step property of the main checks, for every sequence of at most 8 steps from the initial state; and the seven mutants of those worlds that the first engine breaks within 8 steps.
- **Result: the two engines agree wherever the second one finished.** Four worlds (`repair`, `approval`, `blocks`, `turn`): no violation in any sequence of up to 8 steps. Three worlds stopped by the limit of 25 minutes, with no violation up to 6 steps (`first`), 5 (`archive`) and 4 (`life`). Five mutants are found by both engines, at the same step. 
- **Where it did not get:** the parent world (`family`) and its two mutants ran out of memory after 2 steps, and the world of three tasks (`slice1-small`) with its 16 mutants was not run: on a machine of 16 GB the solver is stopped before the fourth step. Those worlds are covered by the first engine only. The 16 mutants whose shortest sequence is longer than 8 steps were not run either.
- **What it means:** the cross-check covers short sequences only. A run of the agent takes six steps or more, so 8 steps cover a first move by a human and the run that settles it. The main checks need up to 85 steps to visit every state; nothing beyond the bound, and no liveness property, is confirmed by the second engine. It shows that the two engines read the specification and the properties the same way; it does not show a second time that the invariants hold everywhere.

## What is and is not encoded
| Model rows | Status |
|---|---|
| T02, T03, T07, T08, T10 (R1 to R3), T11, T19, T21, T22 (cases 1 to 7), T23, T24 | encoded |
| T04, T05, T05b, T18 | encoded; a signal is "valid" or it is a label changed by someone else; the reason of a block and who resolves it are not represented |
| T06, R2 | encoded in a run, in a put-back and after the owner's no; "linked" means same parent; the order of the two writes is not represented |
| T07b, T07c, T07d | encoded; `outOfTurn` is tracked only in the worlds with reports out of turn |
| T09 | encoded: a sensitive task waits in InReview until the owner approves |
| T12, T17 | encoded; the one interruption represented is a run that stops right after a merge |
| the comparison a chat makes before it moves a card, parents above included (T19, M53); a chat that starts a task (C10) | encoded |
| T16, T25 (parents) | encoded; "all children Cancelled: ask the owner" is reduced to "the parent stays as recorded" |
| S1 to S7, with S3a and S3b | encoded, with the comparison before a pause and before archiving; a paused stream is archived only when its tasks are already closed (cancelling them first is not represented) |
| I20, I21 as liveness; that every run ends | encoded, on one world |
| chats that make other moves (cancel, promote, block) | not encoded |
| T01a, T01b, T14a, T14b (creating and triaging tasks), T13, T10b, T15 (pruning), T20 (start of the record), section 4b (streams with no repo) | not encoded |
| outputs O1 to O8 | not encoded: they change no state by definition (I31) |
| issue (beyond open or closed), branch, PR (beyond merged), template, emails, the text of comments, priority and the queue order of T03 | abstracted away |
| `scoring` | reduced to "posted or not" (under the earlier reading of A-55: "confirmed or not"); which tasks are to be scored is fixed per world; `assignee` is fixed per task |
| I38, I41 | built into the decision function, not checked as properties |
| I02 (promotion only under the cap of 2) | the guard is in the specification; no property and no mutant: the worlds have at most two tasks per person |
| I04b, I07 to I11, I18, I26, I28, I31 to I34, I36, I37, I39 | not checked: they speak of things that are abstracted away (branches, PRs opened on a member's behalf, outputs, the text of comments, the schedule) or of rows that are not encoded |

## Choices made in the encoding
Places where the specification had to be exact and the model is not; each is a reading, stated so it can be challenged. Choices 1 to 8 are those of slices 1 and 2.
1. A cancellation the owner confirmed for a card that is frozen counts as his yes to that card.
2. A cancellation the owner confirmed is carried out in the next run, after the moves by hand are settled. Cancelling from a chat is not encoded.
3. A "done" report stays pending when its card is moved by hand and kept in another state; it is reviewed when the task is next InProgress or InReview. It is out of turn only if it was made while the task was not the person's InProgress task (A-52, decided).
4. While a card is frozen, the comment that says which state a Blocked card came from is kept, so a no from the owner can return it to Blocked.
5. A chat starts only a task whose card is in Ready when the chat begins; if the comparison then moves that card, or the task cannot start, the chat moves nothing.
6. A parent's derivation is one step at the end of a run or of a chat, after everything else of that run or chat.
7. In a chat as in a run, a parent found moved by hand goes back to its recorded state first and is derived at the end of the chat or run.
8. I44 is checked in a stronger form than the rule states: at every step that derives parents, each of them must already agree with its latest movement comment.
9. Repairs (T17, T12) are made right after the moves by hand are settled, before the rest of the run, because the merge defines done (H17). The rules list them after the reviews.
10. A card frozen from Blocked keeps its label (its issue stays as it is, M45), and T18 does not remove it.
11. A block or unblock signal on a frozen card stays pending until the owner answers; after his yes it is dropped, after his no it is handled in the same run.
12. A block signal on a card that is no longer in Ready, InProgress or InReview when the run handles it (it was moved by hand in between and kept) is answered and moves nothing.
13. A failed review, or the owner returning a task that waited for his approval, removes an approval already recorded: the next version needs a new one.
14. A sensitive task that waits in InReview can come back at a later run (the owner returns it); the specification does not ask why.
15. A report without the tests for a task out of turn stays pending like any report out of turn; the agent asks for the tests when the task's turn comes.
16. Pausing answers a task in InReview with "merged" (the owner approves it as he confirms the pause) or "back to the top of Ready", whatever the returned-work rule would say, as L27 states.
17. The first run after a resume treats the tasks of the resumed stream like any others: every signal left on them is still there (L32).
18. The comparison before archiving covers every card of the stream; for a paused stream it settles only the cards found in Done or Cancelled (L63, A-56). If a task is open afterwards the stream stays as it is, and what the comparison settled stays settled.
19. A card moved by hand to InReview stays there only with a report to review that was made in turn; a report made out of turn does not keep it (case 5).
20. In the draft A-53 (b), "the card with the most recent turn line" is one fixed card among the candidates; which one does not matter for the properties checked.
21. Under the rule of 2026-12-18 every task that is not a parent is to be scored. The set of scored tasks of a world matters only under the earlier reading of A-55, and it was kept so that the state counts of that reading can be compared with those before the pin move.
22. In the draft of 2026-12-21, the owner who approves a task while confirming a pause approves the commit at the head, named to him in the chat.
