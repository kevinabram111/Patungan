//
//  PhotoTextScanner.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 23/11/26.
//

import Foundation
import ImageIO
import Vision

/// The seam between the ViewModel and whatever reads text off a photo, so tests can use a fake.
nonisolated protocol PhotoTextScanning: Sendable {
    /// Returns every piece of text with its position. Throws `PhotoScanError` when the photo can't be read.
    func scan(_ imageData: Data) async throws -> [RecognizedText]
}

nonisolated enum PhotoScanError: Error, Hashable, Sendable {
    /// The data isn't an image this device can open.
    case notAnImage
    /// Vision found no text in the photo.
    case noText
}

/// Reads a chat screenshot or a receipt photo on the device with Vision's text recognition, so the photo never leaves the phone.
nonisolated struct VisionTextScanner: PhotoTextScanning {
    func scan(_ imageData: Data) async throws -> [RecognizedText] {
        // Text recognition takes a second or two, so it runs off the main actor.
        let texts = try await Task.detached(priority: .userInitiated) {
            try Self.recognize(imageData)
        }.value
        guard !texts.isEmpty else { throw PhotoScanError.noText }
        return texts
    }

    private static func recognize(_ imageData: Data) throws -> [RecognizedText] {
        guard let source = CGImageSourceCreateWithData(imageData as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            throw PhotoScanError.notAnImage
        }
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        let rawOrientation = properties?[kCGImagePropertyOrientation] as? UInt32 ?? 1
        let orientation = CGImagePropertyOrientation(rawValue: rawOrientation) ?? .up

        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        // Language correction turns receipt shorthand ("NSI GRG SPC") and chat slang ("nasgor") into English words, so it stays off.
        request.usesLanguageCorrection = false
        let supported = (try? request.supportedRecognitionLanguages()) ?? []
        let preferred = ["id-ID", "en-US"].filter { supported.contains($0) }
        if !preferred.isEmpty {
            request.recognitionLanguages = preferred
        }

        let handler = VNImageRequestHandler(cgImage: image, orientation: orientation)
        try handler.perform([request])
        return (request.results ?? []).compactMap { observation in
            guard let candidate = observation.topCandidates(1).first else { return nil }
            let box = observation.boundingBox
            return RecognizedText(text: candidate.string, minX: Double(box.minX), midY: Double(box.midY),
                                  width: Double(box.width), height: Double(box.height))
        }
    }
}
