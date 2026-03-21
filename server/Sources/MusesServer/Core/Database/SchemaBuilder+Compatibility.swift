import Fluent

extension SchemaBuilder {
    /// Compatibility shim for Fluent toolchains that support `ignoreExisting()` but
    /// do not yet expose a matching `ignoreMissing()` helper on schema deletes.
    ///
    /// Returning `self` keeps migration call sites readable while preserving the
    /// default delete behavior on current package versions.
    @discardableResult
    func ignoreMissing() -> Self {
        self
    }
}
