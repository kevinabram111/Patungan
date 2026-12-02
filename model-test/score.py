#!/usr/bin/env python3
"""Scores the Swift harness output against expected.json.

A chat is exact when the people, each person's item subtotal, any unpriced items and every fee match.

Usage: python3 score.py results.json [expected.json]
The input is the JSON array the ModelTest.swift harness prints (copy it from the console).
"""
import json, re, sys
from fractions import Fraction

SLANG = {"goceng": 5000, "ceban": 10000}

def rupiah(text):
    """'25rb' -> 25000, 'Rp 27.000' -> 27000, '1,2jt' -> 1200000, 'goceng' -> 5000. None if unknown."""
    if text is None: return None
    t = text.lower().replace("rp", "").replace(",-", "").strip().lstrip("@").strip()
    for word, value in SLANG.items():
        if word in t: return value
    m = re.search(r"(\d+(?:[.,]\d+)?)\s*(jt|juta)", t)
    if m: return round(float(m.group(1).replace(",", ".")) * 1_000_000)
    m = re.search(r"(\d+(?:[.,]\d+)?)\s*(rb|ribu|k)\b", t)
    if m: return round(float(m.group(1).replace(",", ".")) * 1_000)
    m = re.search(r"\d{1,3}(?:\.\d{3})+", t)
    if m: return int(m.group(0).replace(".", ""))
    m = re.search(r"\d+", t)
    if m:
        n = int(m.group(0))
        return n if n >= 1000 else None   # a bare "25" is ambiguous: counts as unparsed
    return None

def percent(text):
    if not text: return 0
    m = re.search(r"(\d+(?:[.,]\d+)?)\s*%", text)
    return float(m.group(1).replace(",", ".")) if m else None

def norm(names): return tuple(sorted(n.strip().lower() for n in names))

def subtotals(people, items):
    """Per-person subtotal in rupiah, plus the owners of any item without a usable price.
    Comparing money per person (not item structure) accepts equivalent answers, such as
    one shared 'es jeruk 2 x 8.000' instead of one es jeruk each."""
    names = [p.strip().lower() for p in people]
    totals = {n: Fraction(0) for n in names}
    unpriced = set()
    for owners, total in items:
        owners = [o.strip().lower() for o in owners] or names     # empty owners = everyone
        if total is None:
            unpriced.update(owners); continue
        for o in owners:
            totals[o] = totals.get(o, Fraction(0)) + Fraction(total, len(owners))
    return {k: v for k, v in totals.items()}, unpriced

def model_items(order):
    out = []
    for i in order.get("items", []):
        price = rupiah(i.get("priceText"))
        qty = i.get("quantity") or 1
        total = None if price is None else (price if i.get("priceIsForAllUnits") else price * qty)
        out.append((i.get("owners") or [], total))
    return out

def rp(x): return f"Rp{int(x):,}".replace(",", ".")

def main(path, expected_path="expected.json"):
    expected = {e["id"]: e for e in json.load(open(expected_path))}
    results = {r["id"]: r for r in json.load(open(path))}
    exact = 0
    print(f"{'chat':<9} {'result':<8} details")
    for cid, e in expected.items():
        r = results.get(cid)
        if r is None:
            print(f"{cid:<9} {'missing':<8}"); continue
        if r.get("error"):
            print(f"{cid:<9} {'ERROR':<8} {r['error']}"); continue
        order = r["order"] or {}
        problems = []
        if norm(order.get("people", [])) != norm(e["people"]):
            problems.append(f"people {order.get('people')} vs {e['people']}")
        want, want_unpriced = subtotals(e["people"], [(i["owners"], i["lineTotal"]) for i in e["items"]])
        got, got_unpriced = subtotals(order.get("people", []), model_items(order))
        for name in sorted(set(want) | set(got)):
            w, g = want.get(name, 0), got.get(name, 0)
            if w != g: problems.append(f"{name} subtotal {rp(g)} vs {rp(w)}")
        if want_unpriced != got_unpriced:
            problems.append(f"unpriced items for {sorted(got_unpriced)} vs {sorted(want_unpriced)}")
        f, ef = order.get("fees") or {}, e["fees"]
        checks = [("service", percent(f.get("serviceText")), ef["servicePercent"]),
                  ("tax", percent(f.get("taxText")), ef["taxPercent"]),
                  ("delivery", rupiah(f.get("deliveryText")) or 0, ef["delivery"]),
                  ("discount", rupiah(f.get("discountText")) or 0, ef["discount"])]
        for name, g, w in checks:
            if g != w: problems.append(f"{name} {g} vs {w}")
        ok = not problems
        exact += ok
        secs = r.get("seconds")
        timing = f"{secs:.1f}s" if isinstance(secs, (int, float)) else ""
        print(f"{cid:<9} {'exact' if ok else 'wrong':<8} {timing}  {'; '.join(problems)}")
    print(f"\nExact: {exact} of {len(expected)}")

if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "results/swift.json",
         sys.argv[2] if len(sys.argv) > 2 else "expected.json")
