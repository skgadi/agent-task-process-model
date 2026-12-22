#!/usr/bin/env python3
"""Writes a copy of the specification that the second engine (Apalache) can read.

Usage: python3 mkapa.py <output folder> [bound]   write the copy; with a bound, also the
       configurations, and print the list of runs
       python3 mkapa.py --summary <bound>          write results/cross-check.txt
Apalache needs the type of every constant and variable, written as a comment
before its declaration.  The copy is TaskMachine.tla with those comments added
and nothing else changed; MC.tla is copied as it is.  The copy is made at run
time and never committed, so the two engines always read the same text.
"""
import pathlib, re, sys
HERE = pathlib.Path(__file__).parent
T = {"Tasks": "Set(Str)", "Persons": "Set(Str)", "Assignee": "Str -> Str", "Scored": "Set(Str)",
     "ParentOf": "Str -> Str", "Sensitive": "Set(Str)", "Streams": "Set(Str)", "StreamOf": "Str -> Str",
     "Movable": "Set(Str)", "High": "Set(Str)", "Env": "Set(Str)", "MaxHand": "Int",
     "card": "Str -> Str", "last": "Str -> Str", "chat": "Str", "chatFirst": "Bool", "chatPar": "Set(Str)",
     "merged": "Str -> Bool", "report": "Str -> Bool", "confirmed": "Str -> Bool", "frozenFrom": "Str -> Str",
     "blockedFrom": "Str -> Str", "cancelOK": "Str -> Bool", "answer": "Str -> Str", "ownerSaid": "Str -> Bool",
     "wasFinal": "Str -> Str", "phase": "Str", "fresh": "Bool", "budget": "Int", "untested": "Str -> Bool",
     "late": "Str -> Bool", "outOfTurn": "Str -> Bool", "bsig": "Str -> Str", "label": "Str -> Bool",
     "closed": "Str -> Bool", "approval": "Str -> Bool", "stream": "Str -> Str", "life": "Str"}

# Operators whose type Apalache cannot infer alone
F, HB, HS, HT = "Str -> Str", "(Str -> Str, Str) => Bool", "(Str -> Str, Str) => Str", "(Str -> Str, Str) => Set(Str)"
OPS = {"LifeMoves": "Set(<<Str, Str>>)", "vRep": "<<Str -> Bool, Str -> Bool, Str -> Bool>>",
       "Moved": HB, "WasFinalSrc": HB, "Needs": HB, "Back2": HB, "Guarded2": HB, "Loser": HB, "Displaced2": HB, "Back3": HB,
       "Target2": HS, "After2": HS, "Settled": HS, "Win": HS,
       "Cur2": HT, "Cand": HT, "E3": HT, "ByHand3": HT, "NotBy3": HT,
       "PlaceIn": f"({F}, Str) => ({F})", "LastOf": f"({F}) => ({F})", "KidClosed": HB,
       "Derived": f"({F}, Str, Str) => Str", "WithDerived": f"({F}, Set(Str)) => ({F})",
       "DerivedLast": f"({F}, Set(Str)) => ({F})", "PostIn": f"({F}, Set(Str)) => (Str -> Bool)",
       "Found": f"(Set(Str)) => ({F})"}

def typed(text):
    out, mode, seen = [], None, set()
    for line in text.split("\n"):
        if line.startswith("CONSTANTS") or line.startswith("VARIABLES"):
            mode = "decl"
        elif mode == "decl" and line and not line.startswith(" "):
            mode = None
        m = re.match(r"^(\s+)(\w+)\s*,?\s*(\\\*.*)?$", line) if mode == "decl" else None
        if m and not line.strip().startswith("\\*"):
            name = m.group(2)
            out.append(f"{m.group(1)}\\* @type: {T.get(name, 'Bool')};")   # every other constant is a switch
            seen.add(name)
        m = re.match(r"^(\w+)(\(.*\))?\s*==", line)
        if m and m.group(1) in OPS:
            out.append(f"\\* @type: {OPS[m.group(1)]};")
        out.append(line)
    missing = set(T) - seen
    if missing: sys.exit(f"mkapa.py: not found in the specification: {sorted(missing)}")
    return "\n".join(out)

STEP = {"I43": "GuardStep", "I44": "DeriveStep", "I23": "ReviewStep", "I25": "LabelStep", "I27u": "UnblockStep",
        "I29": "TestsStep", "I19": "LifeStep", "I24": "PauseStep", "I30s": "ValuesStep", "I45": "MarkStep"}
# The worlds of the cross-check: the main checks, without the two that differ
# from slice1-small only in what a longer sequence can reach
APA_WORLDS = ["first", "repair", "approval", "blocks", "archive", "life", "turn", "family"]
# Left out: the world of three tasks with two moves by hand between runs.  There the
# solver passes 7 GB before the fourth step and is stopped by a machine of 16 GB.
HEAVY = ["slice1-small"]

def constants(cfg_text):
    """A TLC configuration reduced to its constants."""
    return re.split(r"\n(?:INVARIANTS|PROPERTIES)\b", cfg_text)[0].rstrip() + "\n"

def tlc_steps(name):
    """Number of steps of the sequence TLC reports for a violation, or None."""
    p = HERE / "results" / "log" / f"{name}.log"
    if not p.exists(): return None
    n = len(re.findall(r"^State \d+: <", p.read_text(), re.M))
    return n - 1 if n else None

def jobs(dest, bound):
    """Writes the configurations and prints one job per line: kind, name, property, configuration."""
    import mkcfg
    for w in APA_WORLDS:
        (dest / f"{w}.cfg").write_text(constants((HERE / f"{w}.cfg").read_text()))
        print("main", w, "AllInv,AllStep", f"{w}.cfg")
    for name, off, prop, world in mkcfg.MUTANTS + mkcfg.MUTANTS_EARLIER:
        n = tlc_steps(name)
        if n is None or n > bound or world in HEAVY: continue
        (dest / f"{name}.cfg").write_text(constants((HERE / "mutants" / f"{name}.cfg").read_text()))
        print("mutant", name, STEP.get(prop, prop), f"{name}.cfg")

def summary(bound):
    import mkcfg
    LOG = HERE / "results" / "log"
    def outcome(name):
        p = LOG / f"apalache-{name}.log"
        if not p.exists(): return None
        t = p.read_text()
        steps = [int(x) for x in re.findall(r"Step (\d+): picking a transition", t)]
        m = re.search(r"Total time: ([\d.]+) sec", t)
        v = re.search(r"State (\d+): (?:state|action) invariant \d+ violated", t)
        return {"ok": "The outcome is: NoError" in t, "violated": int(v.group(1)) if v else None,
                "reached": max(steps) if steps else -1, "time": f"{float(m.group(1)) / 60:.0f} min" if m else "stopped",
                "broken": "The outcome is: " not in t and "STOPPED" not in t and "Ran out of heap memory" not in t,
                "why": "memory" if ("STOPPED for lack of memory" in t or "Ran out of heap memory" in t) else "time"}
    ver = "?"
    for p in sorted(LOG.glob("apalache-*.log")):
        m = re.search(r"# APALACHE version: (\S+)", p.read_text())
        if m: ver = m.group(1); break
    out = ["Cross-check with the second engine (Apalache, bounded model checking with the solver Z3)",
           f"Model v0.11, rules pin 7f103dc. Apalache {ver}. Written by mkapa.py from results/log/; rerun with ./apalache.sh",
           f"Bound: {bound} steps from the initial state. Covered: every sequence of at most that many steps. Not covered: anything deeper, and liveness.", "",
           "Main worlds: every invariant (one formula) and every step property (one formula), checked after every step."]
    bad = False
    for w in APA_WORLDS:
        o = outcome(w)
        if o is None: out.append(f"  {w}: NOT RUN"); bad = True; continue
        if o["violated"] is not None:
            out.append(f"  {w}: VIOLATION at step {o['violated']}: the two engines disagree"); bad = True
        elif o["ok"]:
            out.append(f"  {w}: no violation in any sequence of up to {bound} steps  [{o['time']}]")
        else:
            out.append(f"  {w}: stopped by the limit of {o['why']}; no violation in any sequence of up to {o['reached'] - 1} steps")
            bad |= o["broken"]
    out += ["", f"Mutants: each mutant whose violation the first engine finds within {bound} steps; the second engine must find a violation of the same property within the bound.",
            "  (name -> property: steps of the first engine's sequence / step at which the second engine finds a violation;",
            "   for a property of a step the second engine names the state before the step, so one less is the same sequence)"]
    n = found = unsettled = 0
    for name, off, prop, world in mkcfg.MUTANTS + mkcfg.MUTANTS_EARLIER:
        k = tlc_steps(name)
        if k is None or k > bound or world in HEAVY: continue
        n += 1; o = outcome(name)
        if o is None: out.append(f"  {name}: NOT RUN"); bad = True; continue
        if o["violated"] is not None:
            found += 1; out.append(f"  {name} -> {prop}: {k} / {o['violated']}: violated, as expected")
            # the first engine's sequence is not always the shortest (two or more workers), so shorter is no disagreement
            if o["violated"] > k: out[-1] += "  LONGER THAN THE FIRST ENGINE'S: check"; bad = True
        elif o["ok"]:
            out.append(f"  {name} -> {prop}: {k} / -: NOT FOUND within the bound: the two engines disagree"); bad = True
        else:
            unsettled += 1
            out.append(f"  {name} -> {prop}: {k} / -: not settled: stopped by the limit of {o['why']} after step {max(o['reached'] - 1, 0)}")
            bad |= o["broken"]
    later = [name for name, off, prop, world in mkcfg.MUTANTS + mkcfg.MUTANTS_EARLIER if (tlc_steps(name) or 0) > bound and world not in HEAVY]
    heavy = [name for name, off, prop, world in mkcfg.MUTANTS + mkcfg.MUTANTS_EARLIER if world in HEAVY]
    out += ["", f"{found} of {n} mutants found by both engines" + (f", {unsettled} not settled (the run was stopped)" if unsettled else "") + f". Beyond the bound, so not run here ({len(later)}): " + ", ".join(later)]
    out += ["", f"Not run: the world of three tasks with two moves by hand between runs ({', '.join(HEAVY)}) and its {len(heavy)} mutants. "
            "There the solver needs more memory than the 16 GB of the machine used (stopped before the fourth step). Only the first engine covers that world."]
    (HERE / "results" / "cross-check.txt").write_text("\n".join(out) + "\n")
    print("\n".join(out))
    sys.exit(1 if bad else 0)

def main():
    if sys.argv[1] == "--summary": summary(int(sys.argv[2]))
    dest = pathlib.Path(sys.argv[1]); dest.mkdir(parents=True, exist_ok=True)
    (dest / "TaskMachine.tla").write_text(typed((HERE / "TaskMachine.tla").read_text()))
    (dest / "MC.tla").write_text((HERE / "MC.tla").read_text())
    import mkcfg
    inv = " /\\ ".join(mkcfg.INVARIANTS.split())
    step = " /\\ ".join(STEP[p] for p in mkcfg.PROPERTIES.split())
    (dest / "MCX.tla").write_text("-------------------------------- MODULE MCX --------------------------------\n"
        "(* Written by mkapa.py: the properties of the main checks as two formulas. *)\nEXTENDS MC\n"
        f"AllInv == {inv}\nAllStep == {step}\n"
        "=============================================================================\n")
    if len(sys.argv) > 2: jobs(dest, int(sys.argv[2]))

if __name__ == "__main__":
    main()
