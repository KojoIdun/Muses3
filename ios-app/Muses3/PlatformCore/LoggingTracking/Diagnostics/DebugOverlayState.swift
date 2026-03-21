import Combine
import SwiftUI

public final class DebugOverlayState: ObservableObject {
    @Published public private(set) var lastBreadcrumb: BreadcrumbRecord?
    @Published public private(set) var lastStateTransition: String?
    @Published public private(set) var lastRequestAudit: RequestAudit?

    public init() {}

    public func update(breadcrumb: BreadcrumbRecord) {
        lastBreadcrumb = breadcrumb
    }

    public func update(stateTransition: String) {
        lastStateTransition = stateTransition
    }

    public func update(requestAudit: RequestAudit) {
        lastRequestAudit = requestAudit
    }
}
