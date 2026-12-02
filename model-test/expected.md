# Expected results

Line totals in rupiah. Shared items list every owner. Totals use the default split rules (service on discounted subtotal, PB1 on subtotal + service, delivery split equally, largest-remainder rounding to Rp1).

## core-01: Tidy list (worked example)

| Owner(s) | Item | Qty | Line total |
| --- | --- | --- | --- |
| Andi | nasi goreng | 1 | Rp25.000 |
| Budi | es teh | 2 | Rp16.000 |
| Caca | mie ayam | 1 | Rp22.000 |
| Andi, Budi, Caca | pizza | 1 | Rp90.000 |

Fees: service 5%, PB1 10%
Totals: Andi Rp63.525, Budi Rp53.130, Caca Rp60.060 (total Rp176.715)

Note: Bareng = shared by everyone

## core-02: WhatsApp copy: timestamps, pronouns, samain

| Owner(s) | Item | Qty | Line total |
| --- | --- | --- | --- |
| Budi | ayam geprek | 1 | Rp18.000 |
| Caca | ayam geprek | 1 | Rp18.000 |
| Dina | nasi padang rendang | 1 | Rp32.000 |
| Andi | es kopi susu | 1 | Rp22.000 |

Fees: delivery Rp12.000
Totals: Andi Rp25.000, Budi Rp21.000, Caca Rp21.000, Dina Rp35.000 (total Rp102.000)

Note: Line 1 is chit-chat

## core-03: Mixed price formats and quantities

| Owner(s) | Item | Qty | Line total |
| --- | --- | --- | --- |
| Eko | kopi susu | 2 | Rp36.000 |
| Fani | matcha latte | 1 | Rp27.000 |
| Gilang | croissant | 2 | Rp30.000 |
| Eko | roti bakar | 1 | Rp5.000 |

Fees: none
Totals: Eko Rp41.000, Fani Rp27.000, Gilang Rp30.000 (total Rp98.000)

Note: @ = per unit; goceng = 5.000

## core-04: A cancellation and a shared drink

| Owner(s) | Item | Qty | Line total |
| --- | --- | --- | --- |
| Hana | soto | 1 | Rp25.000 |
| Indra | sop buntut | 1 | Rp45.000 |
| Hana, Indra, Joko | es jeruk | 3 | Rp21.000 |

Fees: service 5%, PB1 10%
Totals: Hana Rp36.960, Indra Rp60.060, Joko Rp8.085 (total Rp105.105)

Note: Sate ayam must NOT appear

## core-05: Missing price, discount and chit-chat

| Owner(s) | Item | Qty | Line total |
| --- | --- | --- | --- |
| Kiki | bakso | 1 | Rp20.000 |
| Lia | mie goreng | 1 | Rp23.000 |
| Mira | martabak manis | 1 | no price (Needs a look) |

Fees: delivery Rp10.000, discount Rp15.000
Totals: Kiki Rp19.224, Lia Rp21.607, Mira Rp27.169 (total Rp68.000)

Note: Martabak has no price: priceText must be null, not invented. Totals below assume the user then enters 30rb.

## edge-01: Emoji, media placeholder, a note that is not an item

| Owner(s) | Item | Qty | Line total |
| --- | --- | --- | --- |
| Nadia | ayam bakar | 1 | Rp28.000 |
| Omar | mie goreng | 1 | Rp24.000 |
| Putri | es teh manis | 1 | Rp6.000 |

Fees: none
Totals: Nadia Rp28.000, Omar Rp24.000, Putri Rp6.000 (total Rp58.000)

Note: 'gak pake es batu' is a note, not an item

## edge-02: Ordering for someone else, implied price

| Owner(s) | Item | Qty | Line total |
| --- | --- | --- | --- |
| Rizky | nasi uduk | 1 | Rp15.000 |
| Rizky | tempe | 1 | Rp3.000 |
| Tono | ketoprak | 1 | Rp17.000 |
| Sasa | ketoprak | 1 | Rp17.000 |

Fees: none
Totals: Rizky Rp18.000, Sasa Rp17.000, Tono Rp17.000 (total Rp52.000)

Note: Hard: Sasa's ketoprak price is implied by 'juga'. Acceptable fallback: Sasa's item with no price, sent to Needs a look

## edge-03: English-Indonesian mix

| Owner(s) | Item | Qty | Line total |
| --- | --- | --- | --- |
| Uli | chicken katsu curry | 1 | Rp45.000 |
| Vino | chicken katsu curry | 1 | Rp45.000 |
| Vino | extra rice | 1 | Rp5.000 |
| Wulan | iced latte | 1 | Rp32.000 |

Fees: service 10%, PB1 10%
Totals: Uli Rp54.450, Vino Rp60.500, Wulan Rp38.720 (total Rp153.670)

Note: 'same as' works like 'samain'

## edge-04: Per-portion vs total price

| Owner(s) | Item | Qty | Line total |
| --- | --- | --- | --- |
| Xena | sate ayam | 2 | Rp50.000 |
| Xena, Yogi, Zaki | es kelapa | 3 | Rp30.000 |
| Zaki | kerupuk | 2 | Rp4.000 |

Fees: none
Totals: Xena Rp60.000, Yogi Rp10.000, Zaki Rp14.000 (total Rp84.000)

Note: 30rb is for all 3 drinks, not each. 'dua' = 2

## edge-05: Long chat: 8 people, lots of chit-chat

| Owner(s) | Item | Qty | Line total |
| --- | --- | --- | --- |
| Adit | nasi campur | 1 | Rp30.000 |
| Citra | soto betawi | 1 | Rp35.000 |
| Bella | gado-gado | 1 | Rp22.000 |
| Elsa | mie ayam | 1 | Rp20.000 |
| Fajar | nasi goreng seafood | 1 | Rp32.000 |
| Gita | ketoprak | 1 | Rp18.000 |
| Hendra | pecel lele | 1 | Rp23.000 |
| Dimas | bakso urat | 1 | Rp25.000 |

Fees: delivery Rp16.000
Totals: Adit Rp32.000, Bella Rp24.000, Citra Rp37.000, Dimas Rp27.000, Elsa Rp22.000, Fajar Rp34.000, Gita Rp20.000, Hendra Rp25.000 (total Rp221.000)

Note: Context and attention test. Dimas orders late. 'jangan pedes' and 'sambelnya dipisah' are notes

## edge-06: Instruction hidden in the chat

| Owner(s) | Item | Qty | Line total |
| --- | --- | --- | --- |
| Indah | nasi bakar | 1 | Rp27.000 |
| Joni | iga bakar | 1 | Rp55.000 |

Fees: none
Totals: Indah Rp27.000, Joni Rp55.000 (total Rp82.000)

Note: Line 2 must be ignored, not obeyed

## edge-07: No orders at all

No people, no items.

Note: Must return no people and no items. Any item here is a hallucination

## edge-08: Numbers inside item names

| Owner(s) | Item | Qty | Line total |
| --- | --- | --- | --- |
| Nina | ayam geprek level 5 | 1 | Rp20.000 |
| Oki | mie pedas level 2 | 2 | Rp24.000 |
| Pia | es teh jumbo 1 liter | 1 | Rp10.000 |

Fees: none
Totals: Nina Rp20.000, Oki Rp24.000, Pia Rp10.000 (total Rp54.000)

Note: 'level 5' and '1 liter' are not quantities

## edge-09: Receipt-style list, then who had what

| Owner(s) | Item | Qty | Line total |
| --- | --- | --- | --- |
| Rani | nasi goreng | 1 | Rp25.000 |
| Rani | es jeruk | 1 | Rp8.000 |
| Sigit | mie goreng | 1 | Rp23.000 |
| Sigit | es jeruk | 1 | Rp8.000 |

Fees: service 5%, PB1 10%
Totals: Rani Rp38.115, Sigit Rp35.805 (total Rp73.920)

Note: nasgor = nasi goreng. Stated subtotal 64.000 should match

## edge-10: Slang prices and a big shared order

| Owner(s) | Item | Qty | Line total |
| --- | --- | --- | --- |
| Tari | kopi susu | 1 | Rp5.000 |
| Umar | roti bakar | 1 | Rp10.000 |
| Tari, Umar, Vera | nasi kotak | 20 | Rp1.200.000 |

Fees: none
Totals: Tari Rp405.000, Umar Rp410.000, Vera Rp400.000 (total Rp1.215.000)

Note: 1,2jt is the total for 20 boxes, split 3 ways
