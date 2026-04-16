import Foundation

// BaseInteracting defines the minimal contract for VIPER interactors.
public protocol BaseInteracting: AnyObject {}

// BaseInteractor provides shared lifecycle utilities.
// Concrete interactors inherit from this to avoid boilerplate.
open class BaseInteractor: BaseInteracting {
    public init() {}
}
