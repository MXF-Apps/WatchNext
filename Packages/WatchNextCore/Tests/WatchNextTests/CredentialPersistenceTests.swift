import Foundation
import Testing
@testable import WatchNextCore

@Suite("Credential persistence facade")
struct CredentialPersistenceTests {
    @Test("Credentials support create, read, update, and delete")
    func credentialCRUD() async throws {
        let store = KeychainCredentialStore(vault: InMemorySecretVault())

        try await store.set("first", for: .sonarrAPIKey)
        let created = try await store.value(for: .sonarrAPIKey)
        #expect(created == "first")

        try await store.set("updated", for: .sonarrAPIKey)
        let updated = try await store.value(for: .sonarrAPIKey)
        #expect(updated == "updated")

        try await store.set(nil, for: .sonarrAPIKey)
        let deleted = try await store.value(for: .sonarrAPIKey)
        #expect(deleted == nil)
    }

    @Test("Jellyfin login stores both the access token and username")
    func jellyfinLoginStoresIdentity() async throws {
        let store = KeychainCredentialStore(vault: InMemorySecretVault())
        let service = WatchNextConnectionService(
            credentialStore: store,
            transport: JellyfinAuthenticationTransport()
        )

        _ = try await service.authenticateJellyfin(
            baseURL: try #require(URL(string: "https://jellyfin.example")),
            username: "watcher",
            password: "not-persisted"
        )

        let username = try await service.credential(.jellyfinUsername)
        let token = try await service.credential(.jellyfinAccessToken)
        #expect(username == "watcher")
        #expect(token == "fixture-token")
    }

    @Test("A value is stored only when its key is empty")
    func storesOnlyWhenAbsent() async throws {
        let store = KeychainCredentialStore(vault: InMemorySecretVault())

        let first = try await store.value(for: .jellyfinUsername, orStoring: "first")
        let second = try await store.value(for: .jellyfinUsername, orStoring: "second")

        #expect(first == "first")
        #expect(second == "first")
    }

    @Test("Concurrent callers agree on the stored value")
    func concurrentCallersAgree() async throws {
        let store = KeychainCredentialStore(vault: InMemorySecretVault())

        let values = try await withThrowingTaskGroup(of: String.self) { group in
            for index in 0..<20 {
                group.addTask {
                    try await store.value(for: .jellyfinUsername, orStoring: "candidate-\(index)")
                }
            }
            return try await group.reduce(into: Set<String>()) { $0.insert($1) }
        }

        #expect(values.count == 1)
    }

    @Test("Each installation gets its own Jellyfin device identifier")
    func deviceIdentifierIsPerInstallation() async throws {
        let firstInstallation = KeychainCredentialStore(vault: InMemorySecretVault())
        let secondInstallation = KeychainCredentialStore(vault: InMemorySecretVault())

        let first = try await firstInstallation.jellyfinDeviceID()
        let repeated = try await firstInstallation.jellyfinDeviceID()
        let second = try await secondInstallation.jellyfinDeviceID()
        #expect(first == repeated)
        #expect(first != second)

        try await firstInstallation.removeAll()
        let afterErase = try await firstInstallation.jellyfinDeviceID()
        #expect(afterErase != first)
    }

    @Test("Jellyfin sign-in and later requests present the stored device identifier")
    func jellyfinRequestsPresentDeviceIdentifier() async throws {
        let store = KeychainCredentialStore(vault: InMemorySecretVault())
        let transport = JellyfinRecordingTransport()
        let service = WatchNextConnectionService(credentialStore: store, transport: transport)
        let baseURL = try #require(URL(string: "https://jellyfin.example"))

        _ = try await service.authenticateJellyfin(baseURL: baseURL, username: "watcher", password: "not-persisted")
        _ = try await service.fetchJellyfinUsers(baseURL: baseURL)

        let deviceID = try #require(try await store.value(for: .jellyfinDeviceID))
        let authorizations = await transport.authorizations
        #expect(authorizations.count == 2)
        for authorization in authorizations {
            #expect(authorization.contains("DeviceId=\"\(deviceID)\""))
        }
    }

    @Test("Removing all credentials empties every key")
    func removeAll() async throws {
        let store = KeychainCredentialStore(vault: InMemorySecretVault())
        try await store.set("key", for: .sonarrAPIKey)
        try await store.set("token", for: .jellyfinAccessToken)
        try await store.set("watcher", for: .jellyfinUsername)

        try await store.removeAll()

        for key in CredentialKey.allCases {
            #expect(try await store.value(for: key) == nil, "\(key.rawValue) should be gone")
        }
        // A second pass on an empty vault is not an error.
        try await store.removeAll()
    }

    @Test("Credential lookup errors are propagated")
    func lookupErrorsPropagate() async {
        let store = KeychainCredentialStore(vault: InMemorySecretVault(readError: .forced))
        let service = WatchNextConnectionService(credentialStore: store)

        do {
            _ = try await service.hasCredential(.radarrAPIKey)
            Issue.record("Expected the credential lookup to fail.")
        } catch VaultError.forced {
            // Expected.
        } catch {
            Issue.record("Unexpected error: \(error)")
        }
    }
}

private enum VaultError: Error {
    case duplicate
    case missing
    case forced
}

private actor InMemorySecretVault: SecretVault {
    private var values: [String: String] = [:]
    private let readError: VaultError?

    init(readError: VaultError? = nil) {
        self.readError = readError
    }

    func create(_ value: String, for account: String) throws {
        guard values[account] == nil else { throw VaultError.duplicate }
        values[account] = value
    }

    func read(account: String) throws -> String? {
        if let readError { throw readError }
        return values[account]
    }

    func update(_ value: String, for account: String) throws {
        guard values[account] != nil else { throw VaultError.missing }
        values[account] = value
    }

    func delete(account: String) {
        values[account] = nil
    }
}

private actor JellyfinRecordingTransport: HTTPTransport {
    private(set) var authorizations: [String] = []

    func data(for request: HTTPRequest) async throws -> Data {
        authorizations.append(request.headers["Authorization"] ?? "")
        if request.url.path.hasSuffix("/AuthenticateByName") {
            return Data(#"{"AccessToken":"fixture-token","User":{"Id":"user-1","Name":"Watcher"}}"#.utf8)
        }
        return Data("[]".utf8)
    }
}

private struct JellyfinAuthenticationTransport: HTTPTransport {
    func data(for request: HTTPRequest) async throws -> Data {
        Data(
            #"{"AccessToken":"fixture-token","User":{"Id":"user-1","Name":"Watcher"}}"#.utf8
        )
    }
}
