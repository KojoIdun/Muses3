//
//  APIClientError.swift
//  Muses3
//
//  Created by Kojo  on 3/8/26.
//
// Typed error surface for the networking boundary.
//

import Foundation

/// Errors that can occur while performing API requests.
///
/// These errors represent the boundary between
/// networking infrastructure and the rest of the app.
///
/// Interactors and presenters should handle these
/// instead of raw URLSession or decoding errors.
enum APIClientError: Error {

    /// Input validation failed before the request was sent.
    case invalidInput(reason: String)

    /// HTTP transport failure (network offline, DNS failure, etc).
    case transport(reason: String)

    /// Server returned a non-success HTTP response.
    case server(statusCode: Int, reason: String)

    /// Authorization token was missing or invalid.
    case unauthorized(reason: String)

    /// JSON decoding failed due to contract mismatch.
    case decoding(reason: String)
}
