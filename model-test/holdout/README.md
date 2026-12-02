# Holdout test

The v3 rules were written while looking at the 15 sample chats, so their scores flatter the rules.
This test uses 10 chats nobody has tuned anything on. Its scores are the ones to quote in the post.

## 1. Collect 10 chats

- Real group orders from your own WhatsApp (select the messages, copy, paste). Fewer than 10 real ones? Ask a friend to write the rest in their own words.
- Change every name to a fake one, consistently within the chat. Remove phone numbers and anything private.
- Keep everything else exactly as written: slang, typos, emoji, timestamps, chit-chat.
- Aim for a mix: at least 3 with fees (service, pajak, ongkir, diskon), 2 with a shared item, 2 where someone changes or cancels an order. One with no orders at all is a bonus.

## 2. Write the right answer under each chat

One file per chat in `holdout/chats/`, named `holdout-01.txt` to `holdout-10.txt`. See `TEMPLATE.txt`.

Under the chat, add a line `=== expected ===`, then one line per item:

    Name: item | quantity | price
    Name, Name2: shared item | quantity | price
    semua: item for everyone | quantity | price
    fees: service 5%, pajak 10%, ongkir 12rb, diskon 15rb

- `price` is the total for that line (`2 es teh` for 10rb → `10rb`). Put `@` in front for a per-unit price (`@5rb` → 2 × 5rb).
- No price in the chat? Write `?`.
- Cancelled items are simply not listed. A chat with no orders: write `none`.

Write the answers before running any model, and don't change them after seeing results.

## 3. Check your answers

    python3 make-holdout.py

It prints each person's total under the default rules (service on the subtotal, pajak on subtotal + service, ongkir split equally). Compare with what the group really paid; fix typos until it says OK.

## 4. Run

    zsh run-holdout.sh             # Apple on-device + Sahabat-AI 9B, a few minutes
    zsh run-holdout.sh --with-goto # also GoTo 27B, about 10 more minutes

## The freeze rule

From step 2 until the scores are in, nothing changes: not the prompt, the Swift rules, the runner or the answers.
`run-holdout.sh` records fingerprints of those files next to the scores, so the result can be traced.
