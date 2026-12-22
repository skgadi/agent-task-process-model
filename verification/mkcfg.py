#!/usr/bin/env python3
"""Writes every configuration of the model checker from one list of switches.

Usage: python3 mkcfg.py
Main checks have every switch on.  A mutant has one rule off and lists only
the property it must violate.  A question has one rule off and checks
everything: its outcome is recorded, not required.  An open point is a place
where the rules do not decide: both readings are checked and recorded; the
earlier reading of a decided point and drafts of rules are checked the same way.
"""
import pathlib
HERE = pathlib.Path(__file__).parent
SWITCHES = ["Case1On", "Case3On", "Case4On", "Case5On", "Case6On", "Case7On", "LimitOn",
            "GuardPutBackOn", "GuardAnswerOn", "ChatGuardOn", "ChatCompareOn",
            "FreezeOn", "LapseOn", "ProgressOn", "RecordOn", "DeriveOn", "FrozenOpenOn", "ChatParentsOn",
            "PreemptOn", "TurnOn", "TestsOn", "ApprovalOn", "BlockSrcOn", "UnblockRevOn", "BlocksOn",
            "ValidOn", "LabelOn", "RepairOn", "ReopenOn", "OnceOn",
            "PauseReviewOn", "PauseMoveOn", "ArchiveGuardOn",
            "PauseCompareOn", "ArchiveCompareOn", "MarkLateOnly", "PostValuesOn", "StartGuardOn", "ArchivePausedOn",
            "CommitGuardOn"]
# Readings: the value used in the main checks.  AgentValuesOn: the rule of
# 2026-12-18 (TRUE) against the guard of 2026-12-15, kept as the earlier reading
# (point A-55, decided 2026-12-21: the rules now say only the rule of 2026-12-18).
# PutBackOneOn: the draft A-53 (b), not a rule.  ArchivePausedOn became a rule
# when A-56 was decided (2026-12-21) and is a switch above.
# CommitOn: the rules' control room's draft of 2026-12-21 (an approval names the commit at the
# head of the PR; a later push makes it lapse), not a rule; CommitGuardOn is the
# part of it that guards the merge and acts only with CommitOn.
READINGS = {"AgentValuesOn": True, "PutBackOneOn": False, "CommitOn": False}
DRAFT_COMMIT = {"CommitOn": True}
EARLIER = {"AgentValuesOn": False}
INVARIANTS = "TypeOK I01 I04 I05 I06 I12 I13 I15 I16 I17 I20 I21 I22 I27 I30 I35 I40 NoInReviewLeft"
PROPERTIES = "I43 I44 I23 I25 I27u I29 I19 I24 I30s I45"
# Asked in every main check for the draft A-53 (b); recorded, not a property of the model
QUESTION_INV = "QA53b"
STEP_PROPS = PROPERTIES.split()
SMALL = '{"t1", "t2", "t4"}'
FULL = '{"t1", "t2", "t3", "t4"}'
FAMILY = '{"pa", "t1", "t2"}'   # a parent and its two children
PAIR = '{"t1", "t2"}'           # two tasks of one person, one scored
# The worlds of the main checks: name -> (tasks, moves by hand, what humans can do, description)
WORLDS = {
    "slice1-small-h1": (SMALL, 1, ["chat"], "small world (three tasks), with chats, at most 1 move by hand between runs"),
    "family": (FAMILY, 2, ["chat"], "parent world (a parent and its two children), with chats, at most 2 moves by hand between runs"),
    "slice1-small-nochat": (SMALL, 2, [], "small world, without chats, at most 2 moves by hand between runs"),
    "slice1-small": (SMALL, 2, ["chat"], "small world, with chats, at most 2 moves by hand between runs"),
    "blocks": (PAIR, 1, ["block", "label"], "block world (two tasks of one person): block and unblock signals, a label changed by someone else, at most 1 move by hand between runs"),
    "turn": (PAIR, 1, ["turn", "tests", "block"], "turn world (two tasks of one person): reports out of turn, reports without tests, blocks, at most 1 move by hand between runs"),
    "first": (PAIR, 1, ["high", "block", "chat"], "first world (two tasks of one person, one marked high priority): blocks, chats, at most 1 move by hand between runs"),
    "approval": (PAIR, 1, ["sens", "block"], "approval world (two tasks of one person, one sensitive): the owner's approval, blocks, at most 1 move by hand between runs"),
    "repair": (PAIR, 1, ["issue", "cut"], "repair world (two tasks of one person): issues closed by someone, a run that stops right after a merge, at most 1 move by hand between runs"),
    "life": (PAIR, 1, ["life", "two", "sens"], "life world (two streams, one task each, same person; the second stream is proposed, created, paused, resumed, archived, reopened; its task is sensitive), at most 1 move by hand between runs"),
    "archive": (PAIR, 1, ["life", "one"], "archive world (one stream with two tasks of one person; proposed, created, paused, resumed, archived, reopened), at most 1 move by hand between runs"),
}
# Worlds used only by an open point
EXTRA = {"turn-chat": (PAIR, 0, ["turn", "chat"], "turn world with chats and no move by hand"),
         "approval-push": (PAIR, 1, ["sens", "block", "push"], "approval world with pushes: the assignee can push up to two commits to the PR of the sensitive task"),
         "life-push": (PAIR, 1, ["life", "two", "sens", "push"], "life world with pushes: the assignee can push up to two commits to the PR of the sensitive task")}
# The largest checks: they contain smaller ones and are left out with SKIP_BIG=1
BIG = ["slice1-small-nochat", "slice1-small"]
# The world of the liveness checks (no chat: a chat is not forced to end a run)
LIVE_WORLD = (PAIR, 1, ["block"], "block world without the label")
# (name, switches off, property, must it be violated?)
LIVE = [("live", [], "RunEnds Progress Handled", False),
        ("live-OnceOn-off", ["OnceOn"], "RunEnds", True),
        ("live-ProgressOn-off", ["ProgressOn"], "Progress", True),
        ("live-BlocksOn-off", ["BlocksOn"], "Handled", True)]
# (name, switches off, property that must be violated, world)
MUTANTS = [("Case1On-off", ["Case1On"], "I04", "slice1-small"), ("Case3On-off", ["Case3On"], "I22", "slice1-small"),
           ("PostValuesOn-off", ["PostValuesOn"], "I30", "slice1-small"),
           ("PostValuesOn-off-step", ["PostValuesOn"], "I30s", "slice1-small"),
           ("Case5On-off", ["Case5On"], "NoInReviewLeft", "slice1-small"),
           ("Case6On-off", ["Case6On"], "I12", "slice1-small"), ("Case7On-off", ["Case7On"], "I27", "slice1-small"),
           ("LimitOn-off", ["LimitOn"], "I01", "slice1-small"), ("GuardAnswerOn-off", ["GuardAnswerOn"], "I43", "slice1-small"),
           ("ChatGuardOn-off", ["ChatGuardOn"], "I43", "slice1-small"), ("FreezeOn-off", ["FreezeOn"], "I16", "slice1-small"),
           ("LapseOn-off", ["LapseOn"], "I40", "slice1-small"), ("ProgressOn-off", ["ProgressOn"], "I20", "slice1-small"),
           ("RecordOn-off", ["RecordOn"], "I35", "slice1-small"),
           ("A48-both-off", ["ChatCompareOn", "GuardPutBackOn"], "I43", "slice1-small"),
           ("DeriveOn-off", ["DeriveOn"], "I17", "family"), ("FrozenOpenOn-off", ["FrozenOpenOn"], "I22", "family"),
           ("ChatParentsOn-off", ["ChatParentsOn"], "I44", "family"),
           ("PreemptOn-off", ["PreemptOn"], "I43", "first"),
           ("TurnOn-off", ["TurnOn"], "I23", "turn"), ("TestsOn-off", ["TestsOn"], "I29", "turn"),
           ("ApprovalOn-off", ["ApprovalOn"], "I15", "approval"), ("UnblockRevOn-off", ["UnblockRevOn"], "I27u", "approval"),
           ("BlockSrcOn-off", ["BlockSrcOn"], "I27", "blocks"), ("BlocksOn-off", ["BlocksOn"], "I21", "blocks"),
           ("ValidOn-off", ["ValidOn"], "I25", "blocks"), ("LabelOn-off", ["LabelOn"], "I13", "blocks"),
           ("RepairOn-off", ["RepairOn"], "I05", "repair"), ("ReopenOn-off", ["ReopenOn"], "I06", "repair"),
           ("PauseReviewOn-off", ["PauseReviewOn"], "I24", "life"), ("PauseMoveOn-off", ["PauseMoveOn"], "I24", "life"),
           ("ArchiveGuardOn-off", ["ArchiveGuardOn"], "I19", "archive"),
           ("ArchiveCompareOn-off", ["ArchiveCompareOn"], "I19", "archive"),
           ("PauseCompareOn-off", ["PauseCompareOn"], "I43", "life"),
           ("MarkLateOnly-off", ["MarkLateOnly"], "I45", "turn"),
           ("ArchivePausedOn-off", ["ArchivePausedOn"], "I01", "archive"),
           ("ArchivePausedOn-off-two-streams", ["ArchivePausedOn"], "I01", "life"),
           ("MarkLateOnly-off-no-move-by-hand", ["MarkLateOnly"], "I45", "turn-chat")]
# The guard of the values as it was from 2026-12-15 to 2026-12-18 (the reading
# AgentValuesOn = FALSE): its two rules, each with its mutant
MUTANTS_EARLIER = [("earlier-Case4On-off", ["Case4On"], "I30", "slice1-small"),
                   ("earlier-StartGuardOn-off", ["StartGuardOn"], "I30", "blocks"),
                   ("earlier-StartGuardOn-off-step", ["StartGuardOn"], "I30s", "blocks")]
# the rules' control room's draft of 2026-12-21, an approval names the commit (I46):
# (name, switches off, property that must be violated, world, readings)
MUTANTS_DRAFT = [("commit-rules-as-written", [], "I46", "approval-push", {}),
                 ("commit-draft-CommitGuardOn-off", ["CommitGuardOn"], "I46", "approval-push", DRAFT_COMMIT)]
# (name, switches off, invariants checked, question)
QUESTIONS = [("ChatCompareOn-off", ["ChatCompareOn"], INVARIANTS,
              "does anything break when chats do not compare before they move a card?"),
             ("GuardPutBackOn-off", ["GuardPutBackOn"], INVARIANTS,
              "is the guard needed in a put-back when chats do compare?"),
             ("ChatCompareOn-off-limit-only", ["ChatCompareOn"], "I01",
              "is the guard alone enough for the limit of one InProgress when chats do not compare?")]
# The earlier reading of A-55 and drafts (no point is open): (name, world, switches off, readings set, invariants, properties, what is asked)
OPEN = [("A55-earlier-guard-blocks", "blocks", [], EARLIER, INVARIANTS, PROPERTIES,
         "A-55 (decided), the earlier reading (the guard of 2026-12-15: a task to be scored waits for the owner's confirmation): does everything still hold?"),
        ("A55-earlier-guard-first", "first", [], EARLIER, INVARIANTS, PROPERTIES,
         "A-55 (decided), the earlier reading, in the world where a returned task can go first: does everything hold?"),
        ("A55-earlier-guard-small", "slice1-small-h1", [], EARLIER, INVARIANTS, PROPERTIES,
         "A-55, the other reading, in the small world with chats: does everything hold?"),
        ("A53b-draft-alone", "life", ["PauseCompareOn"], {"PutBackOneOn": True}, INVARIANTS, PROPERTIES,
         "Draft A-53 (b) with the comparison before a pause switched off: does the guard of the limit, and everything else, hold?"),
        ("A53b-draft-with-the-rule", "life", [], {"PutBackOneOn": True}, INVARIANTS, PROPERTIES,
         "Draft A-53 (b) together with the comparison before a pause: does everything hold?"),
        ("commit-draft-approval", "approval-push", [], DRAFT_COMMIT, INVARIANTS + " I46", PROPERTIES,
         "the rules' control room's draft of 2026-12-21 (an approval names the commit; a later push makes it lapse), with pushes: does I46 hold, and everything else?"),
        ("commit-draft-life", "life-push", [], DRAFT_COMMIT, INVARIANTS + " I46", PROPERTIES,
         "the rules' control room's draft of 2026-12-21 with pushes, in the world where a pause merges a sensitive task the owner approves in the chat: does I46 hold, and everything else?")]

def cfg(comment, tasks, maxhand, env, off, invariants, properties, readings=None, spec="Spec"):
    off = list(off)
    r = dict(READINGS); r.update(readings or {})
    lines = [f"\\* {comment}", "\\* Written by mkcfg.py; do not edit by hand.", f"SPECIFICATION {spec}", "CONSTANTS",
             f"    Tasks = {tasks}", '    Persons = {"p1", "p2"}', "    Assignee <- MCAssignee",
             "    Scored <- MCScored", "    ParentOf <- MCParentOf", "    Sensitive <- MCSensitive",
             "    High <- MCHigh", "    Streams <- MCStreams", "    StreamOf <- MCStreamOf", "    Movable <- MCMovable", "    Env = {" + ", ".join(f'"{e}"' for e in env) + "}",
             f"    MaxHand = {maxhand}"]
    lines += [f"    {s} = {'FALSE' if s in off else 'TRUE'}" for s in SWITCHES]
    lines += [f"    {s} = {'TRUE' if v else 'FALSE'}" for s, v in r.items()]
    if invariants: lines += ["INVARIANTS", f"    {invariants}"]
    if properties: lines += ["PROPERTIES", f"    {properties}"]
    return "\n".join(lines) + "\n"

def main():
    for name, (tasks, hand, env, what) in WORLDS.items():
        (HERE / f"{name}.cfg").write_text(cfg(f"Main check: {what}; the rules as written.", tasks, hand, env, [], INVARIANTS + " " + QUESTION_INV, PROPERTIES))
    (HERE / "slice1.cfg").write_text(cfg("Full world of the plan (four tasks, two people): used for random traces only.", FULL, 2, ["chat"], [], INVARIANTS, PROPERTIES))
    for d in ("mutants", "questions", "open", "live"): (HERE / d).mkdir(exist_ok=True)
    for d in ("mutants", "questions", "open", "live"):
        for old in (HERE / d).glob("*.cfg"): old.unlink()
    for group, readings in ((MUTANTS, None), (MUTANTS_EARLIER, EARLIER)):
        for name, off, prop, world in group:
            tasks, hand, env, what = {**WORLDS, **EXTRA}[world]
            inv, pr = ("", prop) if prop in STEP_PROPS else (prop, "")
            head = "Mutant" if readings is None else "Mutant of the guard of 2026-12-15 (AgentValuesOn = FALSE)"
            (HERE / "mutants" / f"{name}.cfg").write_text(cfg(f"{head}: {', '.join(off)} off. It must violate {prop}. World: {world}.", tasks, hand, env, off, inv, pr, readings))
    for name, off, prop, world, readings in MUTANTS_DRAFT:
        tasks, hand, env, what = {**WORLDS, **EXTRA}[world]
        head = ("Mutant of the draft (CommitOn = TRUE): " + ", ".join(off) + " off" if off
                else "Mutant: the rules as written (CommitOn = FALSE), with pushes")
        (HERE / "mutants" / f"{name}.cfg").write_text(cfg(f"{head}. It must violate {prop}. World: {world}.", tasks, hand, env, off, prop, "", readings))
    for name, off, inv, question in QUESTIONS:
        (HERE / "questions" / f"{name}.cfg").write_text(cfg(f"Question ({', '.join(off)} off): {question} Small world, at most 1 move by hand between runs.", SMALL, 1, ["chat"], off, inv, "I43 I44"))
    for name, world, off, readings, inv, pr, question in OPEN:
        tasks, hand, env, what = {**WORLDS, **EXTRA}[world]
        (HERE / "open" / f"{name}.cfg").write_text(cfg(f"Open point or draft: {question} World: {world}.", tasks, hand, env, off, inv, pr, readings))
    tasks, hand, env, what = LIVE_WORLD
    for name, off, prop, must in LIVE:
        head = f"Liveness mutant: {', '.join(off)} off. It must violate {prop}." if must else "Liveness check: the rules as written."
        (HERE / "live" / f"{name}.cfg").write_text(cfg(f"{head} World: {what}, at most {hand} move by hand between runs.", tasks, hand, env, off, "", prop, spec="LiveSpec"))
    print(len(WORLDS), "main checks,", len(MUTANTS) + len(MUTANTS_EARLIER) + len(MUTANTS_DRAFT), "mutants,", len(QUESTIONS), "questions,", len(OPEN), "checks of the earlier reading of A-55 and drafts")

if __name__ == "__main__":
    main()
