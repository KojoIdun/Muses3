//
//  Routing.swift
//  Muses3
//
//  Created by Kojo  on 3/1/26.
//
//
//  Routing.swift
//  Muses
//
//  Defines navigation contract for the app.
//
//  Router must:
//  - Expose navigation path
//  - Allow mutation
//  - Support root reset
//

import Foundation
import Combine

/// Routing protocol abstraction.
///
/// Must be class-bound because:
/// - Router is ObservableObject
/// - Navigation state is reference-based
public protocol Routing: AnyObject {
    
    /// Current root route.
    var root: AppRoute { get }

    /// Navigation stack path.
    ///
    /// Must be get/set so:
    /// - SwiftUI NavigationStack can bind to it.
    /// - AppRootView can mutate it via Binding.
    var path: [AppRoute] { get set }
    
    /// Replace entire stack with root route.
    func setRoot(_ route: AppRoute)
    
    /// Push new route onto stack.
    func push(_ route: AppRoute)
    
    /// Pop last route.
    func pop()
    
      /// Clear entire navigation stack.
      ///
      /// Distinct from setRoot.
      /// Used for:
      /// - Hard resets
      /// - Fatal auth invalidation
      /// - Deep logout flows
      func reset()
}
