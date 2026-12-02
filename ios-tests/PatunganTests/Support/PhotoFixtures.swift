//
//  PhotoFixtures.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 23/11/26.
//

import Foundation
@testable import PatunganCore

/// Scanner output for tests, laid out the way Vision reports a real screenshot or receipt.
nonisolated enum PhotoFixtures {
    /// Puts each row on its own line, top to bottom, starting in the status bar.
    static func screen(_ rows: [(text: String, minX: Double, maxX: Double)]) -> [RecognizedText] {
        rows.enumerated().map { index, row in
            RecognizedText(text: row.text, minX: row.minX, midY: 0.98 - Double(index) * 0.035,
                           width: row.maxX - row.minX, height: 0.02)
        }
    }

    /// A receipt photo: every row spans the paper, below the top of the photo.
    static func receipt(_ rows: [String]) -> [RecognizedText] {
        rows.enumerated().map { index, row in
            RecognizedText(text: row, minX: 0.06, midY: 0.9 - Double(index) * 0.04, width: 0.88, height: 0.02)
        }
    }

    /// A WhatsApp group screenshot: the status bar, the header, a date, four people (one of them the user) and the input bar.
    /// Tono's bubble quotes Budi's order, which must not count twice.
    static let groupChat = screen([
        ("09.41 85%", 0.06, 0.94),
        ("Makan Siang Kantor", 0.3, 0.7),
        ("Hari ini", 0.42, 0.58),
        ("Budi", 0.05, 0.15),
        ("aku nasi goreng 25rb 12.01", 0.05, 0.55),
        ("es teh 5rb 12.01", 0.05, 0.35),
        ("Sasa", 0.05, 0.14),
        ("samain kayak Budi 12.02", 0.05, 0.5),
        ("aku bakso 20rb 12.03 ✓✓", 0.55, 0.95),
        ("Tono", 0.05, 0.14),
        ("Budi", 0.08, 0.16),
        ("aku nasi goreng 25rb", 0.08, 0.5),
        ("aku sate 30rb 12.04", 0.05, 0.4),
        ("Ketik pesan", 0.15, 0.4),
    ])

    /// The same group scrolled down: it starts with three messages the first screenshot already has.
    static let groupChatScrolled = screen([
        ("09.42 85%", 0.06, 0.94),
        ("Makan Siang Kantor", 0.3, 0.7),
        ("Sasa", 0.05, 0.14),
        ("samain kayak Budi 12.02", 0.05, 0.5),
        ("aku bakso 20rb 12.03 ✓✓", 0.55, 0.95),
        ("Tono", 0.05, 0.14),
        ("aku sate 30rb 12.04", 0.05, 0.4),
        ("aku es teh 5rb 12.05", 0.05, 0.4),
        ("+62 812-3456-7890 ~Rina", 0.05, 0.6),
        ("aku mie ayam 18rb 12.06", 0.05, 0.45),
        ("Ketik pesan", 0.15, 0.4),
    ])

    /// Kevin's one-to-one WhatsApp chat with Mami (29 Nov), with the positions read off the real screenshot.
    /// It has no names in the bubbles, read ticks read as "J/" and "MI", and a time read as "2002".
    /// It also has call bubbles, a time on its own line, and wallpaper doodles read as "ABC" and "24" left of Mami's bubbles.
    static let oneToOneChat = screen([
        ("20.03", 0.13, 0.25),
        ("Mami", 0.28, 0.37),
        ("Voice call", 0.67, 0.83),
        ("7 sec 20.13", 0.67, 0.93),
        ("Voice call", 0.66, 0.82),
        ("No answer 20.55", 0.66, 0.93),
        ("Today", 0.46, 0.54),
        ("Mi, ku pesen gofood yaa 20.00 J/", 0.35, 0.93),
        ("Ku pesen ayam geprek 25rb 20.00 J/", 0.29, 0.93),
        ("Oke, mami pesen nasgor seafood 32rb", 0.066, 0.75),
        ("yaa 20.00", 0.066, 0.76),
        ("Es teh 2 buat kita berdua 16k 20.00 J/", 0.27, 0.93),
        ("Mami tambah kerupuk goceng deh", 0.066, 0.68),
        ("20.01", 0.6, 0.68),
        ("Aku martabak manis jugaa yaa 20.02 J/", 0.25, 0.93),
        ("Eh ga jdi kerupuk deh, wkwk 20.02", 0.066, 0.67),
        ("Ongkir ceban, ada diskon 15rb 2002MI", 0.25, 0.93),
        ("Total 98rb yaa mi 20.02 J/", 0.48, 0.93),
        ("Oke makasih yaa 20.03", 0.066, 0.47),
    ]) + [
        RecognizedText(text: "ABC", minX: 0.01, midY: 0.98 - 9 * 0.035, width: 0.03, height: 0.02),
        RecognizedText(text: "24", minX: 0.02, midY: 0.98 - 12 * 0.035, width: 0.02, height: 0.02),
    ]

    static let oneToOneChatLines = [
        "Aku: Mi, ku pesen gofood yaa", "Aku: Ku pesen ayam geprek 25rb",
        "Mami: Oke, mami pesen nasgor seafood 32rb yaa", "Aku: Es teh 2 buat kita berdua 16k",
        "Mami: Mami tambah kerupuk goceng deh", "Aku: Aku martabak manis jugaa yaa",
        "Mami: Eh ga jdi kerupuk deh, wkwk", "Aku: Ongkir ceban, ada diskon 15rb", "Aku: Total 98rb yaa mi",
        "Mami: Oke makasih yaa",
    ]

    /// Places text by its pixel row on a 2576-pixel-tall iPhone screenshot, as in Kevin's real group screenshot (29 Nov).
    private static func at(_ text: String, _ minX: Double, _ maxX: Double, y: Double) -> RecognizedText {
        RecognizedText(text: text, minX: minX, midY: 1 - y / 2576, width: maxX - minX, height: 0.02)
    }

    /// A WhatsApp group laid out like Kevin's real group screenshot, with invented people and orders.
    /// It has the group's name and member list in the header, and a bubble cut off at the top.
    /// Unsaved contacts show "~ Name" with the phone number on the same row, and letter avatars ("A", "G") sit left of the bubbles.
    /// The last two bubbles are forwarded from the same sender, with no name, and one starts with a capitalised "Fyi".
    static let groupChatWithContacts = [
        at("20.16", 0.135, 0.24, y: 80),
        at("Arisan Kuliner", 0.283, 0.715, y: 205),
        at("Budi, Citra, Dimas, Eka,...", 0.283, 0.81, y: 248),
        at("kalau bisa pesannya sebelum jam", 0.131, 0.82, y: 360),
        at("dua belas ya biar ga telat", 0.131, 0.7, y: 420),
        at("01.00", 0.757, 0.833, y: 603),
        at("~ Fajar", 0.131, 0.21, y: 720),
        at("+62 812-1111-2222", 0.485, 0.763, y: 720),
        at("aku nasi padang rendang", 0.131, 0.76, y: 780),
        at("28rb", 0.131, 0.2, y: 840),
        at("09.18", 0.69, 0.763, y: 840),
        at("A", 0.03, 0.07, y: 862),
        at("~ Gita Ayu", 0.131, 0.29, y: 983),
        at("+62 811-3333-444", 0.56, 0.817, y: 983),
        at("aku ayam bakar 25rb 🙏", 0.131, 0.6, y: 1043),
        at("09.30", 0.74, 0.817, y: 1103),
        at("G", 0.03, 0.07, y: 1100),
        at("aku sate ayam 30rb yaa 🙏", 0.372, 0.93, y: 1222),
        at("09.30", 0.815, 0.89, y: 1283),
        at("J/", 0.9, 0.934, y: 1283),
        at("~ Hana Putri I", 0.131, 0.41, y: 1400),
        at("+62 822-7777-8888", 0.523, 0.802, y: 1400),
        at("Ada yang mau ikut pesen ayam geprek?", 0.131, 0.804, y: 1460),
        at("10.49", 0.727, 0.803, y: 1520),
        at("~ Indra", 0.131, 0.26, y: 1637),
        at("+62 819-5555-6666", 0.456, 0.735, y: 1637),
        at("@all aku ikut ya, ayam geprek", 0.131, 0.73, y: 1698),
        at("level 3 20rb", 0.131, 0.45, y: 1760),
        at("11.49", 0.66, 0.735, y: 1760),
        at("Forwarded", 0.175, 0.325, y: 1868),
        at("Fyi", 0.131, 0.18, y: 1918),
        at("ongkir ceban dibagi rata ya", 0.131, 0.62, y: 1980),
        at("16.00", 0.72, 0.79, y: 2040),
        at("Forwarded", 0.175, 0.325, y: 2148),
        at("diskon promo 15rb dari voucher", 0.131, 0.65, y: 2200),
        at("16.00", 0.69, 0.77, y: 2200),
        at("42", 0.01, 0.04, y: 2300),
    ]

    static let groupChatWithContactsLines = [
        "kalau bisa pesannya sebelum jam dua belas ya biar ga telat",
        "Fajar: aku nasi padang rendang 28rb",
        "Gita Ayu: aku ayam bakar 25rb 🙏",
        "Aku: aku sate ayam 30rb yaa 🙏",
        "Hana Putri I: Ada yang mau ikut pesen ayam geprek?",
        "Indra: @all aku ikut ya, ayam geprek level 3 20rb",
        "Indra: Fyi ongkir ceban dibagi rata ya",
        "Indra: diskon promo 15rb dari voucher",
    ]

    static let groupChatLines = [
        "Budi: aku nasi goreng 25rb", "Budi: es teh 5rb", "Sasa: samain kayak Budi", "Aku: aku bakso 20rb",
        "Tono: aku sate 30rb",
    ]
}
