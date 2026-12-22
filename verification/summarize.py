#!/usr/bin/env python3
"""Reads the logs of the model checker in results/log/ and writes results/checks.txt.

Usage: python3 summarize.py
For each configuration: outcome, number of states, depth, time; for a violation,
the property and the trace reduced to the human steps, the agent's moves and
the cards at the end.  Exit 1 if a main check fails, an action is never taken
in any main check, a mutant does not violate the property it must violate, a
liveness check does not come out as required, or an open point does not behave
as recorded.
"""
import re, sys, pathlib
from mkcfg import WORLDS, BIG, MUTANTS, MUTANTS_EARLIER, MUTANTS_DRAFT, QUESTIONS, OPEN, LIVE, LIVE_WORLD

HERE = pathlib.Path(__file__).parent
LOG = HERE / "results" / "log"
QUIET = {"HygieneDone", "AnswersDone", "CancelDone", "ReviewDone", "BlocksDone", "PromoteSkip", "AssignLoop"}
# What each open point or draft must do: the property it breaks, or None when
# everything must hold.
OPEN_EXPECT = {"A55-earlier-guard-blocks": None, "A55-earlier-guard-first": None, "A55-earlier-guard-small": None,
               "A53b-draft-alone": "I01", "A53b-draft-with-the-rule": None,
               "commit-draft-approval": None, "commit-draft-life": None}
EARLIER_CHECKS = ["A55-earlier-guard-blocks", "A55-earlier-guard-first", "A55-earlier-guard-small"]

def read(name):
    p = LOG / f"{name}.log"
    return p.read_text() if p.exists() else None

SPEC_TIME = max((HERE / f).stat().st_mtime for f in ("TaskMachine.tla", "MC.tla"))
def stale(name):
    p = LOG / f"{name}.log"
    return p.exists() and p.stat().st_mtime < SPEC_TIME
STALE = "  NOTE: this run is older than the latest change to the specification; see README.md, Bounds"

def facts(log):
    f = {}
    m = re.search(r"^TLC2 Version (\S+)", log, re.M); f["tlc"] = m.group(1) if m else "?"
    m = re.findall(r"^(\d+) states generated, (\d+) distinct states found", log, re.M)
    if not m: m = re.findall(r"([\d,]+) states generated \(.*?\), ([\d,]+) distinct states found", log)
    f["generated"], f["distinct"] = (m[-1][0].replace(",", ""), m[-1][1].replace(",", "")) if m else ("?", "?")
    m = re.search(r"depth of the complete state graph search is (\d+)", log); f["depth"] = m.group(1) if m else "-"
    m = re.search(r"^Finished in (.+?) at", log, re.M); f["time"] = m.group(1) if m else "?"
    f["ok"] = "Model checking completed. No error has been found." in log
    f["stopped"] = "STOPPED" in log
    m = re.search(r"Error: (?:Invariant|Action property) (\w+) is violated", log); f["violated"] = m.group(1) if m else None
    m = re.search(r"Error: Temporal property (\w+) was violated", log)
    f["temporal"] = m.group(1) if m else ("?" if "Temporal properties were violated" in log else None)
    f["broken"] = bool(re.search(r"Parsing or semantic analysis failed|Error: .*(?:evaluat|TLC threw|Deadlock)", log))
    return f

def trace(log):
    steps = []
    for m in re.finditer(r"^State \d+: <(\w+)(\([^)]*\))? line", log, re.M):
        name, args = m.group(1), (m.group(2) or "").replace('"', "")
        if name in QUIET: continue
        steps.append("run:" if name == "RunSettle" else "end of run" if name == "EndRun" else f"{name}{args}")
    if re.search(r"^State \d+: Stuttering", log, re.M): steps.append("(nothing more happens)")
    m = re.search(r"^Back to state (\d+)", log, re.M)
    if m: steps.append("(and so on for ever, from step " + m.group(1) + ")")
    cards = re.findall(r"^/\\ card = \[(.*)\]$", log, re.M)
    return steps, (cards[-1].replace('"', "") if cards else None)

def coverage(log):
    last = {}
    for m in re.finditer(r"^<(\w+) line \d+, col \d+ to line \d+, col \d+ of module TaskMachine>: (\d+):(\d+)", log, re.M):
        last[m.group(1)] = int(m.group(3))
    return last

out, bad = [], False
out += ["Verification: results of the model checker (slices 1 to 4)",
        "Model v0.13, rules pin 3cd1808. Written by summarize.py from results/log/; rerun with ./run-all.sh",
        "The main checks run the rules as written; two drafts of the rules' control room (2026-12-21) are checked apart, under Open points and drafts.", ""]
out.append("Main checks: the rules as written; every one explored fully unless it says otherwise.")
taken = {}
for name, (tasks, hand, env, what) in WORLDS.items():
    log = read(name)
    if log is None:
        out.append(f"{name}: NOT RUN"); out.append(""); bad |= name not in BIG; continue
    f = facts(log)
    out.append(f"{name}  ({what})")
    if f["ok"]:
        out.append("  outcome: no error: every invariant and every step property holds; exhaustive")
    elif f["violated"]:
        if f["violated"] == "QA53b":
            out.append("  outcome: QA53b does not hold here: the draft A-53 (b) would change this world; the run stopped there, so the properties are NOT fully checked")
        else:
            out.append(f"  outcome: ERROR, violated: {f['violated']}")
        bad = True
    else:
        out.append(f"  outcome: NOT FINISHED ({f['distinct']} distinct states explored, no violation found); not exhaustive"); bad = True
    out.append(f"  states generated {f['generated']}, distinct {f['distinct']}, depth {f['depth']}, time {f['time']}, TLC {f['tlc']}")
    if stale(name): out.append(STALE)
    for a, n in coverage(log).items(): taken[a] = taken.get(a, 0) + n
    out.append("")
# StrayBlock exists only when the rule "a label changed by someone else is not a
# signal" is switched off: it is what that mutant does, not an action of the rules.
for a in ("StrayBlock",): taken.pop(a, None)
# OwnerConfirms exists only under the earlier reading of A-55 (the owner confirms
# the values); under the rule of 2026-12-18 the agent posts them.  It must be
# taken in the checks of that reading, which run with the count of actions.
earlier = {}
for name in EARLIER_CHECKS:
    log = read(name)
    if log:
        for a2, n in coverage(log).items(): earlier[a2] = earlier.get(a2, 0) + n
only_earlier = [a for a in ("OwnerConfirms",) if taken.get(a, 0) == 0]
for a in only_earlier: taken.pop(a, None)
# Push and Lapse exist only in the worlds with pushes, which only the checks of
# the draft of 2026-12-21 (an approval names the commit) have.
DRAFT_CHECKS = ["commit-draft-approval", "commit-draft-life"]
draft = {}
for name in DRAFT_CHECKS:
    log = read(name)
    if log:
        for a2, n in coverage(log).items(): draft[a2] = draft.get(a2, 0) + n
only_draft = [a for a in ("Push", "Lapse") if taken.get(a, 0) == 0]
for a in only_draft: taken.pop(a, None)
never_draft = [a for a in only_draft if draft.get(a, 0) == 0]
never = sorted(a for a, n in taken.items() if n == 0)
never_earlier = [a for a in only_earlier if earlier.get(a, 0) == 0]
out.append(f"Actions of the specification taken in at least one main check: {len(taken) - len(never)} of {len(taken)}"
           + (f"; NEVER TAKEN: {', '.join(never)}" if never else "")
           + " (StrayBlock is left out: it exists only in the mutant ValidOn-off)")
for a in only_earlier:
    out.append(f"{a} exists only under the earlier reading of A-55; in the checks of that reading ({', '.join(EARLIER_CHECKS)}) it is "
               + ("NEVER TAKEN" if a in never_earlier else f"taken {earlier[a]} times"))
for a in only_draft:
    out.append(f"{a} exists only in the worlds with pushes, checked for the draft of 2026-12-21; in those checks ({', '.join(DRAFT_CHECKS)}) it is "
               + ("NEVER TAKEN" if a in never_draft else f"taken {draft[a]} times"))
bad |= bool(never) or not taken or bool(never_earlier) or bool(never_draft)
out.append("")

out.append("In every main check the state asked for the draft A-53 (b) was also looked for (QA53b): no run ever finds two cards of one person")
out.append("to put back to InProgress with none of theirs there, unless a main check above says otherwise. So the draft changes nothing in these worlds.")
out.append("")
out.append("Mutants: one rule switched off (two for A48); the named property must be violated. Each runs on the world named.")
out.append("ArchivePausedOn-off and ArchivePausedOn-off-two-streams are the rules before A-56 was decided: archiving a paused stream settled every card as a run would.")
out.append("The last three are the rules of the guard of the values as it was from 2026-12-15 to 2026-12-18, run under that reading (AgentValuesOn = FALSE).")
out.append("The last two are for the rules' control room's draft of 2026-12-21 (an approval names the commit): the rules as written, with pushes, and the draft without its guard on the merge.")
for name, off, prop, world in MUTANTS + MUTANTS_EARLIER + [m[:4] for m in MUTANTS_DRAFT]:
    log = read(name)
    if log is None: out.append(f"  {name}: NOT RUN"); bad = True; continue
    f = facts(log); steps, cards = trace(log)
    good = f["violated"] == prop
    bad |= not good
    out.append(f"  {name} ({world}) -> expected {prop}: {'violated, as expected' if good else 'NOT AS EXPECTED (' + str(f['violated']) + ')'}"
               f"  [{f['distinct']} distinct states before the violation]")
    out.append("    " + "; ".join(steps))
    out.append(f"    cards at the violation: {cards}")

tasks, hand, env, what = LIVE_WORLD
out += ["", f"Liveness (progress), under fairness of the agent only: its runs happen and go on. World: {what}, at most {hand} move by hand between runs.",
        "  RunEnds: every run comes to its end. Progress: I20, a person with nothing InProgress and a task that can start does not stay so.",
        "  Handled: I21, a valid block or unblock signal is handled (it waits only on a frozen card)."]
for name, off, prop, must in LIVE:
    log = read(name)
    if log is None: out.append(f"  {name}: NOT RUN"); bad = True; continue
    f = facts(log); steps, cards = trace(log)
    if not must:
        good = f["ok"]
        out.append(f"  {name}: {prop}: {'all hold; exhaustive' if good else 'ERROR: a property is violated or the run did not finish'}"
                   f"  [{f['distinct']} distinct states, time {f['time']}]")
        if not good: out.append("    " + "; ".join(steps))
    else:
        good = f["temporal"] == prop
        out.append(f"  {name} -> expected {prop}: {'violated, as expected' if good else 'NOT AS EXPECTED (' + str(f['temporal']) + ')'}")
        out.append("    a sequence that shows it (not the shortest): " + "; ".join(steps))
    bad |= not good

out += ["", "The earlier reading of A-55 and drafts of rules not written: recorded with the shortest sequence where one breaks; no point is open."]
for name, world, off, readings, inv, pr, question in OPEN:
    log = read(name)
    if log is None: out.append(f"  {name}: NOT RUN"); bad = True; continue
    f = facts(log); steps, cards = trace(log)
    want = OPEN_EXPECT.get(name)
    out.append(f"  {name} ({world}): {question}")
    if f["violated"]:
        out.append(f"    answer: no. {f['violated']} is violated  [{f['distinct']} distinct states before the violation]")
        out.append("    " + "; ".join(steps))
        out.append(f"    cards at the violation: {cards}")
    elif f["ok"]:
        out.append(f"    answer: yes, everything holds ({f['distinct']} distinct states, exhaustive)")
    else:
        out.append("    answer: NOT SETTLED (the run did not finish)")
    bad |= (f["violated"] != want) or (want is None and not f["ok"])

out += ["", "Questions: one rule switched off, to see whether it is needed. Recorded, not required."]
for name, off, inv, question in QUESTIONS:
    log = read(name)
    if log is None: out.append(f"  {name}: NOT RUN"); continue
    f = facts(log); steps, cards = trace(log)
    out.append(f"  {name}: {question}")
    if f["violated"]:
        out.append(f"    answer: {f['violated']} is violated  [{f['distinct']} distinct states before the violation]")
        out.append("    " + "; ".join(steps))
        out.append(f"    cards at the violation: {cards}")
    elif f["ok"]:
        out.append(f"    answer: nothing breaks ({inv if len(inv) < 20 else 'every invariant'} and the step properties hold; {f['distinct']} distinct states, exhaustive)")
    else:
        out.append(f"    answer: not settled. The run was stopped: {f['distinct']} distinct states explored, no violation found; NOT exhaustive")
log = read("slice1-full-simulation")
if log:
    m = re.findall(r"Progress: (\d+) states checked, (\d+) traces generated", log)
    err = re.search(r"is violated|Error:", log)
    out += ["", "Random traces on the full world of slice 1 (4 tasks, 2 people, chats, at most 2 moves by hand between runs); not exhaustive:",
            f"  {m[-1][1] if m else '?'} traces of up to 80 steps, {m[-1][0] if m else '?'} states checked: "
            + ("A VIOLATION WAS FOUND" if err else "no invariant violated")]
    bad |= bool(err)
(HERE / "results" / "checks.txt").write_text("\n".join(out) + "\n")
print("\n".join(out))
sys.exit(1 if bad else 0)
