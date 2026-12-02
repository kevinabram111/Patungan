//
//  APIClient.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 21/11/26.
//

import Foundation

/// The only type that talks to URLSession: builds the request, sends it, and turns every failure into an APIError.
/// Cancelling the calling task cancels the request and throws CancellationError.
nonisolated struct APIClient: Sendable {
    let config: BackendConfig
    let session: URLSession

    init(config: BackendConfig, session: URLSession = .shared) {
        self.config = config
        self.session = session
    }

    func send<Response>(_ endpoint: Endpoint<Response>) async throws -> Response {
        // timeoutInterval is the longest wait for the next bytes.
        // The backend sends nothing until the reading is done, so for these endpoints it limits the whole request.
        var request = URLRequest(url: config.baseURL.appending(path: endpoint.path), timeoutInterval: endpoint.timeout)
        request.httpMethod = endpoint.method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body = endpoint.body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        if let token = config.apiToken {
            request.setValue(token, forHTTPHeaderField: "X-API-Token")
        }

        let result: (Data, URLResponse)
        do {
            result = try await session.data(for: request)
        } catch let error as URLError {
            if error.code == .cancelled || Task.isCancelled { throw CancellationError() }
            throw APIError.transport(TransportFailure(error))
        }
        let (data, response) = result

        guard let http = response as? HTTPURLResponse else { throw APIError.unexpectedStatus(0) }
        guard (200..<300).contains(http.statusCode) else {
            if let envelope = try? JSONDecoder().decode(ErrorEnvelopeDTO.self, from: data) {
                throw APIError.server(
                    status: http.statusCode,
                    code: ServerErrorCode(rawValue: envelope.error.code),
                    message: envelope.error.message,
                    retryable: envelope.error.retryable
                )
            }
            throw APIError.unexpectedStatus(http.statusCode)
        }
        do {
            return try JSONDecoder().decode(Response.self, from: data)
        } catch {
            throw APIError.decoding(String(describing: error))
        }
    }
}
