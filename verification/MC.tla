--------------------------------- MODULE MC ---------------------------------
(* The checked worlds: who owns which task, which task is scored, which is  *)
(* a parent, which needs the owner's approval, which he marked high.        *)
EXTENDS TaskMachine

MCAssignee == [t \in Tasks |->
                 CASE t \in {"t1", "t2"} -> "p1"
                   [] t = "t3"           -> "p2"
                   [] OTHER              -> NoOne]

MCScored == {"t1"}

\* In a world that has the card "pa", it is the parent of t1 and t2.
MCParentOf == [t \in Tasks |->
                 IF t \in {"t1", "t2"} /\ "pa" \in Tasks THEN "pa" ELSE NoOne]

\* In a world where the owner approves ("sens"), t2 is the sensitive task.
MCSensitive == IF "sens" \in Env THEN {"t2"} ELSE {}

\* In a world marked "high", the owner marked t2 high priority.
MCHigh == IF "high" \in Env THEN {"t2"} ELSE {}

\* Streams.  Stream s1 is always active.  In a world marked "two", task t1
\* is in s1 and the other tasks are in s2, whose life is explored; in a world
\* marked "one", every task is in s2.  Otherwise every task is in s1.
MCStreams  == {"s1", "s2"}
MCStreamOf == [t \in Tasks |->
                 IF "one" \in Env \/ ("two" \in Env /\ t # "t1") THEN "s2" ELSE "s1"]
MCMovable  == IF "life" \in Env THEN {"s2"} ELSE {}
=============================================================================
