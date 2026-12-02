#!/bin/zsh
# Copies the backend's contract examples into the test fixtures. Run after changing backend/contract.
set -e
here="${0:A:h}"
backend="${1:-$here/../backend}"
cp "$backend"/contract/*.json "$here/PatunganTests/Fixtures/Contract/"
echo "Copied $(ls "$backend"/contract/*.json | wc -l | tr -d ' ') files from $backend/contract"
