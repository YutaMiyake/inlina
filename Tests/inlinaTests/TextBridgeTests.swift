import AppKit
import ApplicationServices
import XCTest
@testable import inlina

final class TextBridgeTests: XCTestCase {
    func testSnapshotRestoresNonStringTypes() {
        let pasteboard = NSPasteboard(name: NSPasteboard.Name("inlina-test-\(UUID().uuidString)"))
        defer { pasteboard.releaseGlobally() }

        let png = Data([0x89, 0x50, 0x4E, 0x47])
        let item = NSPasteboardItem()
        item.setString("hello", forType: .string)
        item.setData(png, forType: .png)
        pasteboard.clearContents()
        pasteboard.writeObjects([item])

        let snapshot = PasteboardSnapshot(of: pasteboard)
        pasteboard.clearContents()
        pasteboard.setString("replacement", forType: .string)
        snapshot.restore(to: pasteboard)

        XCTAssertEqual(pasteboard.string(forType: .string), "hello")
        XCTAssertEqual(pasteboard.data(forType: .png), png)
    }

    func testAccessibilityWriteNeedsAVisibleChange() {
        XCTAssertTrue(TextBridge.accessibilityWriteTookEffect(status: .success, valueBefore: "a teh b", valueAfter: "a the b"))
        XCTAssertFalse(TextBridge.accessibilityWriteTookEffect(status: .success, valueBefore: "same", valueAfter: "same"))
        XCTAssertFalse(TextBridge.accessibilityWriteTookEffect(status: .success, valueBefore: nil, valueAfter: nil))
        XCTAssertFalse(TextBridge.accessibilityWriteTookEffect(status: .failure, valueBefore: "a", valueAfter: "b"))
    }
}

final class SettingsStoreTests: XCTestCase {
    private let key = "inlina_apiKey"
    private var defaults: UserDefaults!
    private var suiteName: String!
    private var keychain: KeychainStore!

    override func setUp() {
        suiteName = "inlina-test-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        keychain = KeychainStore(service: "com.inlina.tests.\(UUID().uuidString)")
    }

    override func tearDown() {
        keychain.delete(key)
        defaults.removePersistentDomain(forName: suiteName)
    }

    func testMigratesPlaintextKeyOutOfUserDefaults() {
        defaults.set("sk-legacy", forKey: key)

        XCTAssertEqual(SettingsStore.migrateAPIKey(defaults: defaults, keychain: keychain, key: key), "sk-legacy")
        XCTAssertNil(defaults.string(forKey: key))
        XCTAssertEqual(keychain.read(key), "sk-legacy")
    }

    func testReadsFromKeychainWhenNothingToMigrate() {
        keychain.write("sk-stored", for: key)
        XCTAssertEqual(SettingsStore.migrateAPIKey(defaults: defaults, keychain: keychain, key: key), "sk-stored")
    }
}

final class AIServicePromptTests: XCTestCase {
    func testCustomPromptIsWrappedWithBaseRules() {
        let prompt = AIService.systemPrompt(for: .custom("Make it polite."))
        XCTAssertTrue(prompt.hasPrefix(AIService.baseSystemPrompt))
        XCTAssertTrue(prompt.hasSuffix("Make it polite."))
    }
}
