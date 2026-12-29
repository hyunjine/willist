import Foundation
import SQLite3
import SwiftData
@testable import Willist

/// 임시 폴더의 저장소. SQLite 트리거로 읽기는 두고 쓰기만 실패하게 한다.
@MainActor
final class TestStore {
    private struct SQLError: Error { let code: Int32 }

    private let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
    private var url: URL { folder.appending(path: "test.store") }
    private let triggers = ["ZWISHCATEGORY", "ZWISHITEM"].flatMap { table in
        ["INSERT", "UPDATE", "DELETE"].map { (name: "reject_\(table)_\($0)", table: table, event: $0) }
    }

    init() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    func open() throws -> ModelContainer {
        try ModelContainer(
            for: WishCategory.self, WishItem.self,
            configurations: ModelConfiguration(url: url, cloudKitDatabase: .none)
        )
    }

    func rejectWrites() throws {
        for trigger in triggers {
            try run("CREATE TRIGGER \(trigger.name) BEFORE \(trigger.event) ON \(trigger.table) BEGIN INSERT INTO missing_table VALUES (1); END")
        }
    }

    func acceptWrites() throws {
        for trigger in triggers { try run("DROP TRIGGER \(trigger.name)") }
    }

    private func run(_ sql: String) throws {
        var database: OpaquePointer?
        defer { sqlite3_close(database) }
        var code = sqlite3_open(url.path(percentEncoded: false), &database)
        if code == SQLITE_OK { code = sqlite3_exec(database, sql, nil, nil, nil) }
        guard code == SQLITE_OK else { throw SQLError(code: code) }
    }
}
