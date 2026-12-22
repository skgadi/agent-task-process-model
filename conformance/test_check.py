"""Tests of check.py on made-up rows. No real row is in this file."""
import unittest

from check import check, parse_line, signal_kind

A, Q, H = "agente solo", "agente tras preguntar", "solo humano"


class Table:
    def __init__(self):
        self.rows, self.minute = [], 0

    def add(self, task, f, t, event, actor="agente", authority=A, origin="run 1",
            signal="—", person="p1", kind="leaf", parent="", sensitive="", day=16):
        self.minute += 1
        self.rows.append(dict(
            task=task, stream="s1", person=person, kind=kind, parent=parent,
            sensitive=sensitive, **{"from": f}, to=t, event=event, actor=actor,
            authority=authority, origin=origin, signal=signal,
            time=f"2026-12-{day:02d}T15:{self.minute:02d}:00+00:00"))
        return self

    def run(self):
        return check(self.rows)


def life(tb, task="t1", **kw):
    tb.add(task, "Backlog", "Listo", "promovida", origin="run 1", **kw)
    tb.add(task, "Listo", "En curso", "turno", origin="run 2", **kw)
    tb.add(task, "En curso", "En revisión", "entrega", actor="miembro", origin="run 3",
           signal="PR #1", **kw)
    tb.add(task, "En revisión", "Hecho", "fusión", origin="run 3", signal="PR #1", **kw)
    return tb


class Conform(unittest.TestCase):
    def test_plain_life(self):
        res = life(Table()).run()
        self.assertEqual((res["rows"], res["conform"], res["deviate"]), (4, 4, 0))
        self.assertEqual(res["deviations"], {})
        self.assertEqual(res["run_level"], {})

    def test_start_of_record_then_block_and_back(self):
        tb = Table()
        tb.add("t1", "(inicio del registro)", "En revisión", "inicio del registro", actor="", authority="")
        tb.add("t1", "En revisión", "Bloqueado", "bloqueo", actor="miembro", signal="issue #2, comentario")
        tb.add("t1", "Bloqueado", "En revisión", "desbloqueo", actor="miembro", signal="etiqueta")
        self.assertEqual(tb.run()["conform"], 3)

    def test_review_fails_then_preempted(self):
        tb = Table()
        tb.add("t1", "(inicio del registro)", "En revisión", "inicio del registro")
        tb.add("t1", "En revisión", "En curso", "revisión fallida")
        tb.add("t1", "En curso", "Listo", "desplazada", origin="run 2")
        tb.add("t1", "Listo", "Cancelado", "cancelación", actor="líder", authority=Q, origin="chat")
        self.assertEqual(tb.run()["conform"], 4)

    def test_sensitive_merge_is_human_only(self):
        tb = Table()
        tb.add("t1", "(inicio del registro)", "En revisión", "inicio del registro")
        tb.add("t1", "En revisión", "Hecho", "fusión", actor="líder", authority=H, signal="PR #3", sensitive="yes")
        self.assertEqual(tb.run()["conform"], 2)
        tb.rows[1]["authority"] = A
        self.assertEqual(tb.run()["deviations"], {"authority_less": 1})

    def test_parent_follows_first_child(self):
        tb = Table()
        tb.add("t1", "Backlog", "Listo", "promovida", parent="P")
        tb.add("t1", "Listo", "En curso", "turno", parent="P", origin="run 2")
        tb.add("P", "Backlog", "En curso", "derivada", kind="parent", person="", origin="run 2", signal="tarjeta X-1")
        res = tb.run()
        self.assertEqual((res["conform"], res["run_level"]), (3, {}))


class ByHand(unittest.TestCase):
    def test_put_back_in_the_same_run(self):
        tb = Table()
        tb.add("t1", "Backlog", "Listo", "promovida")
        tb.add("t1", "Listo", "Hecho", "manual", actor="no registrado", authority=H, origin="run 2")
        tb.add("t1", "Hecho", "Listo", "restauración", origin="run 2")
        res = tb.run()
        self.assertEqual(res["conform"], 3)
        self.assertEqual(res["moves_by_hand"], {"found": 1, "put back": 1})

    def test_put_back_in_a_later_run(self):
        tb = Table()
        tb.add("t1", "Backlog", "Hecho", "manual", actor="no registrado", authority=H, origin="run 2")
        tb.add("t1", "Hecho", "Backlog", "restauración", origin="run 3")
        self.assertEqual(tb.run()["deviations"], {"byhand_late": 1})

    def test_kept(self):
        tb = Table()
        tb.add("t1", "Backlog", "Listo", "manual", actor="no registrado", authority=H)
        tb.add("t1", "Listo", "En curso", "turno", origin="run 2")
        res = tb.run()
        self.assertEqual(res["conform"], 2)
        self.assertEqual(res["moves_by_hand"], {"found": 1, "kept": 1})

    def test_in_progress_card_put_back_under_the_limit_goes_to_ready(self):
        tb = Table()
        tb.add("t1", "(inicio del registro)", "En curso", "inicio del registro")
        tb.add("t1", "En curso", "Backlog", "manual", actor="no registrado", authority=H, origin="run 2")
        tb.add("t1", "Backlog", "Listo", "restauración", origin="run 2")
        self.assertEqual(tb.run()["conform"], 3)

    def test_frozen_yes(self):
        tb = Table()
        tb.add("t1", "Backlog", "Listo", "promovida")
        tb.add("t1", "Listo", "Cancelado", "manual", actor="no registrado", authority=H, origin="run 2")
        tb.add("t1", "Cancelado", "Cancelado", "cancelación", actor="líder", authority=Q, origin="chat")
        res = tb.run()
        self.assertEqual(res["conform"], 3)
        self.assertEqual(res["moves_by_hand"]["frozen, then cancelled on the owner's yes"], 1)

    def test_frozen_no_comes_later_and_is_not_late(self):
        tb = Table()
        tb.add("t1", "Backlog", "Listo", "promovida")
        tb.add("t1", "Listo", "Cancelado", "manual", actor="no registrado", authority=H, origin="run 2")
        tb.add("t1", "Cancelado", "Listo", "restauración", origin="chat")
        tb.add("t1", "Listo", "En curso", "turno", origin="run 3")
        self.assertEqual(tb.run()["conform"], 4)

    def test_yes_without_a_frozen_card(self):
        tb = Table()
        tb.add("t1", "Backlog", "Cancelado", "cancelación", actor="líder", authority=Q)
        tb.add("t1", "Cancelado", "Cancelado", "cancelación", actor="líder", authority=Q)
        self.assertEqual(tb.run()["deviations"], {"no_transition": 1})

    def test_done_card_taken_out_by_hand_and_kept(self):
        tb = life(Table())
        tb.add("t1", "Hecho", "En curso", "manual", actor="no registrado", authority=H, origin="run 4")
        tb.add("t1", "En curso", "En revisión", "entrega", actor="miembro", origin="run 5", signal="PR #9")
        self.assertEqual(tb.run()["deviations"], {"final_not_restored": 1})

    def test_restore_with_no_move_by_hand(self):
        tb = Table()
        tb.add("t1", "Backlog", "Listo", "promovida")
        tb.add("t1", "Listo", "Backlog", "restauración")
        self.assertEqual(tb.run()["deviations"], {"restore_wrong": 1})


class Deviations(unittest.TestCase):
    def one(self, tb, expected):
        self.assertEqual(tb.run()["deviations"], expected)

    def test_chain_break(self):
        tb = Table()
        tb.add("t1", "Backlog", "Listo", "promovida")
        tb.add("t1", "En curso", "En revisión", "entrega", actor="miembro", signal="PR #1")
        self.one(tb, {"chain_break": 1})

    def test_first_row_not_in_backlog(self):
        self.one(Table().add("t1", "Listo", "En curso", "turno"), {"chain_break": 1})

    def test_not_a_transition(self):
        self.one(Table().add("t1", "Backlog", "En curso", "turno"), {"no_transition": 1})

    def test_agent_moves_a_done_card(self):
        tb = life(Table())
        tb.add("t1", "Hecho", "En curso", "turno", origin="run 4")
        self.one(tb, {"final_left": 1})

    def test_authority(self):
        self.one(Table().add("t1", "Backlog", "Listo", "promovida", authority=Q), {"authority_more": 1})

    def test_cancelled_by_the_agent_alone(self):
        self.one(Table().add("t1", "Backlog", "Cancelado", "cancelación", actor="líder"), {"authority_less": 1})

    def test_parent_repaired_out_of_a_state_parents_never_have(self):
        tb = Table()
        tb.add("P", "(inicio del registro)", "Listo", "inicio del registro", kind="parent")
        tb.add("P", "Listo", "Backlog", "derivada", kind="parent", origin="run 2", signal="tarjeta X-1")
        tb.add("P2", "(inicio del registro)", "Listo", "inicio del registro", kind="parent")
        res = tb.run()
        self.assertEqual(res["deviations"], {"parent_state": 1})
        self.assertEqual(res["states"], {"parents_start_outside": 2, "parents_end_outside": 1})

    def test_card_frozen_when_the_record_starts(self):
        tb = Table()
        tb.add("t1", "(inicio del registro)", "Cancelado", "inicio del registro")
        tb.add("t1", "Cancelado", "Cancelado", "cancelación", actor="líder", authority=Q, origin="chat")
        tb.add("t2", "(inicio del registro)", "Cancelado", "inicio del registro")
        tb.add("t2", "Cancelado", "Listo", "restauración", origin="chat")
        res = tb.run()
        self.assertEqual((res["conform"], res["states"]), (4, {"frozen_at_start": 2}))

    def test_fixed_actor(self):
        self.one(Table().add("t1", "Backlog", "Listo", "manual", actor="agente", authority=H), {"actor_fixed": 1})

    def test_signal_kind(self):
        tb = Table()
        tb.add("t1", "(inicio del registro)", "En curso", "inicio del registro")
        tb.add("t1", "En curso", "En revisión", "entrega", actor="miembro", signal="correo")
        self.one(tb, {"signal_kind": 1})

    def test_malformed(self):
        self.one(Table().add("t1", "Backlog", "Ready", "promovida"), {"malformed": 1})

    def test_unblock_into_review_from_elsewhere(self):
        tb = Table()
        tb.add("t1", "(inicio del registro)", "En curso", "inicio del registro")
        tb.add("t1", "En curso", "Bloqueado", "bloqueo", actor="miembro", signal="etiqueta")
        tb.add("t1", "Bloqueado", "En revisión", "desbloqueo", actor="miembro", signal="etiqueta")
        self.one(tb, {"no_transition": 1})

    def test_event_without_move(self):
        tb = Table()
        tb.add("t1", "(inicio del registro)", "Listo", "inicio del registro")
        tb.add("t1", "Listo", "En curso", "reanudación", authority=Q)
        self.one(tb, {"event_without_move": 1})

    def test_derived_row_on_a_leaf(self):
        self.one(Table().add("t1", "Backlog", "En curso", "derivada", signal="tarjeta X-1"), {"kind": 1})

    def test_third_promotion(self):
        tb = Table()
        for task in ("t1", "t2", "t3"):
            tb.add(task, "Backlog", "Listo", "promovida")
        self.one(tb, {"promotion_limit": 1})

    def test_two_in_progress_at_the_end_of_a_run(self):
        tb = Table()
        tb.add("t1", "(inicio del registro)", "En curso", "inicio del registro")
        tb.add("t2", "(inicio del registro)", "Listo", "inicio del registro")
        tb.add("t2", "Listo", "En curso", "turno", origin="run 2")
        tb.add("t1", "En curso", "Listo", "desplazada", origin="run 3")
        res = tb.run()
        self.assertEqual(res["run_level"], {"limit_in_progress": 1})

    def test_swap_inside_one_run_is_no_violation(self):
        tb = Table()
        tb.add("t1", "(inicio del registro)", "En curso", "inicio del registro")
        tb.add("t2", "(inicio del registro)", "Listo", "inicio del registro")
        tb.add("t1", "En curso", "Listo", "desplazada", origin="run 2")
        tb.add("t2", "Listo", "En curso", "turno", origin="run 2")
        self.assertEqual(tb.run()["run_level"], {})

    def test_parent_gets_no_derived_row(self):
        tb = Table()
        tb.add("t1", "Backlog", "Listo", "promovida", parent="P")
        tb.add("t1", "Listo", "En curso", "turno", parent="P", origin="run 2")
        tb.add("t1", "En curso", "Listo", "desplazada", parent="P", origin="run 3")
        self.assertEqual(tb.run()["run_level"], {"parent_missing": 1})

    def test_repair_toward_the_merge_is_not_decided(self):
        tb = Table()
        tb.add("t1", "(inicio del registro)", "En curso", "inicio del registro")
        tb.add("t1", "En curso", "Hecho", "fusión", signal="PR #4")
        res = tb.run()
        self.assertEqual((res["deviate"], res["undetermined"]), (0, 1))
        tb.add("t2", "(inicio del registro)", "En curso", "inicio del registro", day=22)
        tb.add("t2", "En curso", "Hecho", "fusión", signal="PR #5", day=22)
        res = tb.run()
        self.assertEqual((res["conform"], res["undetermined"]), (3, 1))


class MovementRules(unittest.TestCase):
    """Rows written after rules commit 3cd1808 (2026-12-21 21:10 UTC)."""

    def rows(self, day):
        tb = Table()
        tb.add("t1", "Backlog", "Listo", "promovida", actor="líder", day=day)
        tb.add("t1", "Listo", "Bloqueado", "bloqueo", actor="agente", signal="etiqueta", day=day)
        tb.add("t2", "Backlog", "Cancelado", "cancelación", actor="agente", authority=Q, day=day)
        tb.add("t3", "Backlog", "Listo", "promovida", day=day)
        return tb

    def test_actor_is_fixed_on_every_row(self):
        self.assertEqual(self.rows(16).run()["deviations"], {})
        self.assertEqual(self.rows(22).run()["deviations"], {"actor_fixed": 3})

    def test_authority_used_may_be_above_the_models(self):
        tb = Table().add("t1", "Backlog", "Listo", "promovida", actor="líder", authority=Q, day=22)
        self.assertEqual(tb.run()["deviations"], {})
        tb = Table().add("t1", "Backlog", "Cancelado", "cancelación", actor="agente", day=22)
        self.assertEqual(tb.run()["deviations"], {"authority_less": 1})

    def test_sensitive_merge_is_the_owners(self):
        tb = Table()
        tb.add("t1", "(inicio del registro)", "En revisión", "inicio del registro", day=22)
        tb.add("t1", "En revisión", "Hecho", "fusión", actor="líder", authority=H, signal="PR #3", sensitive="yes", day=22)
        self.assertEqual(tb.run()["conform"], 2)
        tb.rows[1]["actor"] = "agente"
        self.assertEqual(tb.run()["deviations"], {"actor_fixed": 1})

    def test_resume_is_no_longer_a_word(self):
        tb = Table()
        tb.add("t1", "(inicio del registro)", "Listo", "inicio del registro", day=22)
        tb.add("t1", "Listo", "En curso", "reanudación", actor="líder", authority=Q, day=22)
        self.assertEqual(tb.run()["deviations"], {"malformed": 1})



class Output(unittest.TestCase):
    def test_periods(self):
        tb = life(Table())
        tb.add("t2", "Backlog", "Listo", "promovida", day=19)
        tb.add("t3", "Backlog", "Cancelado", "cancelación", actor="líder", authority=Q, day=22)
        per = tb.run()["periods"]
        self.assertEqual([c["rows"] for c in per.values()], [4, 1, 1])
        self.assertIn("v0.12 + the rules of the movement comment (rules 3cd1808)", per)

    def test_counts_hold_no_id(self):
        res = life(Table(), task="SECRET-TASK", person="SECRET-PERSON").run()
        res.pop("_rows")
        self.assertNotIn("SECRET", repr(res))

    def test_parse_line(self):
        d = parse_line("Movimiento: En curso → En revisión · Evento: entrega · Actor: miembro · "
                       "Autoridad: agente solo · Origen: checks 2026-12-15 10:50 · Señal: PR #9")
        self.assertEqual((d["from"], d["to"], d["event"], d["authority"]),
                         ("En curso", "En revisión", "entrega", "agente solo"))
        self.assertEqual(signal_kind(d["signal"]), "pr")
        d = parse_line("Movimiento: (inicio del registro) → Listo")
        self.assertEqual((d["to"], d["event"]), ("Listo", "inicio del registro"))
        self.assertEqual(signal_kind("issue #2, comentario"), "comment")
        self.assertEqual(signal_kind("—"), "none")


if __name__ == "__main__":
    unittest.main()
