#!/usr/bin/env python3
"""Checks the holdout chats and builds holdout/expected.json from the answers written under each chat.

Each file in holdout/chats/ holds a pasted chat, then a line '=== expected ===', then the right answer.
Run: python3 make-holdout.py   (prints each chat's split so you can check your own answers)
"""
import json, os, re, sys
from fractions import Fraction as F

HERE = os.path.dirname(os.path.abspath(__file__))
FOLDER = os.path.join(HERE, "holdout", "chats")
MARKER = "=== expected ==="
EVERYONE = {"semua", "everyone", "all", "bareng"}

def rupiah(t):
    if not t: return None
    t = t.lower().replace("rp", "").replace(",-", "").strip()
    if t in {"?", "-", ""}: return None
    for w, v in (("goceng", 5000), ("ceban", 10000)):
        if w in t: return v
    m = re.search(r"(\d+(?:[.,]\d+)?)\s*(?:jt|juta)", t)
    if m: return round(float(m.group(1).replace(",", ".")) * 1e6)
    m = re.search(r"(\d+(?:[.,]\d+)?)\s*(?:rb|ribu|k)\b", t)
    if m: return round(float(m.group(1).replace(",", ".")) * 1e3)
    m = re.search(r"\d{1,3}(?:\.\d{3})+", t)
    if m: return int(m.group(0).replace(".", ""))
    m = re.search(r"\d+", t)
    return int(m.group(0)) if m else None

def parse_answer(cid, lines):
    items, fees, errors = [], dict(servicePercent=0, taxPercent=0, delivery=0, discount=0, taxOnService=True), []
    for n, raw in enumerate(lines, 1):
        line = raw.strip()
        if not line or line.startswith("#") or line.lower() == "none": continue
        if line.lower().startswith("fees:"):
            body = line[5:].lower()
            m = re.search(r"(?:service|servis)\s*(\d+(?:[.,]\d+)?)\s*%", body)
            if m: fees["servicePercent"] = float(m.group(1).replace(",", "."))
            m = re.search(r"(?:pajak|tax|pb1|ppn)\s*(\d+(?:[.,]\d+)?)\s*%", body)
            if m: fees["taxPercent"] = float(m.group(1).replace(",", "."))
            m = re.search(r"(?:ongkir|delivery)\s*([^,]+)", body)
            if m: fees["delivery"] = rupiah(m.group(1)) or 0
            m = re.search(r"(?:diskon|discount|promo)\s*([^,]+)", body)
            if m: fees["discount"] = rupiah(m.group(1)) or 0
            for k in ("servicePercent", "taxPercent"):
                if fees[k] == int(fees[k]): fees[k] = int(fees[k])
            continue
        m = re.match(r"^([^:|]+):\s*([^|]+)\|\s*(\d+)\s*\|\s*(.+)$", line)
        if not m:
            errors.append(f"{cid} answer line {n}: can't read '{line}'. Use 'Name[, Name2]: item | qty | price'")
            continue
        owners = [o.strip() for o in m.group(1).split(",") if o.strip()]
        qty, price_text = int(m.group(3)), m.group(4).strip()
        unit_price = price_text.startswith("@")
        price = rupiah(price_text.lstrip("@").strip())
        total = None if price is None else (price * qty if unit_price else price)
        items.append(dict(name=m.group(2).strip(), owners=owners, quantity=qty, lineTotal=total))
    people = []
    for it in items:
        for o in it["owners"]:
            if o.lower() not in EVERYONE and not any(p.lower() == o.lower() for p in people): people.append(o)
    for it in items:
        if any(o.lower() in EVERYONE for o in it["owners"]): it["owners"] = list(people)
    return people, items, fees, errors

def split(people, items, fe):
    sub = {p: F(0) for p in people}
    unpriced = [i["name"] for i in items if i["lineTotal"] is None]
    for i in items:
        if i["lineTotal"] is None: continue
        for o in i["owners"]: sub[o] += F(i["lineTotal"], len(i["owners"]))
    T = sum(sub.values()); out = {}
    for p in people:
        d = F(fe["discount"]) * sub[p] / T if T else 0
        b = (sub[p] - d) * (1 + F(fe["servicePercent"]) / 100) * (1 + F(fe["taxPercent"]) / 100)
        out[p] = b + F(fe["delivery"], len(people))
    total = sum(out.values()); fl = {p: int(v) for p, v in out.items()}
    for p in sorted(people, key=lambda p: -(out[p] - int(out[p])))[:int(total) - sum(fl.values())]: fl[p] += 1
    return fl, unpriced

def rp(n): return "Rp" + f"{n:,}".replace(",", ".")

def main():
    files = sorted(f for f in os.listdir(FOLDER) if f.endswith(".txt")) if os.path.isdir(FOLDER) else []
    if not files:
        print(f"No chats yet. Put one .txt file per chat in {FOLDER} (see holdout/TEMPLATE.txt)."); sys.exit(1)
    expected, errors = [], []
    for f in files:
        cid = f[:-4]; text = open(os.path.join(FOLDER, f), encoding="utf-8").read()
        if MARKER not in text:
            errors.append(f"{cid}: no '{MARKER}' line"); continue
        chat, answer = text.split(MARKER, 1)
        if not chat.strip(): errors.append(f"{cid}: the chat part is empty")
        people, items, fees, errs = parse_answer(cid, answer.splitlines()); errors += errs
        totals, unpriced = split(people, items, fees) if people else ({}, [])
        expected.append(dict(id=cid, title=cid, people=people, items=items, fees=fees, notes="holdout", expectedTotals=totals))
        fee_bits = [f"service {fees['servicePercent']}%" if fees["servicePercent"] else "", f"pajak {fees['taxPercent']}%" if fees["taxPercent"] else "",
                    f"ongkir {rp(fees['delivery'])}" if fees["delivery"] else "", f"diskon {rp(fees['discount'])}" if fees["discount"] else ""]
        print(f"\n{cid}: {len(chat.strip().splitlines())} chat lines, {len(items)} items, fees: {', '.join(b for b in fee_bits if b) or 'none'}")
        for p, v in totals.items(): print(f"   {p:<12} {rp(v)}")
        if unpriced: print(f"   no price (Needs a look): {', '.join(unpriced)}")
        if not people: print("   no orders")
    if errors:
        print("\nFix these first:"); [print("  - " + e) for e in errors]; sys.exit(1)
    json.dump(expected, open(os.path.join(HERE, "holdout", "expected.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print(f"\nOK: {len(expected)} chats -> holdout/expected.json. Check the totals above match what the group really paid.")

if __name__ == "__main__":
    main()
