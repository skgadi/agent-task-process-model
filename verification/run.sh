#!/usr/bin/env bash
# Runs the model checker on one configuration.
# Usage: ./run.sh <file.cfg> [extra TLC options]
# The full output goes to results/log/<name>.log; progress lines are shown.
# TLC_TIMEOUT=<seconds> stops a run that takes longer; the log then says so.
# Exit 0 only when TLC reports that it finished and found no error.
set -u
cd "$(dirname "$0")"
JAR=.tools/tla2tools.jar
if [ ! -f "$JAR" ]; then
  mkdir -p .tools
  curl -sSL -o "$JAR" https://github.com/tlaplus/tlaplus/releases/latest/download/tla2tools.jar || exit 2
fi
cfg="$1"; shift
name="$(basename "$cfg" .cfg)"
meta="states/$name"; log="results/log/$name.log"
mkdir -p results/log; rm -rf "$meta"
${TLC_TIMEOUT:+timeout "$TLC_TIMEOUT"} java -XX:+UseParallelGC -cp "$JAR" tlc2.TLC -workers auto -metadir "$meta" -config "$cfg" "$@" MC.tla > "$log" 2>&1
[ $? = 124 ] && echo "STOPPED after $TLC_TIMEOUT seconds; not exhaustive." >> "$log"
rm -rf "$meta"
sed -i '/^Picked up /d' "$log"
grep -E "^Progress|states generated|is violated|Error:|completed|Finished" "$log" | tail -6
grep -q "Model checking completed. No error has been found." "$log"
