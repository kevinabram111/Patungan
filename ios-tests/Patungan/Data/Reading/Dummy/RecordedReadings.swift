//
//  RecordedReadings.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import Foundation

/// What Sahabat-AI 9B actually returned for every line of the 15 sample chats (prompt v3, 21 Nov 2026).
/// MockChatReader replays these, so the dummy data behaves like the real backend, mistakes included.
/// Lines are matched by sender and text, so a line keeps its reading wherever it appears in a chat.
nonisolated enum RecordedReadings {
    static func reading(for line: ChatLine) -> LineReading? {
        guard var reading = byLine[key(for: line)] else { return nil }
        reading.line = line.number
        return reading
    }

    static func key(for line: ChatLine) -> String {
        "\(line.sender ?? "")|\(line.text)"
    }

    private static let byLine: [String: LineReading] = [
        "Andi|nasi goreng 25rb": LineReading(line: 0, items: [ItemReading(name: "nasi goreng", quantity: 1, priceText: "25rb", priceIsForAllUnits: true, forNames: ["Andi"])], cancels: [], sameAs: nil),
        "Budi|es teh 2x 8rb": LineReading(line: 0, items: [ItemReading(name: "es teh", quantity: 2, priceText: "8rb", priceIsForAllUnits: true, forNames: ["Budi"])], cancels: [], sameAs: nil),
        "Caca|mie ayam 22rb": LineReading(line: 0, items: [ItemReading(name: "mie ayam", quantity: 1, priceText: "22rb", priceIsForAllUnits: true, forNames: ["Caca"])], cancels: [], sameAs: nil),
        "Bareng|pizza 90rb": LineReading(line: 0, items: [ItemReading(name: "pizza", quantity: 1, priceText: "90rb", priceIsForAllUnits: true, forNames: [])], cancels: [], sameAs: nil),
        "|Service 5%, PB1 10%": LineReading(line: 0, items: [], cancels: [], sameAs: nil),
        "Andi|guys makan siang mau pesen apa": LineReading(line: 0, items: [], cancels: [], sameAs: nil),
        "Budi|aku ayam geprek 18rb": LineReading(line: 0, items: [ItemReading(name: "ayam geprek", quantity: 1, priceText: "18rb", priceIsForAllUnits: true, forNames: ["Budi"])], cancels: [], sameAs: nil),
        "Caca|samain kayak Budi": LineReading(line: 0, items: [], cancels: [], sameAs: "Budi"),
        "Dina|gue nasi padang rendang 32k": LineReading(line: 0, items: [ItemReading(name: "nasi padang rendang", quantity: 1, priceText: "32k", priceIsForAllUnits: true, forNames: ["Dina"])], cancels: [], sameAs: nil),
        "Andi|aku es kopi susu 22rb aja": LineReading(line: 0, items: [ItemReading(name: "es kopi susu", quantity: 1, priceText: "22rb", priceIsForAllUnits: true, forNames: ["Andi"])], cancels: [], sameAs: nil),
        "Budi|ongkir 12rb dibagi rata ya": LineReading(line: 0, items: [], cancels: [], sameAs: nil),
        "Eko|kopi susu x2 @18.000": LineReading(line: 0, items: [ItemReading(name: "kopi susu", quantity: 2, priceText: "18.000", priceIsForAllUnits: false, forNames: ["Eko"])], cancels: [], sameAs: nil),
        "Fani|Rp 27.000 matcha latte": LineReading(line: 0, items: [ItemReading(name: "matcha latte", quantity: 1, priceText: "27.000", priceIsForAllUnits: false, forNames: ["Fani"])], cancels: [], sameAs: nil),
        "Gilang|2x croissant 15k": LineReading(line: 0, items: [ItemReading(name: "croissant", quantity: 2, priceText: "15k", priceIsForAllUnits: false, forNames: ["Gilang"])], cancels: [], sameAs: nil),
        "Eko|roti bakar goceng": LineReading(line: 0, items: [ItemReading(name: "roti bakar", quantity: 1, priceText: "goceng", priceIsForAllUnits: false, forNames: ["Eko"])], cancels: [], sameAs: nil),
        "Hana|aku sate ayam 30rb": LineReading(line: 0, items: [ItemReading(name: "sate ayam", quantity: 1, priceText: "30rb", priceIsForAllUnits: true, forNames: ["Hana"])], cancels: [], sameAs: nil),
        "Indra|aku sop buntut 45rb": LineReading(line: 0, items: [ItemReading(name: "sop buntut", quantity: 1, priceText: "45rb", priceIsForAllUnits: true, forNames: ["Indra"])], cancels: [], sameAs: nil),
        "Hana|eh ga jadi sate, ganti soto 25rb": LineReading(line: 0, items: [ItemReading(name: "soto", quantity: 1, priceText: "25rb", priceIsForAllUnits: true, forNames: ["Hana"])], cancels: ["sate ayam"], sameAs: nil),
        "Joko|es jeruk 3 buat kita bertiga @7rb": LineReading(line: 0, items: [ItemReading(name: "es jeruk", quantity: 3, priceText: "7rb", priceIsForAllUnits: false, forNames: ["Joko"])], cancels: [], sameAs: nil),
        "Indra|total nanti tambah service 5% sama pajak 10% ya": LineReading(line: 0, items: [], cancels: [], sameAs: nil),
        "Kiki|pesen online ya, aku bakso 20rb": LineReading(line: 0, items: [ItemReading(name: "bakso", quantity: 1, priceText: "20rb", priceIsForAllUnits: true, forNames: ["Kiki"])], cancels: [], sameAs: nil),
        "Lia|mie goreng 23rb": LineReading(line: 0, items: [ItemReading(name: "mie goreng", quantity: 1, priceText: "23rb", priceIsForAllUnits: true, forNames: ["Lia"])], cancels: [], sameAs: nil),
        "Mira|aku martabak manis": LineReading(line: 0, items: [ItemReading(name: "martabak manis", quantity: 1, priceText: nil, priceIsForAllUnits: false, forNames: ["Mira"])], cancels: [], sameAs: nil),
        "Kiki|diskon 15rb, ongkir 10rb": LineReading(line: 0, items: [], cancels: [], sameAs: nil),
        "Lia|wkwk oke gas": LineReading(line: 0, items: [], cancels: [], sameAs: nil),
        "Nadia|aku ayam bakar 28rb 🔥": LineReading(line: 0, items: [ItemReading(name: "ayam bakar", quantity: 1, priceText: "28rb", priceIsForAllUnits: true, forNames: ["Nadia"])], cancels: [], sameAs: nil),
        "Omar|mie goreng 24rb plis": LineReading(line: 0, items: [ItemReading(name: "mie goreng", quantity: 1, priceText: "24rb", priceIsForAllUnits: true, forNames: ["Omar"])], cancels: [], sameAs: nil),
        "Putri|es teh manis 6rb, gak pake es batu ya": LineReading(line: 0, items: [ItemReading(name: "es teh manis", quantity: 1, priceText: "6rb", priceIsForAllUnits: true, forNames: ["Putri"])], cancels: [], sameAs: nil),
        "Rizky|gue nasi uduk 15rb": LineReading(line: 0, items: [ItemReading(name: "nasi uduk", quantity: 1, priceText: "15rb", priceIsForAllUnits: true, forNames: [])], cancels: [], sameAs: nil),
        "Sasa|aku nitip ke Tono ya": LineReading(line: 0, items: [], cancels: [], sameAs: nil),
        "Rizky|tambah tempe 3rb buat gue": LineReading(line: 0, items: [ItemReading(name: "tempe", quantity: 1, priceText: "3rb", priceIsForAllUnits: true, forNames: [])], cancels: [], sameAs: nil),
        "Tono|aku ketoprak 17rb, Sasa juga ketoprak": LineReading(line: 0, items: [ItemReading(name: "ketoprak", quantity: 1, priceText: "17rb", priceIsForAllUnits: true, forNames: ["Tono", "Sasa"])], cancels: [], sameAs: nil),
        "Uli|guys I'll get the chicken katsu curry 45k": LineReading(line: 0, items: [ItemReading(name: "chicken katsu curry", quantity: 1, priceText: "45k", priceIsForAllUnits: true, forNames: ["Uli"])], cancels: [], sameAs: nil),
        "Vino|same as Uli but extra rice +5k": LineReading(line: 0, items: [ItemReading(name: "extra rice", quantity: 1, priceText: "+5k", priceIsForAllUnits: true, forNames: ["Vino"])], cancels: [], sameAs: "Uli"),
        "Wulan|literally cuma mau iced latte 32k": LineReading(line: 0, items: [ItemReading(name: "iced latte", quantity: 1, priceText: "32k", priceIsForAllUnits: true, forNames: ["Wulan"])], cancels: [], sameAs: nil),
        "Uli|btw service 10% & tax 10%": LineReading(line: 0, items: [], cancels: [], sameAs: nil),
        "Xena|sate ayam 2 porsi, 25rb seporsi": LineReading(line: 0, items: [ItemReading(name: "sate ayam", quantity: 2, priceText: "25rb", priceIsForAllUnits: false, forNames: ["Xena"])], cancels: [], sameAs: nil),
        "Yogi|es kelapa 3 = 30rb total buat Xena, Yogi, Zaki": LineReading(line: 0, items: [ItemReading(name: "es kelapa", quantity: 3, priceText: "30rb", priceIsForAllUnits: true, forNames: ["Xena", "Yogi", "Zaki"])], cancels: [], sameAs: nil),
        "Zaki|kerupuk dua, @2rb": LineReading(line: 0, items: [ItemReading(name: "kerupuk", quantity: 2, priceText: "2rb", priceIsForAllUnits: false, forNames: ["Zaki"])], cancels: [], sameAs: nil),
        "Adit|iya, aku nasi campur 30rb": LineReading(line: 0, items: [ItemReading(name: "nasi campur", quantity: 1, priceText: "30rb", priceIsForAllUnits: true, forNames: ["Adit"])], cancels: [], sameAs: nil),
        "Citra|soto betawi 35rb": LineReading(line: 0, items: [ItemReading(name: "soto betawi", quantity: 1, priceText: "35rb", priceIsForAllUnits: true, forNames: ["Citra"])], cancels: [], sameAs: nil),
        "Bella|gado-gado 22rb ya": LineReading(line: 0, items: [ItemReading(name: "gado-gado", quantity: 1, priceText: "22rb", priceIsForAllUnits: true, forNames: ["Bella"])], cancels: [], sameAs: nil),
        "Elsa|mie ayam 20rb": LineReading(line: 0, items: [ItemReading(name: "mie ayam", quantity: 1, priceText: "20rb", priceIsForAllUnits: true, forNames: ["Elsa"])], cancels: [], sameAs: nil),
        "Fajar|nasi goreng seafood 32rb": LineReading(line: 0, items: [ItemReading(name: "nasi goreng seafood", quantity: 1, priceText: "32rb", priceIsForAllUnits: true, forNames: ["Fajar"])], cancels: [], sameAs: nil),
        "Gita|aku ketoprak 18rb, jangan pedes": LineReading(line: 0, items: [ItemReading(name: "ketoprak", quantity: 1, priceText: "18rb", priceIsForAllUnits: true, forNames: ["Gita"])], cancels: [], sameAs: nil),
        "Hendra|pecel lele 23rb": LineReading(line: 0, items: [ItemReading(name: "pecel lele", quantity: 1, priceText: "23rb", priceIsForAllUnits: true, forNames: ["Hendra"])], cancels: [], sameAs: nil),
        "Dimas|udah selesai meeting, aku bakso urat 25rb": LineReading(line: 0, items: [ItemReading(name: "bakso urat", quantity: 1, priceText: "25rb", priceIsForAllUnits: true, forNames: ["Dimas"])], cancels: [], sameAs: nil),
        "Adit|ongkir 16rb dibagi rata": LineReading(line: 0, items: [], cancels: [], sameAs: nil),
        "Gita|siap": LineReading(line: 0, items: [], cancels: [], sameAs: nil),
        "Indah|aku nasi bakar 27rb": LineReading(line: 0, items: [ItemReading(name: "nasi bakar", quantity: 1, priceText: "27rb", priceIsForAllUnits: true, forNames: ["Indah"])], cancels: [], sameAs: nil),
        "Joni|oke serius, aku iga bakar 55rb": LineReading(line: 0, items: [ItemReading(name: "iga bakar", quantity: 1, priceText: "55rb", priceIsForAllUnits: true, forNames: ["Joni"])], cancels: [], sameAs: nil),
        "Nina|ayam geprek level 5 20rb": LineReading(line: 0, items: [ItemReading(name: "ayam geprek", quantity: 1, priceText: "20rb", priceIsForAllUnits: true, forNames: ["Nina"])], cancels: [], sameAs: nil),
        "Oki|mie pedas level 2 12rb 2x": LineReading(line: 0, items: [ItemReading(name: "mie pedas", quantity: 2, priceText: "12rb", priceIsForAllUnits: true, forNames: ["Oki"])], cancels: [], sameAs: nil),
        "Pia|es teh jumbo 1 liter 10rb": LineReading(line: 0, items: [ItemReading(name: "es teh jumbo", quantity: 1, priceText: "10rb", priceIsForAllUnits: true, forNames: ["Pia"])], cancels: [], sameAs: nil),
        "|- Nasi goreng 25.000": LineReading(line: 0, items: [ItemReading(name: "Nasi goreng", quantity: 1, priceText: "25.000", priceIsForAllUnits: true, forNames: [])], cancels: [], sameAs: nil),
        "|- Mie goreng 23.000": LineReading(line: 0, items: [ItemReading(name: "Mie goreng", quantity: 1, priceText: "23.000", priceIsForAllUnits: true, forNames: [])], cancels: [], sameAs: nil),
        "|- Es jeruk 2 x 8.000": LineReading(line: 0, items: [ItemReading(name: "Es jeruk", quantity: 2, priceText: "8.000", priceIsForAllUnits: false, forNames: [])], cancels: [], sameAs: nil),
        "|Subtotal 64.000": LineReading(line: 0, items: [], cancels: [], sameAs: nil),
        "|Service 5% / PB1 10%": LineReading(line: 0, items: [], cancels: [], sameAs: nil),
        "Rani|nasgor sama 1 es jeruk": LineReading(line: 0, items: [ItemReading(name: "Nasi goreng", quantity: 1, priceText: nil, priceIsForAllUnits: true, forNames: ["Rani"]), ItemReading(name: "Es jeruk", quantity: 1, priceText: nil, priceIsForAllUnits: true, forNames: ["Rani"])], cancels: [], sameAs: nil),
        "Sigit|mie goreng + es jeruk": LineReading(line: 0, items: [ItemReading(name: "Mie goreng", quantity: 1, priceText: nil, priceIsForAllUnits: true, forNames: ["Sigit"]), ItemReading(name: "Es jeruk", quantity: 1, priceText: nil, priceIsForAllUnits: true, forNames: ["Sigit"])], cancels: [], sameAs: nil),
        "Tari|kopi susu goceng": LineReading(line: 0, items: [ItemReading(name: "kopi susu", quantity: 1, priceText: "goceng", priceIsForAllUnits: false, forNames: ["Tari"])], cancels: [], sameAs: nil),
        "Umar|roti bakar ceban": LineReading(line: 0, items: [ItemReading(name: "roti bakar", quantity: 1, priceText: "ceban", priceIsForAllUnits: false, forNames: ["Umar"])], cancels: [], sameAs: nil),
        "Vera|nasi kotak 20 porsi 1,2jt buat arisan, dibagi bertiga sama Tari dan Umar": LineReading(line: 0, items: [ItemReading(name: "nasi kotak", quantity: 20, priceText: "1,2jt", priceIsForAllUnits: true, forNames: ["Tari", "Umar"])], cancels: [], sameAs: nil),
    ]
}
