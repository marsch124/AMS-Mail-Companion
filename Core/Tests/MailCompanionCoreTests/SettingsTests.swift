import XCTest
@testable import MailCompanionCore

final class SettingsTests: XCTestCase {
    func decode(_ json: String) throws -> AppSettings { try JSONDecoder().decode(AppSettings.self, from: Data(json.utf8)) }

    func testEmptyAndPartialFilesFallBackToDefaults() throws {
        let empty = try decode("{}")
        XCTAssertEqual(empty, AppSettings())
        let partial = try decode(#"{"undoSeconds": 30, "safeMode": true}"#)
        XCTAssertEqual(partial.undoSeconds, 30); XCTAssertTrue(partial.safeMode)
        XCTAssertEqual(partial.previewLines, 1); XCTAssertTrue(partial.accounts.isEmpty)
    }
    func testUnknownKeysAreIgnoredAndWrongTypesFallBack() throws {
        let s = try decode(#"{"somethingNew": [1,2], "undoSeconds": "ten", "foldersHidden": true, "accounts": 5}"#)
        XCTAssertEqual(s.undoSeconds, 10); XCTAssertTrue(s.foldersHidden); XCTAssertTrue(s.accounts.isEmpty)
    }
    func testSettingsSurviveAWriteAndRead() throws {
        var s = AppSettings(); s.previewLines = 2; s.keys["reply"] = KeyStroke("y"); s.accounts = [Demo.icloud]
        let e = JSONEncoder(); e.outputFormatting = [.sortedKeys]
        XCTAssertEqual(try JSONDecoder().decode(AppSettings.self, from: try e.encode(s)), s)
        XCTAssertEqual(s.key(for: .reply)?.label, "Y")
    }
    /// 0.19: the question before the Trash stays unless he switches it off; the choice goes to his other devices.
    func testTrashWithoutAskingIsOffAtStartAndTravels() throws {
        XCTAssertFalse(AppSettings().trashWithoutAsking)
        XCTAssertFalse(try decode(#"{"safeMode": true}"#).trashWithoutAsking)          // a file from 0.18 keeps the question
        XCTAssertTrue(try decode(#"{"trashWithoutAsking": true}"#).trashWithoutAsking)
        var remote = AppSettings(); remote.trashWithoutAsking = true
        XCTAssertTrue(SettingsSync.differ(remote, AppSettings()))
        XCTAssertTrue(SettingsSync.applying(remote, onto: AppSettings()).trashWithoutAsking)
    }
    func testGarbledFileFailsToDecodeSoItIsNeverTakenForEmptySettings() {
        XCTAssertThrowsError(try decode("not json at all {"))
    }
    func testNoteUseKeepsTwelveNewestFirst() {
        var s = AppSettings()
        for i in 1...15 { s.noteUse(of: "f\(i)") }
        XCTAssertEqual(s.recentFolderIDs.count, 12); XCTAssertEqual(s.recentFolderIDs.first, "f15")
        s.noteUse(of: "f10")
        XCTAssertEqual(s.recentFolderIDs.first, "f10"); XCTAssertEqual(s.recentFolderIDs.filter { $0 == "f10" }.count, 1)
    }

    func testAnUnknownAccountLookDropsOnlyThatEntry() throws {
        let json = #"{"lookPerAccount": true, "accountLooks": {"a": "gmail", "b": "aurora"}}"#
        let s = try JSONDecoder().decode(AppSettings.self, from: Data(json.utf8))
        XCTAssertTrue(s.lookPerAccount)
        XCTAssertEqual(s.accountLooks, ["a": .gmail])
    }

    func testDesignedMailIsOnForOldSettingsFiles() throws {
        let s = try JSONDecoder().decode(AppSettings.self, from: Data("{}".utf8))
        XCTAssertTrue(s.designedMail)
        let off = try JSONDecoder().decode(AppSettings.self, from: Data(#"{"designedMail": false}"#.utf8))
        XCTAssertFalse(off.designedMail)
    }
}

final class MailSizeTests: XCTestCase {
    func testSizeWords() {
        XCTAssertNil(MailSize.words(nil)); XCTAssertNil(MailSize.words(640))
        XCTAssertEqual(MailSize.words(86_400), "86 KB"); XCTAssertEqual(MailSize.words(2_450_000), "2.5 MB"); XCTAssertEqual(MailSize.words(31_000_000), "31 MB")
    }
    func testNewSettingsDefaultsForOldFiles() throws {
        let s = try JSONDecoder().decode(AppSettings.self, from: Data("{}".utf8))
        XCTAssertFalse(s.unreadOnly); XCTAssertTrue(s.contactPhotos)
    }
}
