#!/bin/bash
# usage: bench_speech.sh <clips dir> ["modes"]   compares Whisper settings on the same clips
cd "$(dirname "$0")"; D="$1"; M=../models/ggml-large-v3-turbo-q5_0.bin
HINT="Arre, main kal aaunga, theek hai na? Nenu repu matladutanu, sare. GitHub, FastAPI, Postgres."  # shares no Hindi/Telugu phrases with sentences.tsv
run() { n=$1; shift; mkdir -p "out/$(basename "$D")/$n"
  whisper-cli -m $M -t 4 -nt "$@" "$D"/*.wav >"out/$(basename "$D")/$n/all.txt" 2>"out/$(basename "$D")/$n/log.txt"
  echo "=== $n   total: $(grep 'total time' "out/$(basename "$D")/$n/log.txt" | awk '{print $5/1000 "s for all clips"}')"
  grep -v '^\s*$' "out/$(basename "$D")/$n/all.txt"; }
for mode in ${2:-en auto en_hint}; do case $mode in
  en) run en -l en;; auto) run auto -l auto;;
  en_hint) run en_hint -l en --prompt "$HINT";; auto_hint) run auto_hint -l auto --prompt "$HINT";;
esac; done
