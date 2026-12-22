---------------------------- MODULE TaskMachine ----------------------------
(***************************************************************************)
(* Verification of the formal model (../model/model.md, v0.14, rules pin  *)
(* 4d1fa90296736dc9efe10aa32080152ff703838f): slices 1 to 4.               *)
(*                                                                         *)
(* The task machine with moves by hand, in runs and in chats, parent       *)
(* items, and the signals: blocks, work out of turn, returned work that    *)
(* goes first, tasks that need the owner's approval, repairs; the life of  *)
(* a stream (S1 to S7) and progress as liveness properties.  IDs in        *)
(* comments (T22, I01, ...) are rows of the model.  What is not encoded    *)
(* here is listed in README.md.                                            *)
(*                                                                         *)
(* A run of the agent is a fixed sequence of phases; a chat is a short     *)
(* one.  Humans act only between them (phase = "idle").  `fresh` is TRUE in the state right      *)
(* after a run and before any human step: "at the end of every run".       *)
(***************************************************************************)
EXTENDS Naturals, FiniteSets

CONSTANTS
    Tasks,      \* the tasks of the checked world
    Persons,    \* the members (the owner counts as a member for the limits)
    Assignee,   \* [Tasks -> Persons \cup {NoOne}], fixed in this slice
    Scored,     \* the tasks that will be scored
    ParentOf,   \* [Tasks -> Tasks \cup {NoOne}]: the parent of a task, if any
    Sensitive,  \* the tasks only the owner approves (H45)
    Streams,    \* the streams; every one runs the team loop and has a repo
    StreamOf,   \* [Tasks -> Streams]: the stream of a task
    Movable,    \* the streams whose life is explored; the others stay active
    High,       \* the tasks the owner marked high priority (RW11)
    Env,        \* what the humans of this world can do, beside moves by hand:
                \* "chat" (the owner starts a task in a chat), "block" (block and
                \* unblock signals), "label" (a label changed by someone else),
                \* "turn" ("done" for a task in Ready or Blocked), "tests" (a
                \* "done" without the tests shown), "sens" (the owner approves),
                \* "issue" (someone closes an issue), "cut" (a run that stops
                \* right after a merge), "life" (the owner agrees to a move of
                \* a stream: S1 to S7), "push" (the assignee pushes a commit to
                \* the PR of a sensitive task)
    MaxHand,    \* bound: moves by hand between two runs
    \* One switch per rule under test.  All TRUE = the rules as written.
    Case1On,    \* T22 case 1: Done with no merge is put back
    Case3On,    \* T22 case 3: a card taken out of a final state is put back
    Case4On,    \* T22 case 4 as it was until 2026-12-18: InProgress, scored, values not
                \* confirmed.  It acts only with AgentValuesOn = FALSE
    Case5On,    \* T22 case 5: InReview with nothing to review
    Case6On,    \* T22 case 6: no assignee
    Case7On,    \* T22 case 7: Blocked straight from Backlog
    LimitOn,    \* T22 case 2 and step 3 of the order
    GuardPutBackOn, \* the guard of the limit (I43) in a put-back (M40)
    GuardAnswerOn,  \* the guard of the limit after the owner's no (M49)
    ChatGuardOn,    \* the guard of the limit when a chat starts a task (C10)
    ChatCompareOn,  \* a chat compares the person's cards before it moves one (M53)
    FreezeOn,   \* T24: a card put in Cancelled by hand is frozen, not final
    LapseOn,    \* M50: a frozen card kept elsewhere is no longer frozen
    ProgressOn, \* T03: a run does not end while someone idle has a task that can start
    RecordOn,   \* a put-back writes its "restauracion" comment
    DeriveOn,   \* T16: a parent follows its children
    FrozenOpenOn, \* M46: a frozen child counts as open for its parent
    ChatParentsOn, \* M53: a chat also compares the parents above the cards it moves or settles
    \* slice 3
    PreemptOn,    \* T06, R2: the current task leaves InProgress when a returned one goes first
    TurnOn,       \* H39: only the person's InProgress task is reviewed
    TestsOn,      \* T07d: a "done" on a scored task without its tests is not reviewed
    ApprovalOn,   \* T09: a sensitive task is merged only with the owner's approval
    BlockSrcOn,   \* T04: a task is blocked only from Ready, InProgress or InReview
    UnblockRevOn, \* T05b: a task blocked from InReview goes back to InReview
    BlocksOn,     \* T04, T05: a run handles the block and unblock signals
    ValidOn,      \* K9: a label changed by someone else is not a signal
    LabelOn,      \* T18: the run brings the label in line with the card
    RepairOn,     \* T17: a merged PR whose card or issue lags is repaired
    ReopenOn,     \* T12: an issue closed with no merge is reopened
    OnceOn,       \* SC20: a signal is handled once
    \* slice 4
    PauseReviewOn,  \* S3a: every InReview task and every frozen card is answered before a pause
    PauseMoveOn,    \* S3b: pausing moves the InProgress tasks to the top of Ready
    ArchiveGuardOn, \* S5: a stream is archived only with no open task
    PauseCompareOn,   \* L25 (A-53): a pause first compares every card of the stream
    ArchiveCompareOn, \* L62 (A-54): archiving first compares every card of the stream
    MarkLateOnly,     \* H43 (A-52): "out of turn" is decided when the report is made
    PostValuesOn,     \* C11, TS25: the agent posts missing scoring values before a task starts
    StartGuardOn,     \* the guard of the values as decided on 2026-12-15 (A-51): R1 and R2
                      \* never start a task whose values the owner has not confirmed.
                      \* It acts only with AgentValuesOn = FALSE
    \* Readings: the earlier rule of the values, and drafts
    AgentValuesOn,    \* TRUE: the rule of 2026-12-18 (C11, TS25; RW17, SC20, SC22, SC23
                      \* since A-55 was decided): every task has scoring values, the
                      \* agent sets them, nothing waits for the owner.
                      \* FALSE: the guard of 2026-12-15, kept as the earlier reading
    ArchivePausedOn,  \* L63 (A-56): before archiving a paused stream the comparison
                      \* settles only the cards found in Done or Cancelled; FALSE: every
                      \* card of it, as a run would (the rules before A-56 was decided)
    PutBackOneOn,     \* draft A-53 (b), not a rule: of two or more cards of a person
                      \* that would be put back to InProgress, one goes there
    CommitOn,         \* H45, a rule since 4d1fa90 (checked as a draft at v0.13): an
                      \* approval names the commit at the head of the PR, the bot merges
                      \* only while the head is still that commit, and a later push
                      \* makes the approval lapse (the agent asks the owner again).
                      \* FALSE: the rules before 4d1fa90 (the approval names no commit)
    CommitGuardOn     \* the part of that rule that guards the merge ("the bot merges
                      \* only while the head of the PR is still that commit"); it acts
                      \* only with CommitOn = TRUE

NoOne   == "none"
NoState == "-"
States  == {"Backlog", "Ready", "InProgress", "Blocked", "InReview",
            "Done", "Cancelled"}

VARIABLES
    card,        \* card(t): the state of the task; the card is the state
    last,        \* target of the latest movement comment of the card
    chat,        \* the task a chat is about to start, or NoState
    chatFirst,   \* the owner said that task goes first
    chatPar,     \* the parents above the cards the chat moves or settles
    merged,      \* pr(t) = merged; only the bot merges (assumption)
    report,      \* a valid "done" report not yet answered by a review
    confirmed,   \* the scoring values are on record: confirmed by the owner, or (since
                 \* 2026-12-18) posted by the agent
    frozenFrom,  \* frozen(t): the state a card put in Cancelled by hand came from
    blockedFrom, \* the state a Blocked card came from
    cancelOK,    \* the owner confirmed the cancelling of the task (T11), not yet carried out
    answer,      \* the owner's answer to a frozen card: "none", "yes", "no"
    ownerSaid,   \* history: the owner confirmed the cancelling
    wasFinal,    \* history: the final state the card had at the end of an earlier run
    phase,       \* "idle" between runs, otherwise the phase of the run
    fresh,       \* TRUE right after a run, before any human step
    budget,      \* moves by hand left before the next run
    \* slice 3
    untested,    \* the pending report does not show the task's tests (testsShown is FALSE)
    late,        \* the pending report was made while the task was not InProgress
    outOfTurn,   \* outOfTurn(t): set once, never cleared
    bsig,        \* a valid block or unblock signal, not yet handled: "none", "block", "unblock"
    label,       \* blockedLabel(t)
    closed,      \* issue(t) is closed
    approval,    \* approval(t): the owner's approval, recorded on the PR
    head,        \* the commit at the head of the PR: 0, 1, 2 (a push adds one)
    asked,       \* the commit the agent named when it asked the owner (H45)
    apprAt,      \* the commit the owner approved: the one named (H45), or the
                 \* one at the head when he approved (the rules before 4d1fa90)
    \* slice 4
    stream,      \* stream(s): "none", "proposed", "active", "paused", "archived"
    life         \* the stream a chat is pausing, or NoState

vRep == <<report, untested, late>>
vChat == <<chat, chatFirst, chatPar>>
vCom == <<head, asked, apprAt>>
vSig == <<outOfTurn, bsig, label, closed, approval, vCom>>
vLife == <<stream, life>>
vars == <<card, last, chat, chatFirst, chatPar, merged, report, confirmed, frozenFrom,
          blockedFrom, cancelOK, answer, ownerSaid, wasFinal, phase, fresh,
          budget, untested, late, outOfTurn, bsig, label, closed, approval, head,
          asked, apprAt, stream,
          life>>

Phases == {"idle", "chat", "pausing", "hygiene", "answers", "cancel", "review", "blocks",
           "promote", "assign"}

-----------------------------------------------------------------------------
(* Helpers *)

\* C14, L22: only the tasks of an active stream count, are checked and move
Live(t)       == stream[StreamOf[t]] = "active"
\* the stream has a board and a repo, so humans can act on its tasks
OnBoard(t)    == stream[StreamOf[t]] \in {"active", "paused"}
TasksOf(s)    == {t \in Tasks : StreamOf[t] = s}
LT            == {t \in Tasks : Live(t)}
Mine(p)       == {t \in Tasks : Assignee[t] = p /\ Live(t)}
Parents       == {ParentOf[t] : t \in Tasks} \ {NoOne}
Kids(p)       == {t \in Tasks : ParentOf[t] = p}
Others(t)     == {u \in Tasks \ {t} : Assignee[t] # NoOne /\ Assignee[u] = Assignee[t] /\ Live(u)}
InProg(p)     == {t \in Mine(p) : card[t] = "InProgress"}
Frozen(t)     == frozenFrom[t] # NoState
FinalNow(t)   == card[t] = "Done" \/ (card[t] = "Cancelled" /\ ~Frozen(t))
\* TS17: which tasks have scoring values.  Since 2026-12-18 every leaf task
IsScored(t)   == t \notin Parents /\ (AgentValuesOn \/ t \in Scored)
\* The guard of the values.  Since 2026-12-18 it never stops a task: the
\* agent posts missing values in the same step (C11); before, a task to be
\* scored waited for the owner's confirmation
CanStart(t)   == AgentValuesOn \/ (t \in Scored => confirmed[t])
\* C11, TS25: the values on record after a step that leaves the cards as c
\* and handled the tasks T
PostIn(c, T)  == [t \in Tasks |->
                    confirmed[t] \/ (/\ AgentValuesOn /\ PostValuesOn
                                     /\ t \in T /\ t \notin Parents
                                     /\ c[t] \in {"Ready", "InProgress"})]
Startable(t)  == /\ Live(t)
                 /\ card[t] = "Ready"                       \* T03 guard
                 /\ Assignee[t] # NoOne
                 /\ CanStart(t)
\* B19, M46: a card frozen from Ready still counts for the cap of 2
ReadyCount(p) == Cardinality({t \in Mine(p) : card[t] = "Ready" \/ frozenFrom[t] = "Ready"})
\* T09: reviewed, criteria met, waiting for the owner's approval
Held(t)       == t \in Sensitive /\ ~approval[t] /\ card[t] = "InReview"
\* H38, H39: a report is reviewed only for the person's InProgress task (or
\* a card in InReview that is not waiting for the owner); T07d: not without
\* its tests
Reviewable(t) == /\ Live(t)
                 /\ Assignee[t] # NoOne
                 /\ report[t]
                 /\ ~merged[t]
                 /\ TestsOn => ~untested[t]
                 /\ \/ card[t] = "InProgress"
                    \/ card[t] = "InReview" /\ ~Held(t)
                    \/ ~TurnOn /\ card[t] \in {"Ready", "Blocked"}
\* T07d: the report of a task in its turn that does not show the tests
Askable(t)    == /\ Live(t) /\ TestsOn /\ Assignee[t] # NoOne
                 /\ report[t] /\ untested[t]
                 /\ card[t] \in {"InProgress", "InReview"}
\* T07b: a report for a task in Ready or Blocked, not yet marked
Markable(t)   == /\ Live(t) /\ "turn" \in Env /\ TurnOn
                 /\ report[t] /\ ~outOfTurn[t]
                 /\ card[t] \in {"Ready", "Blocked"}
                 /\ MarkLateOnly => late[t]
ClearRep(t)   == /\ report'   = [report EXCEPT ![t] = FALSE]
                 /\ untested' = [untested EXCEPT ![t] = FALSE]
                 /\ late'     = [late EXCEPT ![t] = FALSE]

\* RW11, R2: the returned task t goes first, before the current task u, when
\* the owner marked it high priority or the two are linked (same parent)
First(t, u)   == t \in High \/ (ParentOf[t] # NoOne /\ ParentOf[t] = ParentOf[u])
\* RW7-12, the returned-work rule, on the cards c: where the returned or
\* unblocked task t goes, and with R2 the current task with it (T06)
PlaceIn(c, t) ==
    LET cur == {u \in Others(t) : c[u] = "InProgress"}
    IN  IF StartGuardOn /\ ~CanStart(t) THEN [c EXCEPT ![t] = "Ready"]
        ELSE IF cur = {} THEN [c EXCEPT ![t] = "InProgress"]            \* R1
        ELSE IF \A u \in cur : First(t, u)                              \* R2
             THEN [x \in Tasks |-> IF x = t THEN "InProgress"
                                   ELSE IF x \in cur /\ PreemptOn THEN "Ready"
                                   ELSE c[x]]
        ELSE [c EXCEPT ![t] = "Ready"]                                  \* R3
\* every card that changed gets its movement comment
LastOf(c)     == [x \in Tasks |-> IF c[x] # card[x] THEN c[x] ELSE last[x]]
\* I13: the label follows the card; a card frozen from Blocked keeps it (M45)
LabelDue(t)   == card[t] = "Blocked" \/ frozenFrom[t] = "Blocked"

\* T16, B61: the state of a parent, derived from its children in the cards c
\* and from its own recorded state `base`.  Backlog until a child has
\* started; then InProgress until every child is Done or Cancelled; then
\* Done.  A frozen child counts as open (M46).  All children Cancelled: the
\* owner is asked, and the parent stays as recorded.
KidClosed(c, k) == c[k] = "Done" \/ (c[k] = "Cancelled" /\ (FrozenOpenOn => ~Frozen(k)))
Derived(c, base, p) ==
    LET allClosed == \A k \in Kids(p) : KidClosed(c, k)
        anyDone   == \E k \in Kids(p) : c[k] = "Done"
        started   == base = "InProgress" \/ \E k \in Kids(p) : c[k] \in {"InProgress", "InReview", "Done"}
    IN  IF allClosed /\ anyDone THEN "Done"
        ELSE IF allClosed THEN base
        ELSE IF started THEN "InProgress"
        ELSE "Backlog"
\* the cards c with every parent in its derived state (a "derivada" comment)
\* P: the parents that this step derives (a run: all of them; a chat: those
\* above the cards it moved or settled)
WithDerived(c, P) == [t \in Tasks |->
                        IF DeriveOn /\ t \in P THEN Derived(c, last[t], t) ELSE c[t]]
DerivedLast(c, P) == [t \in Tasks |-> IF DeriveOn /\ t \in P THEN c[t] ELSE last[t]]

-----------------------------------------------------------------------------
(* The decision of a run about moves by hand (T19, M56-61), on a snapshot. *)
(* H is the function of sources: H[t] is the "de" of the "manual" comment, *)
(* or NoState when the card was not moved by hand.                         *)

Moved(H, t) == H[t] # NoState

\* M23, case 3: the card was final (Done, or a Cancelled that is not frozen)
WasFinalSrc(H, t) == H[t] = "Done" \/ (H[t] = "Cancelled" /\ ~Frozen(t))

\* M14-22: what must already be there in the new state
Needs(H, t) ==
    CASE card[t] = "Backlog"    -> TRUE
      [] card[t] = "Ready"      -> (Case6On => Assignee[t] # NoOne)
      [] card[t] = "InProgress" -> /\ (Case6On => Assignee[t] # NoOne)
                                   /\ (Case4On => CanStart(t))
      [] card[t] = "InReview"   -> /\ (Case6On => Assignee[t] # NoOne)
                                   /\ (Case5On => (report[t] /\ ~untested[t] /\ ~late[t]))   \* M19
      [] card[t] = "Blocked"    -> /\ (Case6On => Assignee[t] # NoOne)
                                   /\ (Case7On => H[t] \in {"Ready", "InProgress", "InReview"})
      [] card[t] = "Done"       -> (Case1On => merged[t])
      [] card[t] = "Cancelled"  -> TRUE

\* Step 2 of the order: the conditions that depend on the card alone
Back2(H, t) == Moved(H, t) /\ ((Case3On /\ WasFinalSrc(H, t)) \/ ~Needs(H, t))

\* M40: put back to the source, except under the guard of the limit
\* the person's cards in InProgress that were not moved there by hand
Cur2(H, t) == {u \in Others(t) : card[u] = "InProgress" /\ ~Moved(H, u)}
Guarded2(H, t) == GuardPutBackOn /\ H[t] = "InProgress" /\ Cur2(H, t) # {}
\* Draft A-53 (b): the cards of a person that step 2 would put back to
\* InProgress with no card of theirs there.  Of two or more, one goes there
\* (the draft says the one that started last; the order of starts is not in
\* the state, so the check takes a fixed one) and the others are placed by
\* the returned-work rule as if that one were InProgress.
Cand(H, p)  == {t \in Mine(p) : Back2(H, t) /\ H[t] = "InProgress" /\ ~Guarded2(H, t)}
Win(H, p)   == CHOOSE t \in Cand(H, p) : TRUE
Loser(H, t) == /\ PutBackOneOn /\ Assignee[t] # NoOne
               /\ t \in Cand(H, Assignee[t])
               /\ Cardinality(Cand(H, Assignee[t])) >= 2
               /\ t # Win(H, Assignee[t])
Target2(H, t) ==
    IF Guarded2(H, t)
    THEN (IF \A u \in Cur2(H, t) : First(t, u) THEN "InProgress" ELSE "Ready")   \* R2, R3
    ELSE IF Loser(H, t)
    THEN (IF First(t, Win(H, Assignee[t])) THEN "InProgress" ELSE "Ready")
    ELSE IF /\ PutBackOneOn /\ PreemptOn /\ Assignee[t] # NoOne
            /\ t \in Cand(H, Assignee[t])
            /\ \E l \in Cand(H, Assignee[t]) : Loser(H, l) /\ First(l, t)
    THEN "Ready"
    ELSE H[t]
\* T06: the current task makes room for a card that is put back first (R2)
Displaced2(H, u) ==
    /\ PreemptOn /\ ~Moved(H, u) /\ card[u] = "InProgress"
    /\ \E t \in Others(u) : Back2(H, t) /\ Guarded2(H, t) /\ Target2(H, t) = "InProgress"

After2(H, t) == IF Back2(H, t) THEN Target2(H, t)
                ELSE IF Displaced2(H, t) THEN "Ready"
                ELSE card[t]

\* Step 3 of the order: the limit, per person, on the result of step 2
E3(H, p)      == {t \in Mine(p) : After2(H, t) = "InProgress"}
ByHand3(H, p) == {t \in E3(H, p) : Moved(H, t) /\ ~Back2(H, t)}
NotBy3(H, p)  == E3(H, p) \ ByHand3(H, p)
Back3(H, t) ==
    /\ LimitOn
    /\ Assignee[t] # NoOne
    /\ t \in ByHand3(H, Assignee[t])
    /\ \/ NotBy3(H, Assignee[t]) # {}
       \/ Cardinality(ByHand3(H, Assignee[t])) >= 2

\* T25: the table is not applied to a parent; found moved, it goes back to
\* its recorded state, and the end of the run derives it from its children
Settled(H, t) == IF t \in Parents THEN (IF Moved(H, t) THEN H[t] ELSE card[t])
                 ELSE IF Back3(H, t) THEN H[t] ELSE After2(H, t)

\* The moves by hand found among the cards of S
Found(S) == [t \in Tasks |-> IF t \in S /\ card[t] # last[t] THEN last[t] ELSE NoState]

\* T19, T22, T23, T24: what a run or a chat writes when it settles the
\* moves by hand found among the cards of S.  The decision is taken on the
\* snapshot and written at once (M61); the order of the single writes is
\* not represented.
Settle(S) ==
    LET H   == Found(S)
        Fin == [t \in Tasks |-> Settled(H, t)]
        \* kept: found moved, and it stays where the hand put it
        Kp  == [t \in Tasks |-> Moved(H, t) /\ Fin[t] = card[t]]
        \* T24, M45: kept in Cancelled, the card is frozen and remembers its
        \* source; M50: kept elsewhere, it is no longer frozen.  A card that
        \* was not found moved keeps what is recorded about it.
        Fz  == [t \in Tasks |->
                 IF ~Moved(H, t) THEN frozenFrom[t]
                 ELSE IF Fin[t] # "Cancelled"
                 THEN (IF LapseOn THEN NoState ELSE frozenFrom[t])
                 ELSE IF Kp[t] THEN (IF FreezeOn THEN H[t] ELSE NoState)
                 ELSE frozenFrom[t]]
    IN  /\ card' = Fin
        \* the "manual" comment, then for a put-back the "restauracion" comment
        /\ last' = [t \in Tasks |->
                      IF ~Moved(H, t) THEN (IF Fin[t] # card[t] THEN Fin[t] ELSE last[t])
                      ELSE IF RecordOn \/ Kp[t] THEN Fin[t]
                      ELSE card[t]]
        \* T23: kept in Blocked, the agent gives the label; kept out of it, the
        \* label goes; a card frozen from Blocked keeps it (M45)
        /\ label' = [t \in Tasks |->
                      IF ~Moved(H, t) THEN label[t]
                      ELSE Fin[t] = "Blocked" \/ Fz[t] = "Blocked"]
        /\ frozenFrom' = Fz
        /\ blockedFrom' = [t \in Tasks |->
              IF ~Moved(H, t) THEN blockedFrom[t]
              ELSE IF Fin[t] = "Blocked"
              THEN (IF Kp[t] THEN H[t] ELSE blockedFrom[t])          \* M20
              ELSE IF Fin[t] = "Cancelled" /\ Fz[t] # NoState
              THEN blockedFrom[t]       \* the card comment stays while frozen
              ELSE NoState]
        \* M50: the question to the owner lapses with the frozen state
        /\ answer' = [t \in Tasks |->
              IF Moved(H, t) /\ Fz[t] = NoState THEN "none" ELSE answer[t]]
        \* TS25: a card found in Ready or InProgress without scoring values
        \* gets them, kept or put back
        /\ confirmed' = PostIn(Fin, {t \in Tasks : Moved(H, t)})

-----------------------------------------------------------------------------
(* Initial state *)

Init ==
    /\ card        = [t \in Tasks |-> "Backlog"]
    /\ last        = [t \in Tasks |-> "Backlog"]
    /\ chat        = NoState
    /\ chatFirst   = FALSE
    /\ chatPar     = {}
    /\ merged      = [t \in Tasks |-> FALSE]
    /\ report      = [t \in Tasks |-> FALSE]
    /\ confirmed   = [t \in Tasks |-> FALSE]
    /\ frozenFrom  = [t \in Tasks |-> NoState]
    /\ blockedFrom = [t \in Tasks |-> NoState]
    /\ cancelOK    = [t \in Tasks |-> FALSE]
    /\ answer      = [t \in Tasks |-> "none"]
    /\ ownerSaid   = [t \in Tasks |-> FALSE]
    /\ wasFinal    = [t \in Tasks |-> NoState]
    /\ phase       = "idle"
    /\ fresh       = TRUE
    /\ budget      = MaxHand
    /\ untested    = [t \in Tasks |-> FALSE]
    /\ late        = [t \in Tasks |-> FALSE]
    /\ outOfTurn   = [t \in Tasks |-> FALSE]
    /\ bsig        = [t \in Tasks |-> "none"]
    /\ label       = [t \in Tasks |-> FALSE]
    /\ closed      = [t \in Tasks |-> FALSE]
    /\ approval    = [t \in Tasks |-> FALSE]
    /\ head        = [t \in Tasks |-> 0]
    /\ asked       = [t \in Tasks |-> 0]
    /\ apprAt      = [t \in Tasks |-> 0]
    /\ stream      = [s \in Streams |-> IF s \in Movable THEN "none" ELSE "active"]
    /\ life        = NoState

-----------------------------------------------------------------------------
(* Human steps, between runs only *)

\* T21: a move by hand.  No guard, no signal, no movement comment.
MoveByHand(t, s) ==
    /\ phase = "idle"
    /\ budget > 0
    /\ OnBoard(t)
    /\ s # card[t]
    /\ card'   = [card EXCEPT ![t] = s]
    /\ budget' = budget - 1
    /\ fresh'  = FALSE
    /\ UNCHANGED <<vLife, last, vChat, merged, vRep, confirmed, frozenFrom,
                   blockedFrom, cancelOK, answer, ownerSaid, wasFinal, phase, vSig>>

\* T07 (signal): the member reports a task done.  For the InProgress task
\* it is a report in turn; for a task in Ready or Blocked it is work out of
\* turn (H39).  shown: the report shows the task's tests (H30).
MemberReports(t, shown) ==
    /\ phase = "idle"
    /\ OnBoard(t)
    /\ Assignee[t] # NoOne
    /\ last[t] = card[t]
    /\ \/ card[t] = "InProgress"
       \/ "turn" \in Env /\ card[t] \in {"Ready", "Blocked"}
    /\ shown \/ ("tests" \in Env /\ t \in Scored)
    /\ ~report[t] /\ ~merged[t]
    /\ report'   = [report EXCEPT ![t] = TRUE]
    /\ untested' = [untested EXCEPT ![t] = ~shown]
    /\ late'     = [late EXCEPT ![t] = card[t] # "InProgress"]
    /\ fresh'    = FALSE
    /\ UNCHANGED <<vLife, card, last, vChat, merged, confirmed, frozenFrom,
                   blockedFrom, cancelOK, answer, ownerSaid, wasFinal, phase,
                   budget, vSig>>

\* The owner confirms the scoring values of a task (TS21)
OwnerConfirms(t) ==
    /\ phase = "idle"
    /\ ~AgentValuesOn       \* since 2026-12-18 the agent sets the values (TS21)
    /\ t \in Scored
    /\ ~confirmed[t]
    /\ confirmed' = [confirmed EXCEPT ![t] = TRUE]
    /\ fresh'     = FALSE
    /\ UNCHANGED <<vLife, card, last, vChat, merged, vRep, frozenFrom,
                   blockedFrom, cancelOK, answer, ownerSaid, wasFinal, phase,
                   budget, vSig>>

\* T11 (decision): the owner confirms that a task is cancelled
OwnerCancels(t) ==
    /\ phase = "idle"
    /\ t \notin Parents
    /\ OnBoard(t)
    /\ ~cancelOK[t]
    /\ wasFinal[t] = NoState
    /\ cancelOK' = [cancelOK EXCEPT ![t] = TRUE]
    /\ fresh'    = FALSE
    /\ UNCHANGED <<vLife, card, last, vChat, merged, vRep, confirmed,
                   frozenFrom, blockedFrom, answer, ownerSaid, wasFinal,
                   phase, budget, vSig>>

\* T24 (decision): the owner answers yes or no to a frozen card
OwnerAnswers(t, a) ==
    /\ phase = "idle"
    /\ Frozen(t) /\ card[t] = "Cancelled" /\ last[t] = "Cancelled"
    /\ answer[t] = "none"
    /\ answer' = [answer EXCEPT ![t] = a]
    /\ fresh'  = FALSE
    /\ UNCHANGED <<vLife, card, last, vChat, merged, vRep, confirmed,
                   frozenFrom, blockedFrom, cancelOK, ownerSaid, wasFinal,
                   phase, budget, vSig>>

\* T04, T05 (signal): the assignee or the owner says the task is blocked, or
\* unblocked, with a comment or with the label (K9, K17)
Signals(t, s) ==
    /\ "block" \in Env
    /\ phase = "idle"
    /\ OnBoard(t)
    /\ Assignee[t] # NoOne
    /\ last[t] = card[t]
    /\ bsig[t] = "none"
    /\ \/ s = "block"   /\ card[t] \in {"Ready", "InProgress", "InReview"}
       \/ s = "unblock" /\ card[t] = "Blocked"
    /\ bsig'  = [bsig EXCEPT ![t] = s]
    /\ fresh' = FALSE
    /\ UNCHANGED <<vLife, card, last, vChat, merged, vRep, confirmed, frozenFrom,
                   blockedFrom, cancelOK, answer, ownerSaid, wasFinal, phase,
                   budget, outOfTurn, label, closed, approval, vCom>>

\* K9: someone else sets or removes the label; that is not a signal
StrangerLabel(t) ==
    /\ "label" \in Env
    /\ phase = "idle"
    /\ OnBoard(t)
    /\ label[t] = LabelDue(t)
    /\ label' = [label EXCEPT ![t] = ~label[t]]
    /\ fresh' = FALSE
    /\ UNCHANGED <<vLife, card, last, vChat, merged, vRep, confirmed, frozenFrom,
                   blockedFrom, cancelOK, answer, ownerSaid, wasFinal, phase,
                   budget, outOfTurn, bsig, closed, approval, vCom>>

\* T09 (decision): the owner approves a sensitive task that waits in InReview
OwnerApproves(t) ==
    /\ "sens" \in Env
    /\ phase = "idle"
    /\ Live(t)
    /\ Held(t) /\ last[t] = "InReview" /\ report[t]
    /\ approval' = [approval EXCEPT ![t] = TRUE]
    \* H45: he approves the commit the agent named; before 4d1fa90: what is there
    /\ apprAt'   = [apprAt EXCEPT ![t] = IF CommitOn THEN asked[t] ELSE head[t]]
    /\ fresh'    = FALSE
    /\ UNCHANGED <<vLife, card, last, vChat, merged, vRep, confirmed, frozenFrom,
                   blockedFrom, cancelOK, answer, ownerSaid, wasFinal, phase,
                   budget, outOfTurn, bsig, label, closed, head, asked>>

\* (signal) the assignee pushes a commit to the PR of a sensitive task that
\* is not merged yet, while the task is being worked on or reviewed
Push(t) ==
    /\ "push" \in Env
    /\ phase = "idle"
    /\ OnBoard(t)
    /\ t \in Sensitive
    /\ ~merged[t]
    /\ card[t] \in {"InProgress", "InReview"}
    /\ head[t] < 2
    /\ head'  = [head EXCEPT ![t] = head[t] + 1]
    /\ fresh' = FALSE
    /\ UNCHANGED <<vLife, card, last, vChat, merged, vRep, confirmed, frozenFrom,
                   blockedFrom, cancelOK, answer, ownerSaid, wasFinal, phase,
                   budget, outOfTurn, bsig, label, closed, approval, asked, apprAt>>

\* H15: anyone can close an issue
ClosesIssue(t) ==
    /\ "issue" \in Env
    /\ phase = "idle"
    /\ OnBoard(t)
    /\ card[t] # "Backlog"
    /\ ~closed[t]
    /\ closed' = [closed EXCEPT ![t] = TRUE]
    /\ fresh'  = FALSE
    /\ UNCHANGED <<vLife, card, last, vChat, merged, vRep, confirmed, frozenFrom,
                   blockedFrom, cancelOK, answer, ownerSaid, wasFinal, phase,
                   budget, outOfTurn, bsig, label, approval, vCom>>

-----------------------------------------------------------------------------
(* The run of the agent *)

\* T19: the run finds every move by hand and settles it
RunSettle ==
    /\ phase = "idle"
    /\ Settle(LT)
    \* the phase of the repairs is entered only when there is one to make
    /\ phase'  = IF \E t \in LT : (RepairOn /\ merged[t] /\ (card'[t] # "Done" \/ ~closed[t]))
                                      \/ (ReopenOn /\ closed[t] /\ ~merged[t] /\ ~ownerSaid[t])
                 THEN "hygiene" ELSE "answers"
    /\ fresh'  = FALSE
    /\ budget' = MaxHand
    /\ UNCHANGED <<vLife, vChat, merged, vRep, cancelOK,
                   ownerSaid, wasFinal, outOfTurn, bsig, closed, approval, vCom>>

\* A chat: the owner asks the agent to start task t for its person.
\* M53: before it moves the card, the chat makes the comparison for that
\* card and for every card of its person, and settles what it finds.
ChatStart(t, first) ==
    /\ "chat" \in Env
    /\ phase = "idle"
    /\ Live(t)
    /\ Assignee[t] # NoOne
    /\ card[t] = "Ready"
    /\ LET PS == {ParentOf[u] : u \in {t} \cup {v \in Mine(Assignee[t]) : card[v] # last[v]}} \ {NoOne}
       IN  /\ Settle(IF ChatCompareOn
                     THEN Mine(Assignee[t]) \cup (IF ChatParentsOn THEN PS ELSE {})
                     ELSE {})
           /\ chatPar' = PS
    /\ chat'      = t
    /\ chatFirst' = first
    /\ phase'     = "chat"
    /\ fresh'     = FALSE
    /\ UNCHANGED <<vLife, merged, vRep, cancelOK, ownerSaid, wasFinal,
                   budget, outOfTurn, bsig, closed, approval, vCom>>

\* C10: the task goes first only on the owner's word; the current task is
\* moved to the top of Ready before it (T06)
ChatOut(u) ==
    /\ phase = "chat"
    /\ Startable(chat)
    /\ chatFirst
    /\ u \in Others(chat) /\ card[u] = "InProgress"
    /\ card' = [card EXCEPT ![u] = "Ready"]
    /\ last' = [last EXCEPT ![u] = "Ready"]
    /\ UNCHANGED <<vLife, vChat, merged, vRep, confirmed, frozenFrom,
                   blockedFrom, cancelOK, answer, ownerSaid, wasFinal, phase,
                   fresh, budget, vSig>>

\* C10, the guard: the task starts only if the person has nothing InProgress
ChatIn ==
    /\ phase = "chat"
    /\ Startable(chat)
    /\ ChatGuardOn => \A u \in Others(chat) : card[u] # "InProgress"
    /\ card'  = WithDerived([card EXCEPT ![chat] = "InProgress"], chatPar)
    /\ last'  = [t \in Tasks |-> IF t = chat THEN "InProgress" ELSE DerivedLast(card', chatPar)[t]]
    /\ chat'  = NoState
    /\ chatPar' = {}
    /\ chatFirst' = FALSE
    /\ phase' = "idle"
    /\ confirmed' = PostIn(card', {chat})
    /\ UNCHANGED <<vLife, merged, vRep, frozenFrom, blockedFrom,
                   cancelOK, answer, ownerSaid, wasFinal, fresh, budget, vSig>>

\* The task cannot start (any more), or the person is busy and the owner did
\* not say "first": the task stays where it is
ChatStay ==
    /\ phase = "chat"
    /\ \/ ~Startable(chat)
       \/ (~chatFirst /\ \E u \in Others(chat) : card[u] = "InProgress")
    /\ card'  = WithDerived(card, chatPar)
    /\ last'  = DerivedLast(card', chatPar)
    /\ chat'  = NoState
    /\ chatPar' = {}
    /\ chatFirst' = FALSE
    /\ phase' = "idle"
    /\ UNCHANGED <<vLife, merged, vRep, confirmed, frozenFrom,
                   blockedFrom, cancelOK, answer, ownerSaid, wasFinal, fresh,
                   budget, vSig>>

\* T17: the PR is merged and the card or the issue lags: repaired toward the
\* merge, which defines done (H17).  Applied before anything else of the run.
NeedsRepair(t) == Live(t) /\ RepairOn /\ merged[t] /\ (card[t] # "Done" \/ ~closed[t])
Repair(t) ==
    /\ phase = "hygiene"
    /\ NeedsRepair(t)
    /\ card'   = [card EXCEPT ![t] = "Done"]
    /\ last'   = [last EXCEPT ![t] = "Done"]
    /\ closed' = [closed EXCEPT ![t] = TRUE]
    /\ label'  = [label EXCEPT ![t] = FALSE]
    /\ bsig'   = [bsig EXCEPT ![t] = "none"]
    /\ frozenFrom'  = [frozenFrom EXCEPT ![t] = NoState]
    /\ blockedFrom' = [blockedFrom EXCEPT ![t] = NoState]
    /\ answer'   = [answer EXCEPT ![t] = "none"]
    /\ cancelOK' = [cancelOK EXCEPT ![t] = FALSE]
    /\ ClearRep(t)
    /\ UNCHANGED <<vLife, vChat, merged, confirmed, ownerSaid, wasFinal, phase, fresh,
                   budget, outOfTurn, approval, vCom>>

\* T12: an issue closed by someone else, with no merged PR, is reopened; one
\* the agent closed for a cancelled task stays closed (H19)
NeedsReopen(t) == Live(t) /\ ReopenOn /\ closed[t] /\ ~merged[t] /\ ~ownerSaid[t]
Reopen(t) ==
    /\ phase = "hygiene"
    /\ NeedsReopen(t)
    /\ closed' = [closed EXCEPT ![t] = FALSE]
    /\ UNCHANGED <<vLife, card, last, vChat, merged, vRep, confirmed, frozenFrom,
                   blockedFrom, cancelOK, answer, ownerSaid, wasFinal, phase,
                   fresh, budget, outOfTurn, bsig, label, approval, vCom>>

HygieneDone ==
    /\ phase = "hygiene"
    /\ \A t \in Tasks : ~NeedsRepair(t) /\ ~NeedsReopen(t)
    /\ phase' = "answers"
    /\ UNCHANGED <<vLife, card, last, vChat, merged, vRep, confirmed,
                   frozenFrom, blockedFrom, cancelOK, answer, ownerSaid,
                   wasFinal, fresh, budget, vSig>>

\* T24: what the owner's yes or no to a frozen card does
AnswerDo(t, a) ==
    /\ IF a = "yes"
       THEN \* M48: the "cancelacion" comment, Cancelled -> Cancelled; final
            /\ frozenFrom'  = [frozenFrom EXCEPT ![t] = NoState]
            /\ blockedFrom' = [blockedFrom EXCEPT ![t] = NoState]
            /\ ownerSaid'   = [ownerSaid EXCEPT ![t] = TRUE]
            /\ closed'      = [closed EXCEPT ![t] = TRUE]
            /\ label'       = [label EXCEPT ![t] = FALSE]
            /\ bsig'        = [bsig EXCEPT ![t] = "none"]
            /\ ClearRep(t)
            /\ UNCHANGED <<card, last, confirmed>>
       ELSE \* M49: back to the state it came from, under the guard
            LET c == IF GuardAnswerOn /\ frozenFrom[t] = "InProgress"
                     THEN PlaceIn(card, t)
                     ELSE [card EXCEPT ![t] = frozenFrom[t]]
            IN  /\ card' = c
                /\ last' = LastOf(c)
                /\ frozenFrom'  = [frozenFrom EXCEPT ![t] = NoState]
                /\ blockedFrom' = [blockedFrom EXCEPT ![t] =
                                     IF c[t] = "Blocked" THEN blockedFrom[t] ELSE NoState]
                /\ confirmed' = PostIn(c, {t})
                /\ UNCHANGED <<ownerSaid, vRep, closed, label, bsig>>
    /\ answer' = [answer EXCEPT ![t] = "none"]

\* T24: a run carries out the owner's answer
Answer(t) ==
    /\ phase = "answers"
    /\ Live(t)
    /\ answer[t] # "none"
    /\ AnswerDo(t, answer[t])
    /\ UNCHANGED <<vLife, vChat, merged, cancelOK, wasFinal, phase,
                   fresh, budget, outOfTurn, approval, vCom>>

AnswersDone ==
    /\ phase = "answers"
    /\ \A t \in LT : answer[t] = "none"
    /\ phase' = "cancel"
    /\ UNCHANGED <<vLife, card, last, vChat, merged, vRep, confirmed,
                   frozenFrom, blockedFrom, cancelOK, answer, ownerSaid,
                   wasFinal, fresh, budget, vSig>>

\* T11: the agent carries out a cancelling the owner confirmed
Cancel(t) ==
    /\ phase = "cancel"
    /\ Live(t)
    /\ cancelOK[t]
    /\ IF FinalNow(t)
       THEN UNCHANGED <<card, last, frozenFrom, blockedFrom, ownerSaid, vRep,
                        closed, label, bsig>>
       ELSE /\ card' = [card EXCEPT ![t] = "Cancelled"]
            /\ last' = [last EXCEPT ![t] = "Cancelled"]
            /\ frozenFrom'  = [frozenFrom EXCEPT ![t] = NoState]
            /\ blockedFrom' = [blockedFrom EXCEPT ![t] = NoState]
            /\ ownerSaid'   = [ownerSaid EXCEPT ![t] = TRUE]
            /\ closed'      = [closed EXCEPT ![t] = TRUE]
            /\ label'       = [label EXCEPT ![t] = FALSE]
            /\ bsig'        = [bsig EXCEPT ![t] = "none"]
            /\ ClearRep(t)
    /\ cancelOK' = [cancelOK EXCEPT ![t] = FALSE]
    /\ UNCHANGED <<vLife, vChat, merged, confirmed, answer, wasFinal, phase,
                   fresh, budget, outOfTurn, approval, vCom>>

CancelDone ==
    /\ phase = "cancel"
    /\ \A t \in LT : ~cancelOK[t]
    /\ phase' = "review"
    /\ UNCHANGED <<vLife, card, last, vChat, merged, vRep, confirmed,
                   frozenFrom, blockedFrom, cancelOK, answer, ownerSaid,
                   wasFinal, fresh, budget, vSig>>

\* T07, T08, T09: the report is reviewed and passes: the bot merges, the
\* issue is closed, card -> Done.  A sensitive task only with the approval.
CanMerge(t) == /\ Reviewable(t)
               /\ ApprovalOn => (t \in Sensitive => approval[t])
               \* H45: only while the head is the commit he approved
               /\ (CommitOn /\ CommitGuardOn /\ t \in Sensitive) => head[t] = apprAt[t]
\* H45: a push after the approval makes it lapse.  The agent comments
\* "Aprobacion vencida", merges nothing, reviews the new commit and, if it
\* passes, asks again, naming it; the card does not move.  The review before
\* the ask is not a separate step here: the run that merges reviews the head.
Lapsable(t) == /\ CommitOn /\ Live(t) /\ t \in Sensitive
               /\ approval[t] /\ ~merged[t] /\ head[t] # apprAt[t]
Lapse(t) ==
    /\ phase = "review"
    /\ Lapsable(t)
    /\ approval' = [approval EXCEPT ![t] = FALSE]
    /\ asked'    = [asked EXCEPT ![t] = head[t]]
    /\ UNCHANGED <<vLife, card, last, vChat, merged, vRep, confirmed, frozenFrom,
                   blockedFrom, cancelOK, answer, ownerSaid, wasFinal, phase, fresh,
                   budget, outOfTurn, bsig, label, closed, head, apprAt>>
ReviewPass(t) ==
    /\ phase = "review"
    /\ CanMerge(t)
    /\ merged' = [merged EXCEPT ![t] = TRUE]
    /\ card'   = [card EXCEPT ![t] = "Done"]
    /\ last'   = [last EXCEPT ![t] = "Done"]
    /\ closed' = [closed EXCEPT ![t] = TRUE]
    /\ ClearRep(t)
    /\ UNCHANGED <<vLife, vChat, confirmed, frozenFrom, blockedFrom, cancelOK,
                   answer, ownerSaid, wasFinal, phase, fresh, budget,
                   outOfTurn, bsig, label, approval, vCom>>

\* The one interruption represented: a run that stops right after the merge,
\* before the issue is closed and the card moved.  T17 repairs it.
MergeCut(t) ==
    /\ "cut" \in Env
    /\ phase = "review"
    /\ CanMerge(t)
    /\ merged' = [merged EXCEPT ![t] = TRUE]
    /\ ClearRep(t)
    /\ phase'  = "idle"
    /\ UNCHANGED <<vLife, card, last, vChat, confirmed, frozenFrom, blockedFrom, cancelOK,
                   answer, ownerSaid, wasFinal, fresh, budget, vSig>>

\* T07, T09: a sensitive task passes the review and waits in InReview for
\* the owner's approval; the report stays on record
ReviewHold(t) ==
    /\ phase = "review"
    /\ Reviewable(t)
    /\ t \in Sensitive /\ ~approval[t]
    /\ card[t] = "InProgress"
    /\ card' = [card EXCEPT ![t] = "InReview"]
    /\ last' = [last EXCEPT ![t] = "InReview"]
    \* H45: the agent asks for the approval naming the commit at the head
    /\ asked' = IF CommitOn THEN [asked EXCEPT ![t] = head[t]] ELSE asked
    /\ UNCHANGED <<vLife, vChat, merged, vRep, confirmed, frozenFrom, blockedFrom, cancelOK,
                   answer, ownerSaid, wasFinal, phase, fresh, budget,
                   outOfTurn, bsig, label, closed, approval, head, apprAt>>

\* T10: the review fails; the returned-work rule places the task (R1-R3).
\* Also: the owner returns a task that waited for his approval.
ReviewFail(t) ==
    /\ phase = "review"
    /\ Reviewable(t) \/ (Live(t) /\ Held(t) /\ report[t] /\ Assignee[t] # NoOne)
    /\ LET c == IF card[t] = "InReview" THEN PlaceIn(card, t) ELSE card
       IN  /\ card' = c
           /\ last' = LastOf(c)
    /\ ClearRep(t)
    /\ approval' = [approval EXCEPT ![t] = FALSE]
    /\ confirmed' = PostIn(card', {t})
    /\ UNCHANGED <<vLife, vChat, merged, frozenFrom, blockedFrom,
                   cancelOK, answer, ownerSaid, wasFinal, phase, fresh, budget,
                   outOfTurn, bsig, label, closed, vCom>>

\* T07d: a "done" on a scored task without its tests: the agent asks, and
\* nothing is reviewed
AskTests(t) ==
    /\ phase = "review"
    /\ Askable(t)
    /\ ClearRep(t)
    /\ UNCHANGED <<vLife, card, last, vChat, merged, confirmed, frozenFrom, blockedFrom,
                   cancelOK, answer, ownerSaid, wasFinal, phase, fresh, budget, vSig>>

\* T07b: work out of turn: the card does not move, nothing is reviewed, the
\* report stays pending, and the task is marked
MarkOut(t) ==
    /\ phase = "review"
    /\ Markable(t)
    /\ outOfTurn' = [outOfTurn EXCEPT ![t] = TRUE]
    /\ UNCHANGED <<vLife, card, last, vChat, merged, vRep, confirmed, frozenFrom, blockedFrom,
                   cancelOK, answer, ownerSaid, wasFinal, phase, fresh, budget,
                   bsig, label, closed, approval, vCom>>

ReviewDone ==
    /\ phase = "review"
    /\ \A t \in Tasks : ~Reviewable(t) /\ ~Askable(t) /\ ~Markable(t) /\ ~Lapsable(t)
    \* the phase of the signals is entered only when there is one to handle
    /\ phase' = IF \E t \in LT : (BlocksOn /\ bsig[t] # "none" /\ ~Frozen(t))
                                      \/ (LabelOn /\ label[t] # LabelDue(t))
                                      \/ (~ValidOn /\ label[t])
                THEN "blocks" ELSE "promote"
    /\ UNCHANGED <<vLife, card, last, vChat, merged, vRep, confirmed,
                   frozenFrom, blockedFrom, cancelOK, answer, ownerSaid,
                   wasFinal, fresh, budget, vSig>>

\* T04: a valid "blocked" signal.  The card goes to Blocked and remembers
\* where it came from (K12).  A frozen card waits for the owner (M45).
Block(t) ==
    /\ phase = "blocks" /\ BlocksOn
    /\ Live(t)
    /\ bsig[t] = "block" /\ ~Frozen(t)
    /\ IF /\ card[t] # "Blocked"
          /\ BlockSrcOn => card[t] \in {"Ready", "InProgress", "InReview"}
       THEN /\ card' = [card EXCEPT ![t] = "Blocked"]
            /\ last' = [last EXCEPT ![t] = "Blocked"]
            /\ blockedFrom' = [blockedFrom EXCEPT ![t] = card[t]]
            /\ label' = [label EXCEPT ![t] = TRUE]
       ELSE UNCHANGED <<card, last, blockedFrom, label>>
    /\ bsig' = IF OnceOn THEN [bsig EXCEPT ![t] = "none"] ELSE bsig
    /\ UNCHANGED <<vLife, vChat, merged, vRep, confirmed, frozenFrom, cancelOK, answer,
                   ownerSaid, wasFinal, phase, fresh, budget, outOfTurn, closed, approval, vCom>>

\* T05, T05b: a valid "unblocked" signal.  Blocked from InReview, the card
\* goes back to InReview; otherwise the returned-work rule places it.
Unblock(t) ==
    /\ phase = "blocks" /\ BlocksOn
    /\ Live(t)
    /\ bsig[t] = "unblock" /\ ~Frozen(t)
    /\ IF card[t] = "Blocked"
       THEN LET c == IF UnblockRevOn /\ blockedFrom[t] = "InReview"
                     THEN [card EXCEPT ![t] = "InReview"]
                     ELSE PlaceIn(card, t)
            IN  /\ card' = c
                /\ last' = LastOf(c)
                /\ blockedFrom' = [blockedFrom EXCEPT ![t] = NoState]
                /\ label' = [label EXCEPT ![t] = FALSE]
       ELSE UNCHANGED <<card, last, blockedFrom, label>>
    /\ bsig' = IF OnceOn THEN [bsig EXCEPT ![t] = "none"] ELSE bsig
    /\ confirmed' = PostIn(card', {t})
    /\ UNCHANGED <<vLife, vChat, merged, vRep, frozenFrom, cancelOK, answer,
                   ownerSaid, wasFinal, phase, fresh, budget, outOfTurn, closed, approval, vCom>>

\* Only with ValidOn off: a label somebody else set is taken for a signal
StrayBlock(t) ==
    /\ phase = "blocks" /\ ~ValidOn
    /\ Live(t)
    /\ bsig[t] = "none" /\ label[t]
    /\ card[t] \in {"Ready", "InProgress", "InReview"}
    /\ card' = [card EXCEPT ![t] = "Blocked"]
    /\ last' = [last EXCEPT ![t] = "Blocked"]
    /\ blockedFrom' = [blockedFrom EXCEPT ![t] = card[t]]
    /\ UNCHANGED <<vLife, vChat, merged, vRep, confirmed, frozenFrom, cancelOK, answer,
                   ownerSaid, wasFinal, phase, fresh, budget, vSig>>

\* T18: with no valid signal left, the label is brought in line with the card
BlocksDone ==
    /\ phase = "blocks"
    /\ BlocksOn => \A t \in LT : bsig[t] = "none" \/ Frozen(t)
    /\ ~ValidOn => \A t \in LT : ~(bsig[t] = "none" /\ label[t]
                                   /\ card[t] \in {"Ready", "InProgress", "InReview"})
    /\ label' = IF LabelOn THEN [t \in Tasks |-> IF Live(t) THEN LabelDue(t) ELSE label[t]]
                ELSE label
    /\ phase' = "promote"
    /\ UNCHANGED <<vLife, card, last, vChat, merged, vRep, confirmed,
                   frozenFrom, blockedFrom, cancelOK, answer, ownerSaid,
                   wasFinal, fresh, budget, outOfTurn, bsig, closed, approval, vCom>>

\* T02: at most one promotion per pass, only under the cap of 2 (I02)
Promote(t) ==
    /\ phase = "promote"
    /\ Live(t)
    /\ card[t] = "Backlog"
    /\ Assignee[t] # NoOne
    /\ CanStart(t)                          \* C13: promoted only with its values
    /\ ReadyCount(Assignee[t]) < 2
    /\ card'  = [card EXCEPT ![t] = "Ready"]
    /\ last'  = [last EXCEPT ![t] = "Ready"]
    /\ phase' = "assign"
    /\ confirmed' = PostIn(card', {t})
    /\ UNCHANGED <<vLife, vChat, merged, vRep, frozenFrom,
                   blockedFrom, cancelOK, answer, ownerSaid, wasFinal, fresh,
                   budget, vSig>>

PromoteSkip ==
    /\ phase = "promote"
    /\ phase' = "assign"
    /\ UNCHANGED <<vLife, card, last, vChat, merged, vRep, confirmed,
                   frozenFrom, blockedFrom, cancelOK, answer, ownerSaid,
                   wasFinal, fresh, budget, vSig>>

\* T03: a person with nothing InProgress starts a task that can start
Assign(t) ==
    /\ phase = "assign"
    /\ Startable(t)
    /\ InProg(Assignee[t]) = {}
    /\ card' = [card EXCEPT ![t] = "InProgress"]
    /\ last' = [last EXCEPT ![t] = "InProgress"]
    /\ confirmed' = PostIn(card', {t})
    /\ UNCHANGED <<vLife, vChat, merged, vRep, frozenFrom,
                   blockedFrom, cancelOK, answer, ownerSaid, wasFinal, phase,
                   fresh, budget, vSig>>

NoneToAssign == \A t \in Tasks : ~(Startable(t) /\ InProg(Assignee[t]) = {})

\* T07c: a task whose turn has come with a report pending is reviewed in the
\* same run (after T03, or after T05 in the same run)
AssignLoop ==
    /\ phase = "assign"
    /\ NoneToAssign
    /\ \E t \in Tasks : Reviewable(t) \/ Askable(t)
    /\ phase' = "review"
    /\ UNCHANGED <<vLife, card, last, vChat, merged, vRep, confirmed,
                   frozenFrom, blockedFrom, cancelOK, answer, ownerSaid,
                   wasFinal, fresh, budget, vSig>>

EndRun ==
    /\ phase = "assign"
    /\ ProgressOn => NoneToAssign
    /\ \A t \in Tasks : ~Reviewable(t) /\ ~Askable(t)
    /\ phase' = "idle"
    /\ fresh' = TRUE
    \* T16: parents follow their children, each change with its comment
    /\ card' = WithDerived(card, Parents \cap LT)
    /\ last' = DerivedLast(card', Parents \cap LT)
    /\ wasFinal' = [t \in Tasks |->
                      IF wasFinal[t] # NoState \/ ~Live(t) THEN wasFinal[t]
                      ELSE IF card'[t] = "Done" THEN "Done"
                      ELSE IF card'[t] = "Cancelled" /\ ~Frozen(t) THEN "Cancelled"
                      ELSE NoState]
    /\ UNCHANGED <<vLife, vChat, merged, vRep, confirmed,
                   frozenFrom, blockedFrom, cancelOK, answer, ownerSaid,
                   budget, vSig>>

-----------------------------------------------------------------------------
(* The life of a stream (section 5).  Every move asks the owner first: each *)
(* is a step of a chat, taken when the owner agrees.                         *)

LifeMove(s, from, to) ==
    /\ "life" \in Env
    /\ phase = "idle"
    /\ s \in Movable
    /\ stream[s] = from
    /\ stream' = [stream EXCEPT ![s] = to]
    /\ fresh'  = FALSE
    /\ UNCHANGED <<card, last, vChat, merged, vRep, confirmed, frozenFrom,
                   blockedFrom, cancelOK, answer, ownerSaid, wasFinal, phase,
                   budget, vSig, life>>

Propose(s)  == LifeMove(s, "none", "proposed")       \* S1
Create(s)   == LifeMove(s, "proposed", "active")     \* S2
Resume(s)   == LifeMove(s, "paused", "active")       \* S4
Drop(s)     == LifeMove(s, "proposed", "archived")   \* S6
ReopenS(s)  == LifeMove(s, "archived", "active")     \* S7

\* S3: the owner confirms the pause.  The chat will move cards, so it first
\* makes the comparison for them and for every card of their persons (M53).
PauseStart(s) ==
    /\ "life" \in Env
    /\ phase = "idle"
    /\ s \in Movable
    /\ stream[s] = "active"
    /\ LET W == {t \in TasksOf(s) : card[t] \in {"InProgress", "InReview"} \/ Frozen(t)}
           C == {u \in LT : \E t \in W : u = t \/ (Assignee[t] # NoOne /\ Assignee[u] = Assignee[t])}
       IN  Settle(IF ChatCompareOn
                  THEN C \cup (IF PauseCompareOn THEN TasksOf(s) ELSE {})
                  ELSE {})
    /\ life'  = s
    /\ phase' = "pausing"
    /\ fresh' = FALSE
    /\ UNCHANGED <<vChat, merged, vRep, cancelOK, ownerSaid, wasFinal,
                   budget, outOfTurn, bsig, closed, approval, vCom, stream>>

\* S3a: every task in InReview is answered before the state changes: it
\* passes (for a sensitive task: the owner approves as he confirms the
\* pause) and is merged, or it goes to the top of the person's Ready
PauseReview(t, ok) ==
    /\ phase = "pausing" /\ PauseReviewOn
    /\ StreamOf[t] = life
    /\ card[t] = "InReview"
    /\ IF ok /\ report[t] /\ Assignee[t] # NoOne
       THEN /\ merged'   = [merged EXCEPT ![t] = TRUE]
            /\ closed'   = [closed EXCEPT ![t] = TRUE]
            /\ approval' = [approval EXCEPT ![t] = TRUE]
            \* he approves the commit at the head, named to him in the chat
            /\ apprAt'   = [apprAt EXCEPT ![t] = head[t]]
            /\ card'     = [card EXCEPT ![t] = "Done"]
            /\ last'     = [last EXCEPT ![t] = "Done"]
       ELSE /\ approval' = [approval EXCEPT ![t] = FALSE]
            /\ card'     = [card EXCEPT ![t] = "Ready"]
            /\ last'     = [last EXCEPT ![t] = "Ready"]
            /\ UNCHANGED <<merged, closed, apprAt>>
    /\ ClearRep(t)
    /\ UNCHANGED <<vLife, vChat, confirmed, frozenFrom, blockedFrom, cancelOK,
                   answer, ownerSaid, wasFinal, phase, fresh, budget,
                   outOfTurn, bsig, label, head, asked>>

\* S3a: every frozen card gets the owner's yes or no the same way
PauseAnswer(t, a) ==
    /\ phase = "pausing" /\ PauseReviewOn
    /\ StreamOf[t] = life
    /\ Frozen(t)
    /\ AnswerDo(t, a)
    /\ UNCHANGED <<vLife, vChat, merged, cancelOK, wasFinal, phase,
                   fresh, budget, outOfTurn, approval, vCom>>

\* S3b: the state changes.  InProgress tasks go to the top of Ready, Blocked
\* tasks stay; from here the tasks of the stream count for nobody.
PauseEnd ==
    /\ phase = "pausing"
    /\ PauseReviewOn => \A t \in TasksOf(life) : card[t] # "InReview" /\ ~Frozen(t)
    /\ LET c == [t \in Tasks |->
                   IF PauseMoveOn /\ StreamOf[t] = life /\ card[t] = "InProgress"
                   THEN "Ready" ELSE card[t]]
       IN  /\ card' = c
           /\ last' = LastOf(c)
    /\ stream' = [stream EXCEPT ![life] = "paused"]
    /\ life'   = NoState
    /\ phase'  = "idle"
    /\ UNCHANGED <<vChat, merged, vRep, confirmed, frozenFrom, blockedFrom,
                   cancelOK, answer, ownerSaid, wasFinal, fresh, budget, vSig>>

\* S5: the owner agrees to archive.  L62: the chat first compares every
\* card of the stream, of a paused one too, and settles what it finds as a
\* run would; a put-back moves a card, so the cards of that person are
\* compared with it (M53).  L63 (A-56): in a paused stream only the cards
\* found in Done or Cancelled are settled; the others are left for the
\* first check after a resume.  The stream is archived only if no task is open
\* afterwards; a frozen card is open.  Otherwise it stays as it is, with
\* what the comparison settled.
ArchiveSet(s) ==
    IF ArchivePausedOn /\ stream[s] = "paused"
    THEN {t \in TasksOf(s) : card[t] \in {"Done", "Cancelled"}}
    ELSE
    TasksOf(s) \cup {u \in LT : \E t \in TasksOf(s) :
                        card[t] # last[t] /\ Assignee[t] # NoOne /\ Assignee[u] = Assignee[t]}
NoOpenAfter(s) ==
    \A t \in TasksOf(s) : card'[t] \in {"Done", "Cancelled"} /\ frozenFrom'[t] = NoState
Archive(s) ==
    /\ "life" \in Env
    /\ phase = "idle"
    /\ s \in Movable
    /\ stream[s] \in {"active", "paused"}
    /\ Settle(IF ChatCompareOn /\ ArchiveCompareOn THEN ArchiveSet(s) ELSE {})
    /\ stream' = IF ArchiveGuardOn => NoOpenAfter(s)
                 THEN [stream EXCEPT ![s] = "archived"] ELSE stream
    /\ fresh'  = FALSE
    /\ UNCHANGED <<vChat, merged, vRep, cancelOK, ownerSaid, wasFinal, phase,
                   budget, outOfTurn, bsig, closed, approval, vCom, life>>

-----------------------------------------------------------------------------

Human ==
    \/ \E t \in Tasks, s \in States : MoveByHand(t, s)
    \/ \E t \in Tasks, b \in BOOLEAN : MemberReports(t, b)
    \/ \E t \in Tasks : OwnerConfirms(t) \/ OwnerCancels(t)
    \/ \E t \in Tasks, a \in {"yes", "no"} : OwnerAnswers(t, a)
    \/ \E t \in Tasks, s \in {"block", "unblock"} : Signals(t, s)
    \/ \E t \in Tasks : StrangerLabel(t) \/ OwnerApproves(t) \/ ClosesIssue(t)
    \/ \E t \in Tasks : Push(t)

Chat ==
    \/ \E t \in Tasks, first \in BOOLEAN : ChatStart(t, first)
    \/ \E u \in Tasks : ChatOut(u)
    \/ ChatIn \/ ChatStay

Agent ==
    \/ RunSettle
    \/ \E t \in Tasks : Repair(t) \/ Reopen(t)
    \/ HygieneDone
    \/ \E t \in Tasks : Answer(t)
    \/ AnswersDone
    \/ \E t \in Tasks : Cancel(t)
    \/ CancelDone
    \/ \E t \in Tasks : ReviewPass(t) \/ ReviewFail(t) \/ ReviewHold(t)
    \/ \E t \in Tasks : Lapse(t)
    \/ \E t \in Tasks : AskTests(t) \/ MarkOut(t) \/ MergeCut(t)
    \/ ReviewDone
    \/ \E t \in Tasks : Block(t) \/ Unblock(t) \/ StrayBlock(t)
    \/ BlocksDone
    \/ \E t \in Tasks : Promote(t)
    \/ PromoteSkip
    \/ \E t \in Tasks : Assign(t)
    \/ AssignLoop \/ EndRun

Life ==
    \/ \E s \in Streams : Propose(s) \/ Create(s) \/ Resume(s) \/ Drop(s) \/ ReopenS(s)
    \/ \E s \in Streams : PauseStart(s) \/ Archive(s)
    \/ \E t \in Tasks, ok \in BOOLEAN : PauseReview(t, ok)
    \/ \E t \in Tasks, a \in {"yes", "no"} : PauseAnswer(t, a)
    \/ PauseEnd

Next == Human \/ Chat \/ Agent \/ Life

Spec == Init /\ [][Next]_vars

\* For the liveness properties: the agent's runs happen and go on, and a
\* chat that has started comes to its end.  Nothing is asked of the humans.
ChatEnd  == (\E u \in Tasks : ChatOut(u)) \/ ChatIn \/ ChatStay
LiveSpec == Spec /\ WF_vars(Agent) /\ WF_vars(ChatEnd)

-----------------------------------------------------------------------------
(* Invariants.  All but TypeOK and I15 are stated at the end of a run. *)

TypeOK ==
    /\ card \in [Tasks -> States]
    /\ last \in [Tasks -> States]
    /\ chat \in Tasks \cup {NoState}
    /\ chatFirst \in BOOLEAN
    /\ chatPar \subseteq Tasks
    /\ merged \in [Tasks -> BOOLEAN]
    /\ report \in [Tasks -> BOOLEAN]
    /\ confirmed \in [Tasks -> BOOLEAN]
    /\ frozenFrom \in [Tasks -> States \cup {NoState}]
    /\ blockedFrom \in [Tasks -> States \cup {NoState}]
    /\ cancelOK \in [Tasks -> BOOLEAN]
    /\ answer \in [Tasks -> {"none", "yes", "no"}]
    /\ ownerSaid \in [Tasks -> BOOLEAN]
    /\ wasFinal \in [Tasks -> {NoState, "Done", "Cancelled"}]
    /\ phase \in Phases
    /\ fresh \in BOOLEAN
    /\ budget \in 0..MaxHand
    /\ untested \in [Tasks -> BOOLEAN]
    /\ late \in [Tasks -> BOOLEAN]
    /\ outOfTurn \in [Tasks -> BOOLEAN]
    /\ bsig \in [Tasks -> {"none", "block", "unblock"}]
    /\ label \in [Tasks -> BOOLEAN]
    /\ closed \in [Tasks -> BOOLEAN]
    /\ approval \in [Tasks -> BOOLEAN]
    /\ head \in [Tasks -> 0..2]
    /\ asked \in [Tasks -> 0..2]
    /\ apprAt \in [Tasks -> 0..2]
    /\ stream \in [Streams -> {"none", "proposed", "active", "paused", "archived"}]
    /\ life \in Streams \cup {NoState}

\* I01: at most one InProgress task per person
I01 == fresh => \A p \in Persons : Cardinality(InProg(p)) <= 1

\* I04, the lock: Done implies merged by the bot
I04 == fresh => \A t \in LT \ Parents : card[t] = "Done" => merged[t]

\* I05: a merged PR implies the card in Done and the issue closed
I05 == fresh => \A t \in LT : merged[t] => (card[t] = "Done" /\ closed[t])

\* I06: a closed issue implies a merged PR, or a cancelling the agent carried out
I06 == fresh => \A t \in LT : closed[t] => (merged[t] \/ ownerSaid[t])

\* I12 (the part on the assignee)
I12 == fresh => \A t \in LT \ Parents :
          card[t] \in {"Ready", "InProgress", "InReview", "Blocked"} => Assignee[t] # NoOne

\* I13: after a run the label and the card agree on Blocked
I13 == fresh => \A t \in LT : label[t] = LabelDue(t)

\* I15: a sensitive task is merged only with the owner's approval on record
I15 == \A t \in Sensitive : merged[t] => approval[t]

\* I46 (H45, since 4d1fa90): a sensitive task is merged only at the commit
\* the owner approved.  Nothing is pushed after a merge, so the head is
\* the merged commit (at every state)
I46 == \A t \in Sensitive : merged[t] => head[t] = apprAt[t]

\* I16: a final Cancelled implies the owner confirmed
I16 == fresh => \A t \in LT :
          (card[t] = "Cancelled" /\ ~Frozen(t)) => ownerSaid[t]

\* I20, progress: nobody is idle while a task of theirs can start
I20 == fresh => \A p \in Persons :
          InProg(p) = {} => ~\E t \in Mine(p) : Startable(t)

\* I21 (as a state property): after a run no valid signal is left unhandled.
\* A block or unblock signal waits only on a frozen card; a report waits
\* only out of turn, on a frozen card, or for the owner's approval.
I21 == fresh => \A t \in LT :
          /\ bsig[t] # "none" => Frozen(t)
          /\ report[t] => \/ card[t] \in {"Backlog", "Ready", "Blocked"}
                          \/ Frozen(t)
                          \/ Held(t)

\* I22: Done and a final Cancelled are terminal
I22 == fresh => \A t \in LT :
          wasFinal[t] # NoState => (card[t] = wasFinal[t] /\ ~Frozen(t))

\* I17, I04c: a parent is in its derived state; it is never Ready, and Done
\* exactly when every child is closed and at least one is Done
I17 == fresh => \A p \in Parents \cap LT :
          /\ card[p] \in {"Backlog", "InProgress", "Done"}
          /\ card[p] = "Done" <=>
                (/\ \A k \in Kids(p) : card[k] = "Done" \/ (card[k] = "Cancelled" /\ ~Frozen(k))
                 /\ \E k \in Kids(p) : card[k] = "Done")
          /\ card[p] = "Backlog" =>
                \A k \in Kids(p) : card[k] \notin {"InProgress", "InReview", "Done"}

\* I27: Blocked implies a recorded source that is Ready, InProgress or InReview
I27 == fresh => \A t \in LT :
          card[t] = "Blocked" => blockedFrom[t] \in {"Ready", "InProgress", "InReview"}

\* I30: no task that is scored is InProgress without its scoring values
I30 == fresh => \A t \in LT :
          (card[t] = "InProgress" /\ IsScored(t)) => confirmed[t]

\* I30 at the place of writing (C11): no step of the agent, in a run or in
\* a chat, moves a task to InProgress without its scoring values
ValuesStep ==
    (phase # "idle" \/ phase' # "idle") =>
        \A t \in Tasks :
            (card[t] # "InProgress" /\ card'[t] = "InProgress" /\ IsScored(t))
                => confirmed'[t]
I30s == [][ValuesStep]_vars

\* I35: after a run the latest movement comment says where the card is
I35 == fresh => \A t \in LT : last[t] = card[t]

\* I40, I42: a frozen card is in Cancelled and was never final
I40 == fresh => \A t \in LT : Frozen(t) => (card[t] = "Cancelled" /\ wasFinal[t] = NoState)

\* I14, I23: nothing is left in InReview but a sensitive task, reviewed, that
\* waits for the owner's approval (T09)
NoInReviewLeft == fresh => \A t \in LT :
          card[t] = "InReview" => (t \in Sensitive /\ report[t] /\ ~approval[t])

\* I43, the guard of the limit, at every step of the agent, in a run or in
\* a chat (a human step leaves the phase "idle" before and after)
GuardStep ==
    (phase # "idle" \/ phase' # "idle") =>
        \A t \in Tasks :
            (card[t] # "InProgress" /\ card'[t] = "InProgress" /\ Assignee[t] # NoOne)
                => \A u \in Others(t) : card'[u] # "InProgress"
I43 == [][GuardStep]_vars

\* I44: a "derivada" comment is never written on a parent whose state differs
\* from its latest movement comment.  The steps that derive parents are the
\* end of a run (all parents) and the end of a chat (those in chatPar).
DeriveStep ==
    \A p \in Parents :
        (\/ (phase = "assign" /\ phase' = "idle")
         \/ (phase = "chat" /\ phase' = "idle" /\ p \in chatPar))
            => card[p] = last[p]
I44 == [][DeriveStep]_vars

\* I23: a merge, and an entry into InReview, only for a task that is the
\* person's InProgress task or already in InReview; T05b is the one other
\* entry.  (The steps that settle a move by hand or answer a frozen card
\* start in the phases "idle" and "answers" and are not meant here.)
ReviewStep ==
    phase \in {"review", "blocks", "promote", "assign"} =>
        \A t \in Tasks :
            /\ (~merged[t] /\ merged'[t]) => card[t] \in {"InProgress", "InReview"}
            /\ (card[t] # "InReview" /\ card'[t] = "InReview") =>
                  \/ card[t] = "InProgress"
                  \/ card[t] = "Blocked" /\ blockedFrom[t] = "InReview"
I23 == [][ReviewStep]_vars

\* I29: a scored task whose report does not show the tests is not reviewed
TestsStep ==
    phase = "review" =>
        \A t \in Tasks :
            (report[t] /\ untested[t]) =>
                /\ ~(~merged[t] /\ merged'[t])
                /\ ~(card[t] # "InReview" /\ card'[t] = "InReview")
I29 == [][TestsStep]_vars

\* I25: in the step of a run that handles the signals, a card enters or
\* leaves Blocked only on a valid signal
LabelStep ==
    phase = "blocks" =>
        \A t \in Tasks :
            ((card[t] = "Blocked") # (card'[t] = "Blocked")) => bsig[t] # "none"
I25 == [][LabelStep]_vars

\* I27 (second half): unblocking returns to InReview exactly when the card
\* was blocked from InReview
UnblockStep ==
    phase = "blocks" =>
        \A t \in Tasks :
            (card[t] = "Blocked" /\ card'[t] # "Blocked") =>
                ((card'[t] = "InReview") <=> (blockedFrom[t] = "InReview"))
I27u == [][UnblockStep]_vars

\* I19: the state of a stream changes only along S1 to S7, and "archived"
\* is entered from "active" or "paused" only with zero open tasks: every
\* task is Done by a merge, or Cancelled with the owner's confirmation
LifeMoves == {<<"none", "proposed">>, <<"proposed", "active">>, <<"active", "paused">>,
              <<"paused", "active">>, <<"active", "archived">>, <<"paused", "archived">>,
              <<"proposed", "archived">>, <<"archived", "active">>}
LifeStep ==
    \A s \in Streams :
        stream[s] # stream'[s] =>
            /\ <<stream[s], stream'[s]>> \in LifeMoves
            /\ (stream[s] \in {"active", "paused"} /\ stream'[s] = "archived") =>
                  \A t \in TasksOf(s) :
                      \/ card'[t] = "Done" /\ (merged'[t] \/ t \in Parents)
                      \/ card'[t] = "Cancelled" /\ frozenFrom'[t] = NoState /\ ownerSaid'[t]
I19 == [][LifeStep]_vars

\* I24: a stream that becomes paused has no task InProgress or InReview and
\* no frozen card
PauseStep ==
    \A s \in Streams :
        (stream[s] = "active" /\ stream'[s] = "paused") =>
            \A t \in TasksOf(s) :
                card'[t] \notin {"InProgress", "InReview"} /\ frozenFrom'[t] = NoState
I24 == [][PauseStep]_vars

\* Liveness, under LiveSpec.
\* Every run of the agent, and every chat, comes to its end.
RunEnds == (phase # "idle") ~> (phase = "idle")
\* I20 as progress: a person with nothing InProgress and a task that can
\* start does not stay so for ever
Progress ==
    \A p \in Persons :
        (InProg(p) = {} /\ \E t \in Mine(p) : Startable(t))
            ~> (InProg(p) # {} \/ ~\E t \in Mine(p) : Startable(t))
\* I21 as progress: a valid signal on an active stream is handled; it waits
\* only on a frozen card or while its stream is not active
Handled ==
    \A t \in Tasks :
        (bsig[t] # "none") ~> (bsig[t] = "none" \/ Frozen(t) \/ ~Live(t))

\* I45 (H43): a task is marked out of turn only for a report that was made
\* while it was not the person's InProgress task
MarkStep ==
    \A t \in Tasks : (~outOfTurn[t] /\ outOfTurn'[t]) => late[t]
I45 == [][MarkStep]_vars

\* Asked for the draft A-53 (b), not an invariant of the model: is there a
\* state from which a run would put two cards of one person back to
\* InProgress with no card of theirs there?  Where this holds, the draft
\* changes nothing.
QA53b == phase = "idle" =>
           \A p \in Persons : Cardinality(Cand(Found(LT), p)) <= 1

=============================================================================
