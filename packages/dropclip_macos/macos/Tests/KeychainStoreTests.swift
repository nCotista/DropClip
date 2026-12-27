import Foundation
import Security
import XCTest

@testable import DropClipMacCore

final class KeychainStoreTests: XCTestCase {
    private var account: String!
    private var store: KeychainStore!

    override func setUp() {
        super.setUp()
        account = "dropclip.test.\(UUID().uuidString)"
        store = KeychainStore(account: account)
    }

    override func tearDown() {
        try? store.delete(service: "k1")
        try? store.delete(service: "legacy")
        try? store.delete(service: "empty")
        super.tearDown()
    }

    func testMissingKeyReturnsNilAndDeleteIsIdempotent() throws {
        XCTAssertNil(try store.read(service: "k1"))
        XCTAssertNoThrow(try store.delete(service: "k1"))
    }

    func testWriteOverwriteReadAndDeleteBinarySecret() throws {
        let first = Data((0..<32).map { UInt8(($0 * 7) & 0xff) })
        let second = Data((0..<48).map { UInt8((255 - $0 * 3) & 0xff) })

        try store.write(service: "k1", value: first)
        XCTAssertEqual(try store.read(service: "k1"), first)

        try store.write(service: "k1", value: second)
        XCTAssertEqual(try store.read(service: "k1"), second)

        try store.delete(service: "k1")
        XCTAssertNil(try store.read(service: "k1"))
    }

    func testEmptySecretRoundTripsCleanly() throws {
        try store.write(service: "empty", value: Data())
        XCTAssertEqual(try store.read(service: "empty"), Data())
    }

    func testReadsLegacySecurityCliBase64WithTrailingNewline() throws {
        let original = Data([0xde, 0xad, 0xbe, 0xef, 0x00, 0xff])
        let legacyPayload = Data((original.base64EncodedString() + "\n").utf8)
        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrAccount: account!,
            kSecAttrService: "legacy",
            kSecValueData: legacyPayload,
        ]
        XCTAssertEqual(SecItemAdd(query as CFDictionary, nil), errSecSuccess)
        XCTAssertEqual(try store.read(service: "legacy"), original)
    }
}
