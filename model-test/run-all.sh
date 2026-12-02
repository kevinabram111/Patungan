#!/bin/zsh
# Steps 2-5 of the model testing guide in one go:
#   on this Mac (swift run), then in the iPhone Duo simulator (xcodebuild test), then scores both.
# Usage: zsh run-all.sh        Logs: logs/   Results: results/
set -u
setopt nullglob
cd "$(dirname "$0")"
mkdir -p results logs
log() { print -- "$@" | tee -a logs/run-all.log; }
: > logs/run-all.log

log "== Environment"
{ sw_vers; xcodebuild -version; } 2>&1 | tee -a logs/run-all.log

log "== Build for this Mac"
if ! swift build > logs/build-mac.log 2>&1; then
  log "Mac build FAILED:"; grep -E "error:" logs/build-mac.log | head -20 | tee -a logs/run-all.log; exit 1
fi

log "== Step 2: availability on this Mac"
V=$(grep -m1 "instructionsVersion = " Sources/ModelHarness/Harness.swift | sed -E 's/.*"(.*)".*/\1/')
log "prompt version $V"
swift run --skip-build harness check 2>&1 | tee results/check-mac-$V.txt | tee -a logs/run-all.log

log "== Steps 3-4: 15 chats on this Mac"
swift run --skip-build harness run > results/mac-$V.json 2> logs/run-mac.err
python3 score.py results/mac-$V.json | tee results/score-mac-$V.txt | tee -a logs/run-all.log

log "== Step 5: iPhone Duo simulator"
DUO_ID=$(xcrun simctl list devices available -j | python3 -c '
import json, sys
devs = json.load(sys.stdin)["devices"]
duo = [(rt, d) for rt, ds in devs.items() for d in ds if "duo" in d["name"].lower()]
print(sorted(duo)[-1][1]["udid"] if duo else "")')
if [[ -z "$DUO_ID" ]]; then log "No iPhone Duo simulator found"; exit 1; fi
SCHEME=$(xcodebuild -list 2>/dev/null | awk '/Schemes:/{f=1;next} f&&NF{print $1}' | grep -m1 -- "-Package" || echo PatunganModelTest)
log "device $DUO_ID, scheme $SCHEME"
rm -f results/sim-*duo*-$V.json
xcodebuild test -scheme "$SCHEME" -destination "platform=iOS Simulator,id=$DUO_ID" > logs/xcodebuild-duo.log 2>&1
DUO_JSON=$(ls -t results/sim-*duo*-$V.json 2>/dev/null | head -1)
if [[ -z "$DUO_JSON" ]]; then
  log "Duo run produced no results; last lines of logs/xcodebuild-duo.log:"; tail -25 logs/xcodebuild-duo.log | tee -a logs/run-all.log; exit 1
fi
cat results/check-sim-*duo*-$V.txt | tee -a logs/run-all.log
python3 score.py "$DUO_JSON" | tee results/score-duo-$V.txt | tee -a logs/run-all.log
log "== Done. Still manual: fold during a run, Simulated Foundation Models Availability, simulator language switch."
