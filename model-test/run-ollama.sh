#!/bin/zsh
# Runs the 15 chats through GoTo's Gemma 3 27B (Q4_K_M) in Ollama, then scores the run.
# Usage: zsh run-ollama.sh [ollama-model] [v1|v3|both]   (default v3)      Logs: logs/run-ollama.log
set -u
setopt nullglob
cd "$(dirname "$0")"
mkdir -p results logs
MODEL=${1:-hf.co/AsapGuide/gemma3-27b-cpt-gotoai-v3-instruct-Q4_K_M-GGUF:Q4_K_M}
log() { print -- "$@" | tee -a logs/run-ollama.log; }
: > logs/run-ollama.log
if ! command -v ollama > /dev/null; then log "Ollama is not installed: get it from https://ollama.com/download, open it once, then rerun."; exit 1; fi
if ! curl -s localhost:11434/api/version > /dev/null; then log "Ollama is not running: open the Ollama app (or run 'ollama serve'), then rerun."; exit 1; fi
log "== Pulling $MODEL (about 16.5 GB the first time)"
ollama pull "$MODEL" 2>&1 | tail -n 2 | tee -a logs/run-ollama.log
MODE=${2:-v3}
log "== Running 15 chats, prompt $MODE"
python3 run-ollama.py "$MODEL" $MODE 2>&1 | tee -a logs/run-ollama.log
LABEL=$(python3 -c "import re,sys;m=sys.argv[1];print(re.sub(r'[^a-z0-9]+','-',m.lower().split('/')[-1]).strip('-')[:40])" "$MODEL")
for V in ${=${MODE/both/v1 v3}}; do
  F=results/ollama-$LABEL-$V.json
  [[ -f $F ]] || continue
  log "== Score: $V"
  python3 score.py "$F" | tee results/score-ollama-$LABEL-$V.txt | tee -a logs/run-ollama.log
done
log "== Done"
