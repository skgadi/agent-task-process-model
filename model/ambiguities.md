# Points found in the rules (model v0.13)

The model never resolves a point by itself. Each one goes to the rules' control room as a change request and stays open here until the owner decides.

Type: **C** = contradiction between rules, **G** = gap (the rules do not say), **M** = about the model.
Line codes are explained in `model.md`.

## Open

None at rules commit `3cd1808`.

## Closed (found by the conformance checker of phase 4 at rules commit `e2762e3`, decided by the owner on 2026-12-21)

Request: the phase 4 messages to the rules' control room of 2026-12-21 (transition table and first run). The rules were written in commit `3cd1808`, except A-63 for parents, where the draft was withdrawn. "Now in" gives the rule's place at `3cd1808`. None changes an action, a guard or an invariant of the specification; they are about the words of the movement record (`../conformance/`).

| ID | Type | Point | Decision | Now in | Model |
|---|---|---|---|---|---|
| A-58 | G | the actor word of a movement comment was fixed for four lines only ("manual", "restauración", "derivada", the yes to a frozen card) | (a) fixed by event and authority: "manual" → no registrado; authority "agente tras preguntar" or "solo humano" → líder; "entrega", "bloqueo", "desbloqueo" → who gave the signal; every other line → agente | B41 | I36 |
| A-59 | C | "reanudación" was an event word, but a resume moves no card and a comment is written only for a change of state | (a) the word is dropped; a resume writes no line | B40 | S4, I35 |
| A-60 | G | a repair toward the merge had no event word | (a) written as "fusión", from the state the card was in, agente, agente solo, signal the PR | B48 | T17 |
| A-61 | G | a move the agent may make alone, made on the owner's word in a chat, was recorded "agente tras preguntar" | (a) the authority recorded is the one used: more than the move needs is allowed, never less; the model's authority column is read as "at least" | B42 | section 4 (the authority column), I36 |
| A-62 | G | a block on the owner's word in a chat had no signal on the code host | (b) the agent first writes it as a comment on the issue on his behalf; that comment is the signal | K9 | T04 |
| A-63 | G | parents found in Ready at the start of the record were derived with "derivada" lines, a move the rules do not have; a card found in Cancelled got a start line | parents: no rule (the draft to derive them from there was withdrawn); the paper reports those lines as repairs of a state older than the record. Cancelled at the start: the card got the start line and counted as frozen | B49 | T20, T25 |

## Closed (found at rules commit `7f103dc`, decided by the owner on 2026-12-21)

Request: the report to the rules' control room of 2026-12-21. Decision record: in the rules repo. The owner chose option (a) for each. "Now in" gives the rule's place at commit `e2762e3`. A-55 (a) and A-56 (a) are what the main checks already ran; A-57 (a) needs no change in the specification.

| ID | Type | Point | Decision | Now in | Model |
|---|---|---|---|---|---|
| A-55 | C | three sentences still describe the guard of the scoring values as it was before 2026-12-18. C11, C13, TS25, M17, M18 and M33 say that the agent sets and posts the values itself, in the same run, and that a task never waits for them. RW17 says that a task to be scored whose values the owner has not confirmed waits at the top of Ready while the agent proposes them; SC20 says that an unblocked scored task without confirmed values waits (NEEDS the owner); SC23 says that a task whose values the owner has not confirmed is skipped and that none is started unconfirmed | (a) RW17, SC20 and SC23 reworded to the rule of 2026-12-18: the agent posts missing values before the move; nothing waits and nothing is skipped. SC22 (step 6 of the checks), a fourth sentence of the same kind found while the rules were written, was reworded the same way and named in the decision record | C11, TS25, RW17, SC20, SC22, SC23 | T03, T05, I30 (the earlier guard is kept as a reading, checked on three worlds) |
| A-56 | G | the comparison before archiving a paused stream settles what it finds "as a run would" (L25, L62). A run keeps a card moved by hand to InProgress when it has an assignee and its person has no other card InProgress, and the tasks of a paused stream count for nobody (L22, C14): so the card is kept, with its movement comment, in a stream that is paused. L22 says a paused stream has no task InProgress. After the resume nothing puts it back, because its record now says InProgress | (a) before archiving a paused stream the comparison settles only the cards found in Done or Cancelled; the others are left, with no movement comment, for the first check after a resume | L25, L62, L63, M53 | S5, I19; switch `ArchivePausedOn`, now a rule with two mutants |
| A-57 | G | a stream on which the checks run but which is not counted. SC10 runs all the regular checks, the assignment of step 7 included, on streams marked team "yes" or "checks"; C14 counts for the limits only those marked "yes". C9 says the limit of one active task holds across all streams. For a person with a task in a stream of each kind the rules do not say whether the guard of the limit (C10) sees both | (a) the limits count every stream on which the checks run, of either kind | C14, SC10 | "team loop"; nothing to encode |

## Closed (found at rules commit `7cc433d` by the model checker, decided by the owner on 2026-12-15)

Request and decision record: in the rules repo. The owner approved option (a) for each. "Now in" gives the rule's place at commit `7f103dc`. For A-54 the main checks had run option (b) until then; (a) is encoded now.

| ID | Type | Point | Decision | Now in | Model |
|---|---|---|---|---|---|
| A-51 | G | the returned-work rule could start a task to be scored whose values were not confirmed | (a) a second guard at the place of writing: no write of the agent into InProgress for a task without its scoring values, whatever rule sends it. Changed on 2026-12-18: the agent posts missing values itself before the move, so the task no longer waits (see A-55 for the sentences that did not follow) | C11, TS25, RW17 | T05, T10, I30 |
| A-52 | G | a report made in turn whose card left InProgress before the next check: is it out of turn? | (a) out of turn is decided by when the report was made. A report made while the task was the person's InProgress task waits like any waiting report, with no mark, and keeps its credit | H43, H44, M19, SC18 | T07b, T22 case 5, I45 |
| A-53 | G | pausing a stream did not look at cards it does not move | (a) before pausing, the chat makes the by-hand comparison for every card of the stream and settles what it finds as a run would; then the final review pass, then the state change. Option (b), counting the put-backs at the guard, is a draft that was checked and is not written (`../verification/README.md`) | L25, M53, AF23 | S3a, I43 |
| A-54 | G | archiving read the board with no comparison | (a) the same comparison before archiving, for a paused stream too; the stream is archived only if no task is open afterwards (but see A-56) | L25, L62, M53 | S5, I19 |

## Closed (found at rules commit `7102980`, decided by the owner on 2026-12-14)

Request and decision record: in the rules repo. "Now in" gives the rule's place at commit `0ea86e6`; where v0.3 moved a line, `model.md` has the current one (true for every closed table below).

| ID | Type | Point | Decision | Now in | Model |
|---|---|---|---|---|---|
| A-01 | C | returned task vs one task in progress | InProgress only if the person has nothing in progress; otherwise the returned-work rule places it | H18, H46–50 | T10, R1–R3 |
| A-02 | C | Ready limit vs re-queued tasks | the cap of 2 counts promotions; a re-queued task may be a temporary third; no promotion until back to 2 | B19, C10 | T02, I02 |
| A-03 | C | Ready has no branch | branch is created at the first start; a re-queued task keeps it | H22 | T03, I09 |
| A-04 | C | "the only exception" | two exceptions: a branch in review and a blocked task's branch | H24, K16 | I11 |
| A-05 | C | closing without a merge | the agent closes cancelled and rejected issues with the cancel label; the reopen rule covers only issues closed by anyone else | H19, H55 | T11, T12, T14b, I06 |
| A-06 | G | no limit on Blocked or InReview | no cap on InReview or Blocked. *Amended by A-35:* the stop at the third Blocked task is removed | K14, C13 | T03, T03b, I20 |
| A-07 | G | terminal states | Done and Cancelled are final; a defect is a new linked task | B28, H56 | I22 |
| A-08 | G | Backlog: issue and assignee | a card only, no issue, assignee optional; the issue comes with Ready | B18–19 | section 3, I12 |
| A-09 | G | blocking: from which states | from Ready, InProgress or InReview; only a block from InProgress frees the person | K10 | T04 |
| A-10 | G | cancelling: from which states | any open state; an open PR is closed unmerged, the branch deleted | B24, H55 | T11, I16 |
| A-11 | G | who decides "first or next" | the agent applies the rule and does not judge; in doubt next, and it tells the owner | H46–50 | T06, R2–R3 |
| A-12 | G | authority for creating tasks | alone: one small N3 task under an existing parent; ask first: two or more, or any N1/N2 | B38, AF12, AF14 | T01a, T01b |
| A-13 | G | failed PR | stays open; reviewed again only after a new "done" comment, not on a push | H18 | T10, T10b, I23 |
| A-14 | G | who may signal | the assignee or the owner; a label by anyone else moves nothing | K9, K17 | T04, T05, T13, I25 |
| A-15 | C | triage sets priority | the agent only proposes a priority; the owner confirms | H59, AF15 | T14a |
| A-16 | C, G | parents | derived, never worked: no PR, no branch, no limits; InProgress from the first child's start, Done when all are Done or Cancelled; all Cancelled → ask | B40 | T16, I04c, I17 |
| A-17 | M | authority vs actor | confirmed: "human only" means who decides | — | section 1 |
| A-18 | G | scope of the limits | per person, across streams that run the team loop and are not paused | B26, C9–11 | section 3 (Counting), I01, I02 |
| A-19 | G | lifecycle | a graph of seven moves, each asking first; born proposed; meaning of paused; archiving needs zero open tasks | L10–22, L49 | S1–S7, I19, I24 |
| A-20 | G | "about 10" in Backlog | a soft target outside the invariants; flagged above 15 | B46 | I03 dropped |
| A-21 | G | pruning | tested on the N2 ancestor | B48 | T15, I18 |
| A-22 | G | InReview without a PR | InReview means "reported done"; the agent opens the PR in the same run | B22, H42 | T07, I14 |
| A-23 | G | streams with no code repo | Done on the owner's confirmation, recorded as a dated comment on the card | B29 | I04b |
| A-24 | G | "same step" | the merge defines done; a check repairs any mismatch toward the merge; a signal changes nothing until a check | H17, B27 | T17, I05, I21 |
| A-25 | G | label vs card | the card is the state; the label is a signal the check reconciles | B27, K20 | T18, I13 |
| A-26 | G | owner's approval | recorded as a comment on the PR before the merge | H43 | T09, I15 |
| A-27 | M | sources | confirmed: the extraction set includes `AF`, `TT`, `CK`, `SC` and the core rules of `RA` | — | header |

## Closed (found at rules commit `0ea86e6`, decided by the owner on 2026-12-14)

Request and decision record: in the rules repo. "Now in" gives the rule's place at commit `5fe00be`.

| ID | Type | Point | Decision | Now in | Model |
|---|---|---|---|---|---|
| A-28 | G | pausing a stream with tasks InReview | finish the open reviews first, then stop: a failed review goes to the top of Ready with findings posted right away; the owner approves or returns sensitive tasks when confirming the pause; Blocked stays Blocked; signals during the pause are handled at the first check after the resume | L22–33, CK13, SC10 | S3a, S3b, S4, I21, I24 |
| A-29 | G | unblocking a task blocked from InReview | back to InReview, reviewed at that check with no new "done"; Blocked remembers its source state | K12, K17 | `blockedFrom`, T05, T05b, I27 |
| A-30 | G | bound on re-queued extras in Ready | no fixed bound; the limit is on promotions only; above 3 the owner is told | B19, C11 | T02, I02 |
| A-31 | G | "done" for a task that is not InProgress | only the InProgress task is looked at; other work is out of turn: not moved or reviewed now, reviewed when its turn comes, never counted in production | B22, H42–47 | `outOfTurn`, T07, T07b, T07c, I23, I26 |
| A-32 | G | Ready cap after a resume | a temporary excess under the same rule as A-30; nothing goes back to Backlog | L33, B19 | S4, I02 |
| A-33 | C, G | new child under a Done parent; parent's state before its first child starts | nothing is added under a Done parent; a parent waits in Backlog, is never Ready and needs no issue | B40 | T01a, T01b, T16, I04c, I17 |
| A-34 | G | signals in a stream with no code repo | the owner's own word in a chat, recorded as dated card comments; InReview is not used | B29 | section 4b, I04b |
| A-35 | G | third Blocked task vs returned work | the stop is removed altogether: a person always has something to work on; from the third Blocked task the owner is only told | K14, C10, C13, AF13, CK21–22, SC22–23 | T03, T03b, I20 |

## Closed (found at rules commit `5fe00be`, decided by the owner on 2026-12-14)

Request and decision record: in the rules repo. "Now in" gives the rule's place at commit `856e82f`.

| ID | Type | Point | Decision | Now in | Model |
|---|---|---|---|---|---|
| A-36 | C | returned work fixed while it waits in Ready is out of turn | the out-of-turn rule stands; the review comment changes: it says where the task goes, and for Ready asks the member to finish the current task first and warns about out-of-turn work | H18, H45, H57–59 | T07b, T10, I23 |
| A-37 | C | out-of-turn "done" comment with no PR | the agent opens no PR now; it opens it when the task's turn comes, in the same run as the review | H33, H46, H48, SC17 | T07b, T07c, I28 |
| A-38 | C | "two exceptions" to one branch per member | three exceptions: in review, blocked, re-queued in Ready | H24, K16 | I11 |
| A-39 | G | can a stream with no code repo run the team loop | no: a team stream always has a repo, so the merge lock covers every task that counts for limits | TL11, C12, B29 | section 4b, I04, I04b |

## Closed (found at rules commit `856e82f`, decided by the owner on 2026-12-14)

Request and decision record: in the rules repo. "Now in" gives the rule's place at commit `1bcd754`.

| ID | Type | Point | Decision | Now in | Model |
|---|---|---|---|---|---|
| A-40 | C | a second stop: a Ready task with unconfirmed scoring values | confirmation is a guard on the promotion to Ready, so a Ready task can always start and an empty queue stays the only stop; safety net: a Ready task still found without confirmed values is skipped, the next one starts, and a queue holding only such tasks counts as empty; a task never starts with unconfirmed values | B19, C10–11, TS21, TS25, SC22–23 | `scoring.confirmed`, T02, T03, T03b, I20, I30 |
| A-41 | M | wider extraction set | confirmed, for structure only: attributes, guards, who decides, what is an output; no table value and no number | — | header |

## Closed (found at rules commit `1bcd754`, decided by the owner on 2026-12-14)

Request and decision record: in the rules repo. "Now in" gives the rule's place at commit `600a525`.

| ID | Type | Point | Decision | Now in | Model |
|---|---|---|---|---|---|
| A-42 | G | after a move by hand, is the state kept or restored | the run that finds it records it, tells the owner and settles the state in the same run. Put back in three cases only: Done with no merge by the bot, a second InProgress for one person, a card taken out of Done or Cancelled. Every other move by hand is kept and the rules of the new state apply. Cancelled by hand is kept, but the host is untouched until the owner answers: yes finishes the cancellation, no puts the card back. The lock holds at the end of every run, not at every instant | B12, B28, B47–56, H17, AF22, CK14, SC17, SC31–32 | T19, T21–T24, I01, I04, I08, I16, I22, I35, I38, I39 |

## Closed (found at rules commit `600a525`, decided by the owner on 2026-12-14)

Request and decision record: in the rules repo. "Now in" gives the rule's place at commit `a8dd79a`. The same change moved the rule for moves by hand to its own file (`M`), so the "Now in" of A-42 above reads there today.

| ID | Type | Point | Decision | Now in | Model |
|---|---|---|---|---|---|
| A-43 | C, G | what a kept move by hand needs in its new state | the agent completes alone, in the same run, what the normal move would have set (issue, template, branch, label, allowance, next-task email). The card is put back when the state needs something only a person can give and it is missing: InProgress without confirmed scoring values (case 4), InReview with nothing to review (case 5). Blocked stays, marked "reason pending", and the agent asks the owner. Backlog stays and keeps its issue, branch and open PR | M16–19, M25–33, K20, TS25, TS50, AF22 | T22, T23, I09, I12, I13, I14, I23, I30, I41 |
| A-44 | C | Cancelled by hand from InProgress, and the owner says no | the card goes to the source of its "manual" comment, except when that is InProgress and the person now has another task InProgress: then the returned-work rule places it. Until the owner answers the card is frozen, not final: signals are answered and move nothing | M37–40, H64 | `frozen`, T24, I01, I16, I22, I38, I40 |
| A-45 | G | several moves by hand found in one run | fixed order: every "manual" comment first; then the cases that depend on the card alone (1, 3, 4, 5) and parents; then case 2 per person on the result, where cards moved to InProgress by hand go back and one that was not stays; if all were moved there by hand, all go back and the normal assignment picks the next task; last, kept cards are completed | M43–48, SC17 | T19, T22, I01 |
| A-46 | G | the movement record and parents | a parent's derived change gets a movement comment with the new event "derivada" (agent, agent alone, signal the child's card); a parent found in any other state is put back to the derived one, and the five cases are not applied to it; the event for a Done on the owner's word is removed from the list | B40, B61, M51, H17, SC24 | T16, T25, I17, I35 |

## Closed (found at rules commit `a8dd79a`, decided by the owner on 2026-12-14)

Request and decision record: in the rules repo. "Now in" gives the rule's place at commit `f1c9604`. The file for moves by hand (`M`) was rewritten around one table, so the `M` lines in the two tables above read differently today; `model.md` has the current ones.

| ID | Type | Point | Decision | Now in | Model |
|---|---|---|---|---|---|
| A-47 | G | the frozen card: what it counts as, and where the owner's yes is recorded | it counts as open, in the state it came from, for everything except its own column (parent, pausing and archiving, pruning, counts and warnings); it is never assigned or started, and one that was InProgress does not hold the person. The yes is a movement comment Cancelled → Cancelled, the one comment with no change of column. Frozen is read from the card alone. Moved again by hand, it is not case 3: the table decides | M44–50, B28, B33, B61, C11, L29, L61, H64 | `frozen`, T16, T24, I16, I17, I19, I22, I24, I35, I40, I42 |
| A-48 | G | a put-back to InProgress when the person has since got another InProgress task | one guard at the place of writing: the agent never moves a card to InProgress for a person who has another one, in a run, a chat or a put-back; the returned-work rule places the card instead. Before a chat moves a card it makes the by-hand comparison for that card and every card of its person. Decided first, written after, out of InProgress before into it | C10, M40, M53, M57–61, B20, AF23 | guard of the limit, T19, T22, I01, I08, I38, I43 |
| A-49 | G | a card moved by hand out of Backlog: no issue and perhaps no assignee | one table of what each state needs is now the rule: what must already be there (missing → put back), what the agent gives alone, what is asked afterwards. Two more cases follow from it: no assignee in Ready, InProgress, InReview or Blocked (6); Blocked straight from Backlog (7) | M12–23, M29–36, K20 | T22, T23, I12, I13, I27, I41 |

## Closed (found at rules commit `f1c9604` by the encoding for the model checker, decided on 2026-12-15)

Request and decision record: in the rules repo. The owner asked for the point to be decided as recommended; the option was chosen by the agent of the control room. "Now in" gives the rule's place at commit `a5cde32`.

| ID | Type | Point | Decision | Now in | Model |
|---|---|---|---|---|---|
| A-50 | G | a chat moves a card whose parent was moved by hand: the chat's comparison did not look at the parent, so the move by hand went unrecorded | the comparison also covers every parent above a card the chat will move or settle, up to the top. A parent found moved gets its "manual" and "restauración" comments first, with the derived state it had before the chat's move; the child's move and the parent's "derivada" comment come after. Parents of cards the chat only reads are left to the next run | M53, M64, AF23 | T19, T25, I39, I44 |
