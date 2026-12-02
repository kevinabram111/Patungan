//
//  ContractTests.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 21/11/26.
//

import Foundation
import Testing
@testable import PatunganCore

/// The JSON in Fixtures/Contract is copied from patungan-backend/contract (run sync-contract.sh after changing it).
/// The backend's test_contract.py checks the same files, so if both suites pass, both sides agree.
@Suite("Backend contract")
struct ContractTests {
    /// PatunganTests/Fixtures/Contract, found from this file's own path (PatunganTests/Data/ContractTests.swift).
    static let folder = URL(filePath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .appending(path: "Fixtures/Contract")

    func load(_ name: String) throws -> Data {
        try Data(contentsOf: Self.folder.appending(path: name))
    }

    func jsonObject(_ data: Data) throws -> NSDictionary {
        try #require(try JSONSerialization.jsonObject(with: data) as? NSDictionary)
    }

    @Test func theAppSendsExactlyTheExampleRequest() throws {
        let lines = [
            ChatLine(number: 1, sender: "Hana", text: "aku sate ayam 30rb"),
            ChatLine(number: 2, sender: "Indra", text: "aku sop buntut 45rb"),
            ChatLine(number: 3, sender: "Hana", text: "eh ga jadi sate, ganti soto 25rb"),
            ChatLine(number: 4, sender: "Joko", text: "es jeruk 3 buat kita bertiga @7rb"),
            ChatLine(number: 5, sender: "Indra", text: "total nanti tambah service 5% sama pajak 10% ya"),
        ]
        let encoded = try JSONEncoder().encode(ReadingRequestDTO(requestId: "6F1C2A9E-core-04", chatLines: lines))
        #expect(try jsonObject(encoded) == jsonObject(load("reading_request.json")))
    }

    @Test func theExampleResponseDecodesIntoAReading() throws {
        let response = try JSONDecoder().decode(ReadingResponseDTO.self, from: load("reading_response.json"))
        let request = try JSONDecoder().decode(ReadingRequestDTO.self, from: load("reading_request.json"))
        let chatLines = request.lines.map { ChatLine(number: $0.number, sender: $0.sender, text: $0.text) }

        let reading = response.reading(for: chatLines)

        #expect(reading.lines.count == 5)
        #expect(reading.lines[2].cancels == ["sate"])
        #expect(reading.lines[3].items.first?.quantity == 3)
        #expect(reading.lines[3].items.first?.priceText == "@7rb")
        #expect(reading.lines[4] == .empty(line: 5))
    }

    @Test func theErrorExampleDecodes() throws {
        let envelope = try JSONDecoder().decode(ErrorEnvelopeDTO.self, from: load("error_model_unavailable.json"))
        #expect(ServerErrorCode(rawValue: envelope.error.code) == .modelUnavailable)
        #expect(envelope.error.retryable)
    }

    @Test func theHealthExampleMatchesThisAppsSchemaVersion() throws {
        let health = try JSONDecoder().decode(HealthDTO.self, from: load("health_ok.json"))
        #expect(health.schemaVersion == BackendConfig.localhost.schemaVersion)
        #expect(health.modelReady)
    }
}
