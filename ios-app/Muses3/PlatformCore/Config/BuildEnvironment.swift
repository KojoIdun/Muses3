//
//  BuildEnvironment.swift
//  Muses3
//
//  Created by Kojo  on 3/8/26.
//
import Foundation

enum BuildEnvironment {
    case debug
    case release

    static var current: BuildEnvironment {
        #if DEBUG
        return .debug
        #else
        return .release
        #endif
    }

    var permitsInsecureLocalNetworking: Bool {
        switch self {
        case .debug:
            return true
        case .release:
            return false
        }
    }
}
