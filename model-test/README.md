# Patungan model test (automated)

Swift package that runs steps 2 to 5 of the model testing guide. Not part of the app.

- **In Xcode:** open `Package.swift`, pick a destination (My Mac, then iPhone Duo), Product > Test. Each run writes `results/<destination>.json` and `results/check-<destination>.txt`.
- **In Terminal:** `zsh run-all.sh` builds, runs on this Mac, runs in the iPhone Duo simulator and scores both. Logs go to `logs/`.
- **Score any run:** `python3 score.py results/mac.json`

The 15 chats live in `chats/` and in `Sources/ModelHarness/SampleChats.swift`; expected answers in `expected.md` / `expected.json`. The prompt is in `Sources/ModelHarness/Harness.swift` (bump `instructionsVersion` when you change it).
