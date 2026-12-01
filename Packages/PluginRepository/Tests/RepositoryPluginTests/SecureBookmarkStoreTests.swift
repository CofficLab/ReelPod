import Foundation
import Testing
@testable import PluginRepository

/// Tests for `SecureBookmarkStore`. These verify the keychain wrapper
/// semantics — save/remove/overwrite — without depending on real iCloud
/// containers. The actual Security-Scoped URL round-trip is exercised
/// only on iOS device/simulator builds, where the keychain is reliably
/// per-test isolated via a unique `service` string.
@MainActor
struct SecureBookmarkStoreTests {

    /// Per-test service name so concurrent suites do not collide on the
    /// shared keychain.
    private static func uniqueService() -> String {
        "com.coffic.reelpod.tests." + UUID().uuidString
    }

    @Test
    func loadReturnsNilWhenNothingStored() throws {
        let store = SecureBookmarkStore(service: Self.uniqueService())

        let loaded = try store.load(.currentRepository)

        #expect(loaded == nil)
        // No-op when nothing is there.
        try store.remove(.currentRepository)
    }

    @Test
    func saveThenLoadRoundTripsData() throws {
        let store = SecureBookmarkStore(service: Self.uniqueService())
        let payload = Data([0x01, 0x02, 0x03, 0xFF])

        try store.save(payload, for: .currentRepository)
        defer { try? store.remove(.currentRepository) }

        let loaded = try store.load(.currentRepository)

        #expect(loaded == payload)
    }

    @Test
    func saveOverwritesExistingEntry() throws {
        let store = SecureBookmarkStore(service: Self.uniqueService())
        let firstPayload = Data("first".utf8)
        let secondPayload = Data("second".utf8)

        try store.save(firstPayload, for: .currentRepository)
        try store.save(secondPayload, for: .currentRepository)
        defer { try? store.remove(.currentRepository) }

        let loaded = try store.load(.currentRepository)

        #expect(loaded == secondPayload)
    }

    @Test
    func removeClearsStoredEntry() throws {
        let store = SecureBookmarkStore(service: Self.uniqueService())
        try store.save(Data([0x42]), for: .currentRepository)

        try store.remove(.currentRepository)
        let loaded = try store.load(.currentRepository)

        #expect(loaded == nil)
    }

    @Test
    func differentServicesDoNotCollide() throws {
        let serviceA = Self.uniqueService()
        let serviceB = Self.uniqueService()
        let storeA = SecureBookmarkStore(service: serviceA)
        let storeB = SecureBookmarkStore(service: serviceB)

        try storeA.save(Data([0xAA]), for: .currentRepository)
        try storeB.save(Data([0xBB]), for: .currentRepository)
        defer {
            try? storeA.remove(.currentRepository)
            try? storeB.remove(.currentRepository)
        }

        let a = try storeA.load(.currentRepository)
        let b = try storeB.load(.currentRepository)

        #expect(a == Data([0xAA]))
        #expect(b == Data([0xBB]))
    }
}
