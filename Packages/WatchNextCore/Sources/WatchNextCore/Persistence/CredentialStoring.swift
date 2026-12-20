public protocol CredentialStoring: Sendable {
    func value(for key: CredentialKey) async throws -> String?
    func set(_ value: String?, for key: CredentialKey) async throws
    /// Stores `candidate` only when `key` holds nothing yet, and returns what
    /// `key` holds afterwards.
    func value(for key: CredentialKey, orStoring candidate: String) async throws -> String
}
