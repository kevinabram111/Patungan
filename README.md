# Patungan

<img width="1728" height="1084" alt="Screenshot 2026-12-02 at 21 32 51" src="https://github.com/user-attachments/assets/a33c247c-e7fe-438a-bcc6-a5e2ab52c5cc" />

**Split a group food order straight from the chat.** Paste the WhatsApp group order (or scan screenshots of it, or the receipt) and Patungan works out who pays what: slang, cancellations, shared items, fees and discounts included.

*Bagi tagihan pesanan bareng langsung dari chat grup.*

Built for the **iPhone Duo**: folded, it's a paste screen and a result screen; unfolded, the chat sits on the left and the split updates live on the right.

<!-- Demo: add docs/demo.gif (or a link to the video) here. -->

> A personal side project, built and recorded in the **Xcode iPhone Duo simulator** (Xcode 27, iOS 27.2). I don't own an iPhone Duo.

---

## What it does

- **Reads real group-chat Indonesian.** `25rb`, `16k`, `goceng`, `ceban`, `samain kayak Budi`, `es teh 2 buat kita berdua 16k` (shared, 16k in all), `ayam geprek level 3` (spice, not quantity), `eh ga jdi kerupuk` (cancelled), chit-chat and emoji ignored.
- **Splits the bill properly.** Discounts are shared in proportion to each person's order, service is charged on the discounted amount, tax on top, delivery split equally, and every share is rounded to the rupiah so the shares add up to the total.
- **Scans photos on the phone.** Pick up to 10 photos. Chat screenshots (group or one-to-one) become chat lines; a receipt becomes a price list the orders claim from, and anything nobody claimed waits under *Not claimed yet*. Text recognition runs on the device and photos are never uploaded.
- **Shows its work.** Every chat line is marked with how it was read. Anything unsure goes to **Needs a look** instead of being guessed: an item with no price, a cancellation that matches nothing, a total that doesn't match the chat, unclaimed receipt items.
- **Lets you fix anything in place.** Change an item's price, quantity or who shares it; add someone who isn't in the chat; swipe a chat line away; rename a person. Deletes can be undone, and edits survive re-reads and show on both sides.
- **Shares the result.** Copy a text summary for the group, or share the whole split as an image.

## How it works

```
 Chat text ──▶ Reader ──────────▶ OrderResolver ──────▶ SplitCalculator ──▶ Split
 (pasted, or   (what each line    (owners, prices,      (fees, discount,
  from photos)  orders, cancels    cancellations,        rounding)
                or copies)         what needs a look)
```

**The AI only reads. Plain code does the money.** The reader reports what each line says; everything that decides who pays what is ordinary Swift that double-checks the reader. An item only counts if its name is really in that line, and a price only if it's really written there. When something doesn't add up, it's flagged, not guessed.

The reader is chosen in the app's toolbar (**Reader** menu):

| Reader | What it is |
| --- | --- |
| **Dummy data** (default) | Sahabat-AI's real recorded readings for the 15 sample chats; any other line goes to the rule-based reader. Works with no backend. Scenarios simulate a slow Mac, an offline Mac and every reader failing. |
| **Mac backend** | A small FastAPI server on your Mac running [Sahabat-AI](https://huggingface.co/GoToCompany) 9B through [Ollama](https://ollama.com). Local, free, no API key; the chat only goes to your own computer. If the Mac can't be reached, the app falls back to the rule-based reader and says so. |

### Why Sahabat-AI and not Apple's on-device model

I started with Apple's on-device model (Foundation Models). On my 15 test chats it got **4 of 15** splits exactly right, on the Mac and in the iPhone Duo simulator alike. Two Indonesian models running locally through Ollama did better:

| Model | Exact splits on the 15 test chats | Time per chat |
| --- | --- | --- |
| Apple Foundation Models (on-device) | 4 / 15 | ~1–20 s |
| Sahabat-AI 9B (Q4, Ollama) | **13 / 15** | ~4–17 s |
| GoTo 27B (Q4, Ollama) | 9 / 15 | ~11–119 s |

These 15 chats were also used to tune the prompt and the rules, so treat the numbers as the reason for the choice, not as accuracy on new chats. The harness, the chats, the expected answers and every raw result are in [`model-test/`](model-test), including a guide for a 10-chat holdout test.

## Repository layout

| Folder | What's in it |
| --- | --- |
| [`ios/`](ios) | The SwiftUI app (MVVM). Open `ios/ai-project-ios.xcodeproj`. |
| [`ios-tests/`](ios-tests) | A Swift package mirroring the app's logic (everything except the views) so it can be tested with `swift test`, no simulator needed. |
| [`backend/`](backend) | FastAPI server that reads chats with Sahabat-AI through Ollama. |
| [`model-test/`](model-test) | The model comparison harness, the 15 sample chats, expected answers, results and the holdout guide. |

Inside the app (`ios/ai-project-ios/`):

| Folder | What's in it |
| --- | --- |
| `App/` | `AppDependencies`: builds the reader chain and the photo scanner |
| `Domain/` | Models and the pure logic: `OrderResolver`, `SplitCalculator`, `FeeParser`, `BillMerger`, `BillChecker`, `ReceiptParser`, `ScreenshotChatParser` |
| `Data/` | Readers (backend, rule-based, recorded), the reading cache, the network client, Vision text scanning |
| `Features/BillSplit/` | `BillSplitViewModel` and the views for the folded and unfolded layouts |
| `DesignSystem/` | Tokens (spacing, radius, colour, type) and shared components; the views use nothing else |

## Getting started

### Requirements

- An Apple silicon Mac with **Xcode 27** and the **iOS 27.2 SDK** (for the iPhone Duo simulator).
- For the Mac backend: [Ollama](https://ollama.com), [uv](https://docs.astral.sh/uv/) and about 6 GB of disk for the model.

### 1. Run the app (no backend needed)

```bash
git clone https://github.com/kevinabram111/patungan.git
open patungan/ios/ai-project-ios.xcodeproj
```

Pick the **iPhone Duo** simulator and press ⌘R. Paste a chat, or try one of the samples from the speech-bubble menu. The simulator's bottom bar switches between folded and unfolded.

### 2. Run it with the AI on your Mac

```bash
brew install ollama uv
ollama serve                      # or open the Ollama app
ollama pull Supa-AI/gemma2-9b-cpt-sahabatai-v1-instruct:q4_k_m

cd patungan/backend
uv sync
uv run fastapi dev app/main.py    # http://127.0.0.1:8000, docs at /docs
```

Check it's ready with `curl -s localhost:8000/v1/health` (`"modelReady": true`), then choose **Reader → Mac backend** in the app. The simulator reaches the server at `127.0.0.1:8000`. More in [`backend/README.md`](backend/README.md).

### 3. On a real iPhone (same Wi-Fi)

Start the server for the network with an `API_TOKEN` set in `backend/.env`:

```bash
uv run fastapi run app/main.py --host 0.0.0.0
```

Then create `ios/Secrets.xcconfig` (git-ignored), set it as the target's configuration in Xcode, and allow the Local Network prompt on first launch:

```
BACKEND_URL = http:/$()/192.168.x.x:8000
BACKEND_API_TOKEN = <the same token>
```

(`$()` keeps `//` from being read as a comment in xcconfig files.)

## Tests

| Where | Command | What it covers |
| --- | --- | --- |
| `ios-tests/` | `swift test` | 126 Swift Testing tests (181 cases with their parameterised inputs): the 15 sample chats end to end, the split rules, parsers, cancellations, screenshot and receipt reading, undo, the ViewModel's read states and the backend contract |
| `backend/` | `uv run pytest` | 33 tests; no model or Ollama needed (a fake model client and a mocked HTTP transport) |
| `model-test/` | `zsh run-all.sh` | Runs the 15 chats through Apple's on-device model on the Mac and in the simulator, and scores them; `run-ollama.sh` and `run-holdout.sh` cover the Ollama models and the holdout |

`ios-tests/` mirrors the app's logic files, so keep both copies in step when you change one.

## Privacy

- Chats are read either on the phone (rule-based reader) or by the server on **your own** Mac. Nothing goes to a cloud service and there's no API key.
- Photos are read on the phone with Apple's Vision framework and never uploaded.
- The backend doesn't log chats unless you turn on `LOG_REQUESTS` yourself.

## Known limits

- Tuned for WhatsApp. Screenshots from chats without a time on every message (such as iMessage) aren't read.
- In a group screenshot, a message that starts with one capitalised word on its own line can be mistaken for a sender's name; renaming the person fixes it.
- A receipt's rounding line is skipped, so its total can differ by a few hundred rupiah.
- The AI part needs the Mac running; without it, the simpler rule-based reader takes over.
- Built and tested in the simulator only; Local Network permission handling still needs a check on a real iPhone.

## Credits

- [Sahabat-AI](https://huggingface.co/GoToCompany) by GoTo, quantised for Ollama by Supa-AI.
- [Ollama](https://ollama.com), [FastAPI](https://fastapi.tiangolo.com) and [uv](https://docs.astral.sh/uv/).
- Apple's Vision framework for on-device text recognition.

## License

[MIT](LICENSE) © 2026 Kevin Abram
