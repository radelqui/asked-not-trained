#!/bin/sh
# Runs every case in this folder through the spec gate and prints what it answered.
#
#   ./run-cases.sh                 # one run of each case, with `generalstaff` on PATH
#   ./run-cases.sh 3               # three runs of each case
#   GS="bun src/cli.ts" ./run-cases.sh
#
# GS is the command that runs generalstaff; it may hold several words.
# Run it from the folder that holds provider_config.yaml: the gate reads its
# configuration (and the key, from the environment) from the current directory.
set -u
here=$(cd "$(dirname "$0")" && pwd)
gs=${GS:-generalstaff}
runs=${1:-1}

# The value of one string field of the verdict JSON (one field per line).
field() { printf '%s\n' "$out" | sed -n "s/^ *\"$1\": \"\([^\"]*\)\",\{0,1\}\$/\1/p" | head -1; }

while IFS="	" read -r card anchor expected; do
  case "$card" in ''|'#'*) continue ;; esac
  n=1
  while [ "$n" -le "$runs" ]; do
    start=$(date +%s)
    out=$($gs spec check --anchor "$here/$anchor" --card "$here/$card" --json 2>&1)
    code=$?
    secs=$(( $(date +%s) - start ))
    verdict=$(field verdict)
    model=$(field model)
    reason=$(printf '%s\n' "$out" | sed -n 's/^ *"reason": "//p' | sed 's/",$//; s/\\"/"/g')
    if [ -z "$verdict" ]; then verdict="ERROR"; reason=$(printf '%s\n' "$out" | tr '\n' ' ' | cut -c1-400); fi
    printf '%-30s run %s  exit %s  %-8s %-14s %2ss  expected %s\n' "$card" "$n" "$code" "$verdict" "$model" "$secs" "$expected"
    printf '     reason: %s\n' "$reason"
    n=$((n + 1))
  done
done < "$here/cases.tsv"
