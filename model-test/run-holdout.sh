#!/bin/zsh
# Holdout test: the 10 chats in holdout/chats, scored against the answers written under each chat.
# Usage: zsh run-holdout.sh [--with-goto]       Results: results/*-holdout*   Log: logs/run-holdout.log
set -u
setopt nullglob
cd "$(dirname "$0")"
mkdir -p results logs
log() { print -- "$@" | tee -a logs/run-holdout.log; }
: > logs/run-holdout.log
SAHABAT=Supa-AI/gemma2-9b-cpt-sahabatai-v1-instruct:q4_k_m
GOTO=hf.co/AsapGuide/gemma3-27b-cpt-gotoai-v3-instruct-Q4_K_M-GGUF:Q4_K_M

log "== 1. Checking your answers"
if ! python3 make-holdout.py 2>&1 | tee -a logs/run-holdout.log; then exit 1; fi
[[ -f holdout/expected.json ]] || exit 1

log "== 2. Freeze record"
{ date; shasum -a 256 Sources/ModelHarness/Harness.swift run-ollama.py score.py holdout/chats/*.txt; } | tee results/holdout-freeze.txt >> logs/run-holdout.log

log "== 3. Apple on-device (this Mac, prompt v3)"
if ! swift build > logs/build-mac.log 2>&1; then
  log "Mac build FAILED:"; grep -E "error:" logs/build-mac.log | head -20 | tee -a logs/run-holdout.log; exit 1
fi
swift run --skip-build harness run holdout/chats > results/apple-v3-holdout.json 2> logs/run-mac.err
python3 score.py results/apple-v3-holdout.json holdout/expected.json | tee results/score-apple-v3-holdout.txt | tee -a logs/run-holdout.log

log "== 4. Sahabat-AI 9B (Ollama, prompt v3)"
if ! curl -s localhost:11434/api/version > /dev/null; then log "Ollama is not running: open the Ollama app, then rerun."; exit 1; fi
python3 run-ollama.py "$SAHABAT" v3 holdout/chats 2>&1 | tee -a logs/run-holdout.log
for F in results/ollama-gemma2-9b*-v3-holdout.json; do
  python3 score.py "$F" holdout/expected.json | tee results/score-sahabat-v3-holdout.txt | tee -a logs/run-holdout.log
done

if [[ "${1:-}" == "--with-goto" ]]; then
  log "== 5. GoTo Gemma 3 27B (Ollama, prompt v3)"
  python3 run-ollama.py "$GOTO" v3 holdout/chats 2>&1 | tee -a logs/run-holdout.log
  for F in results/ollama-gemma3-27b*-v3-holdout.json; do
    python3 score.py "$F" holdout/expected.json | tee results/score-goto-v3-holdout.txt | tee -a logs/run-holdout.log
  done
fi
log "== Done. Scores: results/score-*-holdout.txt"
