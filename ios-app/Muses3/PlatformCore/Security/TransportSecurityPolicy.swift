//
//  TransportSecurityPolicy.swift
//  Muses3
//
//  Created by Kojo  on 3/8/26.
//
import Foundation

enum TransportSecurityPolicy {

    static func validatedBaseURL(
        _ url: URL,
        buildEnvironment: BuildEnvironment = .current
    ) -> URL {
        guard let scheme = url.scheme?.lowercased() else {
            preconditionFailure("API base URL must include a URL scheme.")
        }

        if scheme == "https" {
            return url
        }

        guard scheme == "http" else {
            preconditionFailure("Unsupported API base URL scheme: \(scheme)")
        }

        let host = url.host?.lowercased() ?? ""
        let isLocalhost = host == "127.0.0.1" || host == "localhost"

        if buildEnvironment.permitsInsecureLocalNetworking, isLocalhost {
            return url
        }

        preconditionFailure("Non-HTTPS API base URLs are only allowed for localhost debug builds.")
    }
}
