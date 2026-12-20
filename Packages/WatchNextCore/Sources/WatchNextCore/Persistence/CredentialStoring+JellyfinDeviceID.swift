import Foundation

extension CredentialStoring {
    /// Identifier this installation presents to Jellyfin. Jellyfin signs out
    /// the previous session of a device identifier on every new sign-in, so
    /// two installations must never share one.
    func jellyfinDeviceID() async throws -> String {
        try await value(for: .jellyfinDeviceID, orStoring: UUID().uuidString)
    }
}
