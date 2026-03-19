//
//  NetworkEnvironment.swift
//  Muses3
//
//  Created by Kojo  on 3/10/26.
//
import Foundation

enum NetworkEnvironment {

    private static let configuredBaseURLKey = "MUSES_API_BASE_URL"

    static func resolveBaseURL() -> URL {
        let configuredValue = ProcessInfo.processInfo.environment[configuredBaseURLKey]?
            .trimmingCharacters(in: .whitespacesAndNewlines)

        if
            let configuredValue,
            configuredValue.isEmpty == false,
            let configuredURL = URL(string: configuredValue)
        {
            return configuredURL
        }

        return URL(string: "http://127.0.0.1:8080")!
    }
}
