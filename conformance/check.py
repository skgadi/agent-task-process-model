#!/usr/bin/env python3
"""Conformance of a transition table against the formal model (phase 4).

Reads one row per movement comment and prints counts only: rows, rows that
conform, deviations by category, per period of the rules. It never prints a
task, a person, a stream, an origin or a date. Design: design.md.

    python3 check.py TABLE.csv [--json] [--detail FILE]

Standard library only. The table stays outside this repo.
"""
import argparse
import csv
import json
import re
import sys
from collections import Counter, defaultdict
from datetime import datetime, timezone

# --- the fixed words of the movement comment (model section 1; B33-44) -------
BACKLOG, READY, INPROG, BLOCKED, INREVIEW, DONE, CANCELLED = (
    "Backlog", "Listo", "En curso", "Bloqueado", "En revisión", "Hecho", "Cancelado")
STATES = (BACKLOG, READY, INPROG, BLOCKED, INREVIEW, DONE, CANCELLED)
OPEN = (BACKLOG, READY, INPROG, BLOCKED, INREVIEW)
PARENT_STATES = (BACKLOG, INPROG, DONE, CANCELLED)   # B61; Cancelled by T11
START = "(inicio del registro)"
UNKNOWN = "?"                    # source of a card found frozen when the record starts
A, Q, H = "agente solo", "agente tras preguntar", "solo humano"
AUTHORITIES = (A, Q, H)
RANK = {A: 0, Q: 1, H: 2}
ACTORS = ("agente", "miembro", "líder", "no registrado")
EVENTS = ("promovida", "turno", "entrega", "revisión fallida", "fusión", "bloqueo",
          "desbloqueo", "desplazada", "pausa", "reanudación", "cancelación",
          "derivada", "manual", "restauración", "inicio del registro")

# --- the transition relation, as far as a movement comment shows it ----------
# event -> (pairs (from, to), authorities, model ids, fixed actor, signal kinds)
# A fixed actor or a signal kind of None means the rules name none.
def _pairs(froms, tos):
    return {(f, t) for f in froms for t in tos if f != t}

RELATION = {
    "promovida": (_pairs([BACKLOG], [READY]), {A}, "T02", None, None),
    "turno": (_pairs([READY], [INPROG]), {A}, "T03", None, None),
    "entrega": (_pairs([INPROG], [INREVIEW]), {A}, "T07, T07c", None, {"pr", "comment"}),
    "revisión fallida": (_pairs([INREVIEW], [INPROG, READY]), {A}, "T10, S3a", None, None),
    "fusión": (_pairs([INREVIEW], [DONE]), {A, H}, "T08, T09", None, {"pr"}),
    "bloqueo": (_pairs([READY, INPROG, INREVIEW], [BLOCKED]), {A}, "T04", None, {"comment", "label"}),
    "desbloqueo": (_pairs([BLOCKED], [READY, INPROG, INREVIEW]), {A}, "T05, T05b", None, {"comment", "label"}),
    "desplazada": (_pairs([INPROG], [READY]), {A}, "T06", None, None),
    "pausa": (_pairs([INPROG], [READY]), {Q}, "S3b", None, None),
    "cancelación": (_pairs(OPEN, [CANCELLED]), {Q}, "T11", None, None),
    "derivada": ({(BACKLOG, INPROG), (INPROG, DONE)}, {A}, "T16", "agente", {"card"}),
    "manual": (_pairs(STATES, STATES), {H}, "T19, T21", "no registrado", None),
    "restauración": (_pairs(STATES, STATES), {A}, "T22, T24, T25", "agente", {"none"}),
}

# --- periods of the rules ---------------------------------------------------
# Start (UTC) of each rules commit that changed a guard or a transition in the
# period of the record, and the model version that holds it. The relation above
# is the same in all of them (design.md, "Versions"); rows are counted per period.
PERIODS = [
    ("2026-12-15T13:32:15+00:00", "v0.10 (rules 7cc433d)"),
    ("2026-12-15T21:29:57+00:00", "v0.10 + A-51 to A-54 (rules 136471e)"),
    ("2026-12-18T22:39:45+00:00", "v0.11 (rules c9181c0 to 7f103dc)"),
    ("2026-12-21T12:24:15+00:00", "v0.12 (rules e2762e3)"),
    ("2026-12-21T21:10:01+00:00", "v0.12 + the rules of the movement comment (rules 3cd1808)"),
]
# From this commit the rules fix the actor on every row, record the authority
# used (at least the model's), write no row for a resume and write a repair
# toward the merge as a "fusión" row (design.md, "Versions").
MOVEMENT_RULES_FROM = "2026-12-21T21:10:01+00:00"

DEVIATIONS = {
    "malformed": "row that cannot be read (a field missing or not one of the fixed words)",
    "chain_break": "unrecorded move: the row does not start where the card's last row ended",
    "no_transition": "(from, to, event) is not a transition of the model",
    "final_left": "move out of a final state by the agent",
    "final_not_restored": "card taken out of a final state by hand and not put back in that run",
    "authority_less": "authority below the model's: less of a human than the transition needs",
    "authority_more": "authority above the model's: more of a human than the transition needs",
    "actor_fixed": "actor differs on a row where the rules fix it",
    "parent_state": "derived row that takes a parent out of a state parents never have",
    "signal_kind": "signal is not of a kind the transition names",
    "restore_wrong": "put-back that does not undo a recorded move by hand",
    "byhand_late": "move by hand not settled in the run that recorded it",
    "kind": "event that does not fit the card's kind (leaf or parent)",
    "event_without_move": "event word that has no move in the model",
    "promotion_limit": "promotion while the person already held two ready tasks",
    "limit_in_progress": "a run ended with two tasks in progress for one person",
    "parent_missing": "a first child started and its parent got no derived row in that run",
}
UNDETERMINED = {
    "repair_event": "merge row from a state other than in review (repair toward the merge, T17): the rules fix no event word",
}
STATE_COUNTS = {
    "parents_start_outside": "parents recorded at the start in a state parents never have",
    "parents_end_outside": "parents in such a state at the end of the table",
    "frozen_at_start": "cards recorded at the start in Cancelled, so frozen: not final",
}


def fixed_actors(event, authority):
    """The actor words a row may carry since rules commit 3cd1808 (B41)."""
    if event == "manual":
        return {"no registrado"}
    if authority in (Q, H):
        return {"líder"}
    if event in ("entrega", "bloqueo", "desbloqueo"):
        return {"miembro", "líder"}
    return {"agente"}
SIGNAL_KINDS = [("—", "none"), ("-", "none"), ("", "none"), ("none", "none"),
                ("pr", "pr"), ("issue", "comment"), ("comentario", "comment"),
                ("comment", "comment"), ("etiqueta", "label"), ("label", "label"),
                ("correo", "mail"), ("mail", "mail"), ("tarjeta", "card"), ("card", "card")]

LINE = re.compile(
    r"Movimiento:\s*(?P<from>.+?)\s*→\s*(?P<to>.+?)"
    r"(?:\s*·\s*Evento:\s*(?P<event>.+?))?"
    r"(?:\s*·\s*Actor:\s*(?P<actor>.+?))?"
    r"(?:\s*·\s*Autoridad:\s*(?P<authority>.+?))?"
    r"(?:\s*·\s*Origen:\s*(?P<origin>.+?))?"
    r"(?:\s*·\s*Señal:\s*(?P<signal>.+?))?\s*$")


def parse_line(text):
    """The fields of one movement comment, or None. For whoever builds the table."""
    m = LINE.match(text.strip())
    if not m:
        return None
    d = {k: (v or "").strip() for k, v in m.groupdict().items()}
    if d["from"] == START and not d["event"]:
        d["event"] = "inicio del registro"
    return d


def signal_kind(text):
    t = (text or "").strip().lower()
    for word, kind in SIGNAL_KINDS:
        if t == word or (word and len(word) > 1 and t.startswith(word)):
            return kind
    return "other"


def parse_time(text):
    t = datetime.fromisoformat(text.strip().replace("Z", "+00:00"))
    if t.tzinfo is None:
        raise ValueError("time without zone")
    return t.astimezone(timezone.utc)


def period_of(t):
    label = "before the record"
    for start, name in PERIODS:
        if t >= parse_time(start):
            label = name
    return label


class Card:
    def __init__(self):
        self.cur = None          # state after the last row; None = no row yet
        self.frozen = None       # source state while frozen in Cancelado (T24)
        self.was_frozen = None
        self.blocked_from = None
        self.manual = None       # (from, to, origin, row index) not yet settled
        self.kind = ""
        self.person = ""
        self.parent = ""

    def final(self):
        return self.cur == DONE or (self.cur == CANCELLED and self.frozen is None)


def check(rows):
    """rows: dicts with the columns of design.md. Returns the counts."""
    new_from = parse_time(MOVEMENT_RULES_FROM)
    parsed, unread = [], 0
    for i, r in enumerate(rows):
        r = {k: (v or "").strip() for k, v in r.items() if k}
        try:
            r["_t"] = parse_time(r.get("time", ""))
        except ValueError:
            unread += 1
            continue
        r["_i"] = i
        parsed.append(r)
    parsed.sort(key=lambda r: (r["_t"], r["_i"]))

    cards = defaultdict(Card)
    devs = [set() for _ in parsed]       # per row
    notes = [set() for _ in parsed]
    run_devs = Counter()                 # not tied to one row
    byhand = Counter()
    states = Counter()

    def authority(d, auth, allowed, at_least=False):
        if RANK[auth] < min(RANK[a] for a in allowed):
            d.add("authority_less")
        elif auth not in allowed and not at_least:
            d.add("authority_more")
    actors = defaultdict(Counter)
    over_limit = set()
    expected_parents = {}                # parent key -> True, within one run

    def settle_pending(card, restored):
        """A row other than a put-back follows a manual row, or the table ends."""
        if card.manual is None:
            return
        f, t, _, idx = card.manual
        if restored:
            byhand["put back"] += 1
        elif t == CANCELLED and f in OPEN:
            return                       # frozen: stays pending until answered
        else:
            byhand["kept"] += 1
            if f == DONE or (f == CANCELLED and card.was_frozen is None):
                devs[idx].add("final_not_restored")
        card.manual = None

    def end_of_run():
        held = Counter(c.person for c in cards.values()
                       if c.cur == INPROG and c.person and c.kind != "parent")
        now = {p for p, n in held.items() if n > 1}
        run_devs["limit_in_progress"] += len(now - over_limit)
        over_limit.clear()
        over_limit.update(now)
        run_devs["parent_missing"] += len(expected_parents)
        expected_parents.clear()

    prev_origin = None
    for n, r in enumerate(parsed):
        if prev_origin is not None and r.get("origin", "") != prev_origin:
            end_of_run()
        prev_origin = r.get("origin", "")

        key = (r.get("stream", ""), r.get("task", ""))
        card = cards[key]
        card.kind = r.get("kind", "") or card.kind
        card.person = r.get("person", "") or card.person
        card.parent = r.get("parent", "") or card.parent
        f, t, ev = r.get("from", ""), r.get("to", ""), r.get("event", "")
        actor, auth, origin = r.get("actor", ""), r.get("authority", ""), r.get("origin", "")
        sig = r.get("signal_kind", "") or signal_kind(r.get("signal", ""))
        d = devs[n]

        # the start-of-record row: first row of a card, into an open state
        if ev == "inicio del registro" or f == START:
            if f != START or t not in STATES:
                d.add("malformed")
            elif card.cur is not None or t in (BACKLOG, DONE):
                d.add("no_transition")
            elif t == CANCELLED:
                # only open cards get the row (B48), and a card in Cancelled is
                # open only while frozen (M46): the reading of design.md
                card.frozen = UNKNOWN
                states["frozen_at_start"] += 1
            elif card.kind == "parent" and t not in PARENT_STATES:
                states["parents_start_outside"] += 1
            if t in STATES:
                card.cur = t
            continue

        if f not in STATES or t not in STATES or ev not in EVENTS \
                or actor not in ACTORS or auth not in AUTHORITIES:
            d.add("malformed")
            if t in STATES:
                settle_pending(card, False)
                card.cur = t
            continue

        if card.cur is None:
            if f != BACKLOG:             # a card with no row is in Backlog (B48)
                d.add("chain_break")
        elif f != card.cur:
            d.add("chain_break")
            card.frozen = None
        was_final = card.cur is not None and f == card.cur and card.final()
        pending = card.manual
        if ev != "restauración":
            settle_pending(card, False)
        if ev not in ("manual", "restauración", "derivada"):
            actors[ev][actor] += 1
        new = r["_t"] >= new_from        # the rules of the movement comment, 3cd1808
        if new and actor not in fixed_actors(ev, auth):
            d.add("actor_fixed")

        if ev == "reanudación":
            d.add("malformed" if new else "event_without_move")   # no longer a word
        elif ev == "cancelación" and (f, t) == (CANCELLED, CANCELLED):
            # the owner's yes to a frozen card (T24): the one row with no change of column
            if card.frozen is None:
                d.add("no_transition")
            authority(d, auth, {Q}, new)
            if actor != "líder":
                d.add("actor_fixed")
            if sig != "none":
                d.add("signal_kind")
            if card.manual is not None or card.frozen == UNKNOWN:
                byhand["frozen, then cancelled on the owner's yes"] += 1
                card.manual = None
            card.frozen = None
        else:
            pairs, auths, _, fixed_actor, kinds = RELATION[ev]
            if was_final and ev not in ("manual", "restauración"):
                d.add("final_left")
            elif (f, t) not in pairs:
                if ev == "fusión" and f in OPEN and t == DONE:
                    if new:              # T17, written as B says since 3cd1808
                        auths = {A}
                    else:
                        notes[n].add("repair_event")
                elif ev == "derivada" and card.kind == "parent" \
                        and f not in PARENT_STATES and t in PARENT_STATES:
                    d.add("parent_state")
                else:
                    d.add("no_transition")
            if ev == "fusión" and (f, t) in pairs and r.get("sensitive", "") in ("yes", "no"):
                auths = auths & {H if r["sensitive"] == "yes" else A}
            authority(d, auth, auths, new)
            if fixed_actor and actor != fixed_actor and not new:
                d.add("actor_fixed")
            if kinds and sig not in kinds:
                d.add("signal_kind")
            if card.kind == "parent" and ev not in ("derivada", "manual", "restauración"):
                d.add("kind")
            if card.kind == "leaf" and ev == "derivada":
                d.add("kind")

            if ev == "desbloqueo" and card.blocked_from is not None \
                    and (t == INREVIEW) != (card.blocked_from == INREVIEW):
                d.add("no_transition")   # T05b: back to review only from review
            if ev == "promovida" and card.person:
                held = sum(1 for k, c in cards.items()
                           if c is not card and c.person == card.person
                           and c.cur == READY and c.kind != "parent")
                if held >= 2:
                    d.add("promotion_limit")
            if ev == "manual":
                byhand["found"] += 1
                card.was_frozen = card.frozen
                card.manual = (f, t, origin, n)
                card.frozen = f if (t == CANCELLED and f in OPEN) else None
                if card.frozen:
                    byhand["frozen"] += 1
            if ev == "restauración":
                if pending is None and card.frozen == UNKNOWN and f == CANCELLED and t in OPEN:
                    byhand["frozen, then restored on the owner's no"] += 1
                    card.frozen = None       # the owner's no to a card frozen at the start
                elif pending is None:
                    d.add("restore_wrong")
                else:
                    pf, pt, porigin, _ = pending
                    answer_no = pt == CANCELLED and pf in OPEN   # the owner's no (T24)
                    if f != pt or not (t == pf or (pf == INPROG and t == READY)):
                        d.add("restore_wrong")   # R3 may place an En curso card in Listo (C10)
                    elif origin != porigin and not answer_no:
                        d.add("byhand_late")
                    if answer_no:
                        byhand["frozen, then restored on the owner's no"] += 1
                        card.manual = None
                    else:
                        settle_pending(card, True)
                    card.frozen = card.was_frozen if t == CANCELLED else None

        if t == BLOCKED and f != BLOCKED:
            card.blocked_from = f
        if t == INPROG and card.kind != "parent" and card.parent:
            pkey = (key[0], card.parent)
            if cards[pkey].cur in (None, BACKLOG):
                expected_parents[pkey] = True
        if ev == "derivada":
            expected_parents.pop(key, None)
        card.cur = t

    for card in cards.values():
        if card.manual is not None and card.frozen is not None:
            byhand["frozen, not answered at the end of the table"] += 1
            card.manual = None
        settle_pending(card, False)
    if parsed:
        end_of_run()
    states["parents_end_outside"] = sum(
        1 for c in cards.values() if c.kind == "parent" and c.cur not in PARENT_STATES)

    per_period = defaultdict(Counter)
    total = Counter()
    for n, r in enumerate(parsed):
        p = per_period[period_of(r["_t"])]
        for c in (p, total):
            c["rows"] += 1
            c["conform" if not devs[n] and not notes[n] else
              "undetermined" if not devs[n] else "deviate"] += 1
            for k in devs[n]:
                c["dev:" + k] += 1
            for k in notes[n]:
                c["und:" + k] += 1
    return {
        "rows": total["rows"], "rows_without_a_readable_time": unread,
        "cards": len(cards),
        "conform": total["conform"], "undetermined": total["undetermined"],
        "deviate": total["deviate"],
        "deviations": {k: total["dev:" + k] for k in DEVIATIONS if total["dev:" + k]},
        "undetermined_by_point": {k: total["und:" + k] for k in UNDETERMINED if total["und:" + k]},
        "run_level": {k: v for k, v in run_devs.items() if v},
        "states": {k: states[k] for k in STATE_COUNTS if states[k]},
        "moves_by_hand": dict(byhand),
        "actor_by_event": {e: dict(c) for e, c in sorted(actors.items())},
        "periods": {name: {"rows": c["rows"], "conform": c["conform"],
                           "undetermined": c["undetermined"], "deviate": c["deviate"]}
                    for name, c in per_period.items()},
        "_rows": [(sorted(devs[n]), sorted(notes[n])) for n in range(len(parsed))],
    }


def report(res):
    out = ["Conformance of the transition table (counts only)", ""]
    out.append(f"rows read: {res['rows']}   cards: {res['cards']}   "
               f"rows without a readable time (left out): {res['rows_without_a_readable_time']}")
    out.append(f"conform: {res['conform']}   deviate: {res['deviate']}   "
               f"not decided by the rules: {res['undetermined']}")
    out.append("")
    out.append("Deviations by category (a row may fall in several):")
    for k, v in res["deviations"].items():
        out.append(f"  {v:6d}  {DEVIATIONS[k]}")
    for k, v in res["run_level"].items():
        out.append(f"  {v:6d}  {DEVIATIONS[k]}  [per run, not per row]")
    if not res["deviations"] and not res["run_level"]:
        out.append("       0")
    if res["undetermined_by_point"]:
        out.append("Not decided by the rules:")
        for k, v in res["undetermined_by_point"].items():
            out.append(f"  {v:6d}  {UNDETERMINED[k]}")
    if res["states"]:
        out.append("States outside the model (cards, not rows):")
        for k, v in res["states"].items():
            out.append(f"  {v:6d}  {STATE_COUNTS[k]}")
    out.append("Moves by hand:")
    for k, v in res["moves_by_hand"].items():
        out.append(f"  {v:6d}  {k}")
    out.append("Actor word per event, where the rules fix none:")
    for e, c in res["actor_by_event"].items():
        out.append(f"  {e}: " + ", ".join(f"{a} {n}" for a, n in sorted(c.items())))
    out.append("Per period of the rules:")
    for name, c in res["periods"].items():
        out.append(f"  {name}: rows {c['rows']}, conform {c['conform']}, "
                   f"deviate {c['deviate']}, not decided {c['undetermined']}")
    return "\n".join(out)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("table", help="CSV with the columns of design.md")
    ap.add_argument("--json", action="store_true", help="print the counts as JSON")
    ap.add_argument("--detail", metavar="FILE",
                    help="write the verdict of every row (by row number) to FILE, "
                         "for whoever holds the table; never commit it")
    args = ap.parse_args(argv)
    with open(args.table, newline="", encoding="utf-8-sig") as fh:
        rows = list(csv.DictReader(fh))
    res = check(rows)
    detail = res.pop("_rows")
    if args.detail:
        with open(args.detail, "w", encoding="utf-8") as fh:
            for n, (d, u) in enumerate(detail):
                if d or u:
                    fh.write(f"row {n + 1} in time order: {', '.join(d + u)}\n")
    print(json.dumps(res, ensure_ascii=False, indent=1) if args.json else report(res))
    return 0


if __name__ == "__main__":
    sys.exit(main())
