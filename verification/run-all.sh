#!/usr/bin/env bash
# Runs every check and writes results/checks.txt.
# Usage: ./run-all.sh            run everything (about three and a half hours on 2 cores)
#        ./run-all.sh --reuse    keep the logs that are newer than the specification
#        SKIP_BIG=1 ./run-all.sh --reuse    as above, without the two largest checks
#        PART=1 ./run-all.sh, then PART=2, PART=3 and PART=4 with --reuse: the same run
#        in four parts (main checks; mutants, liveness, open points, questions, random
#        traces; the two largest checks; the life world with pushes, more than two hours,
#        with a checkpoint every 15 minutes), for a machine that limits the time of a
#        command.  If PART=4 is stopped, resume it by hand with the same -fp and -seed
#        and -recover <the checkpoint folder under states/life-push>.
# Exit 0 only if the main checks pass, every action is taken in at least one of
# them, every mutant violates the property it must violate, the liveness
# properties hold and their mutants fail, and every open point behaves as
# recorded.  Questions are recorded, not required.
set -u
cd "$(dirname "$0")"
reuse=0; [ "${1:-}" = "--reuse" ] && reuse=1
python3 mkcfg.py > /dev/null
list() { python3 -c "import mkcfg; print(' '.join($1))"; }
fresh() { [ $reuse = 1 ] && [ -f "results/log/$1.log" ] && [ "results/log/$1.log" -nt TaskMachine.tla ] && [ "results/log/$1.log" -nt MC.tla ]; }
part="${PART:-0}"
want() { [ "$part" = 0 ] || [ "$part" = "$1" ]; }
if want 1; then
# main checks, the smaller worlds first, each with the count of its actions
big=" $(list "mkcfg.BIG + mkcfg.HUGE") "
for w in $(list "list(mkcfg.WORLDS)"); do
  case "$big" in *" $w "*) ;; *) fresh "$w" || ./run.sh "$w.cfg" -coverage 600 ;; esac
done
fi
if want 2; then
for m in mutants/*.cfg open/*.cfg live/*.cfg; do
  n="$(basename "$m" .cfg)"
  # the checks of the earlier reading of A-55 count their actions: one action
  # (the owner confirms the values) exists only there
  case "$n" in A55-*) cov="-coverage 600" ;; *) cov="" ;; esac
  fresh "$n" || ./run.sh "$m" $cov > /dev/null
done
for q in questions/*.cfg; do
  n="$(basename "$q" .cfg)"
  fresh "$n" || TLC_TIMEOUT=600 ./run.sh "$q" > /dev/null
done
if ! fresh slice1-full-simulation; then
  mkdir -p states/sim
  java -XX:+UseParallelGC -cp .tools/tla2tools.jar tlc2.TLC -workers auto -metadir states/sim \
    -config slice1.cfg -simulate num=60000 -depth 80 MC.tla > results/log/slice1-full-simulation.log 2>&1
  sed -i '/^Picked up /d' results/log/slice1-full-simulation.log
  rm -rf states
fi
fi
if want 3; then
# the two largest checks (about 25 and 40 minutes), without the count of actions,
# which the smaller worlds give; SKIP_BIG=1 leaves their logs as they are, and
# the summary then says if they are older than the specification
if [ "${SKIP_BIG:-0}" != 1 ]; then
  for w in $(list mkcfg.BIG); do fresh "$w" || ./run.sh "$w.cfg"; done
fi
fi
if want 4; then
# the life world with pushes; its actions are counted in the approval world with pushes
if [ "${SKIP_BIG:-0}" != 1 ]; then
  for w in $(list mkcfg.HUGE); do fresh "$w" || ./run.sh "$w.cfg" -fp 83 -seed 1 -checkpoint 15; done
fi
fi
python3 summarize.py
