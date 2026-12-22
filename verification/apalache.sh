#!/usr/bin/env bash
# Cross-check with the second engine: runs Apalache on the main worlds and on
# the mutants the first engine breaks within the bound; writes results/cross-check.txt.
# Usage: ./apalache.sh           after ./run-all.sh (it reads the first engine's logs)
#        BOUND=8 JOBS=2 LIMIT=1500 ./apalache.sh   steps, runs at a time, seconds per run
# Needs Java 17 or later and network access for the first run (the checker is
# downloaded into .tools/, which is not committed).  Exit 0 only when no main world
# shows a violation and every mutant within the bound is found.
set -u
cd "$(dirname "$0")"
BOUND="${BOUND:-8}"; JOBS="${JOBS:-2}"; LIMIT="${LIMIT:-1500}"
APA=.tools/apalache/bin/apalache-mc
if [ ! -x "$APA" ]; then
  mkdir -p .tools
  curl -sSL -o .tools/apalache.tgz https://github.com/apalache-mc/apalache/releases/latest/download/apalache.tgz || exit 2
  tar xzf .tools/apalache.tgz -C .tools || exit 2
fi
mkdir -p results/log; rm -rf .tools/apa; rm -f results/log/apalache-*.log
python3 mkapa.py .tools/apa "$BOUND" > .tools/apa.jobs || exit 2
one() {  # kind name property configuration
  local log="$PWD/results/log/apalache-$2.log"
  ( cd .tools/apa && timeout "$LIMIT" ../apalache/bin/apalache-mc check --config="$4" --length="$BOUND" \
      --inv="$3" --out-dir="out/$2" MCX.tla > "$log" 2>&1
    rc=$?
    [ $rc = 124 ] && echo "STOPPED after $LIMIT seconds." >> "$log"
    [ $rc = 137 ] && echo "STOPPED for lack of memory." >> "$log" )
  sed -i '/^Picked up /d' "$log"
  echo "$2: $(grep -E 'The outcome is|STOPPED' "$log" | tail -1 | sed 's/.* - //')"
}
export -f one; export BOUND LIMIT; export JVM_ARGS="${JVM_ARGS:--Xmx3g}"   # the solver needs several GB more per run: two runs at a time in 16 GB
# mutants first (short), then the worlds
sort -k1,1r .tools/apa.jobs | xargs -P "$JOBS" -L 1 bash -c 'one "$@"' _
python3 mkapa.py --summary "$BOUND"
