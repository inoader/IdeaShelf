import Foundation
import SQLite3

struct Conversation: Identifiable {
    let id: String
    let title: String
    let updated: Date
    init?(_ id:String, _ name:String, _ date:Date) {
        guard let valid = Book.parse("codex://threads/" + id), valid == id.lowercased(), valid != Book.inbox else { return nil }
        let clean = String(name.split(whereSeparator: { $0.isNewline }).first ?? "").trimmingCharacters(in:.whitespaces)
        guard !clean.isEmpty else { return nil }
        self.id = valid
        title = String(clean.prefix(100))
        updated = date
    }
}

// Read only thread labels. Never consult transcript, preview or message columns.
enum Conversations {
    static func list(home:URL, bookmark:URL? = nil) -> [Conversation] {
        var entries = [String:Conversation]()
        let dbURL = home.appendingPathComponent("state_5.sqlite")
        var db: OpaquePointer?
        if sqlite3_open_v2(dbURL.path,&db,SQLITE_OPEN_READONLY | SQLITE_OPEN_NOMUTEX,nil) == SQLITE_OK {
            var statement: OpaquePointer?
            defer { sqlite3_finalize(statement) }
            let sql = """
            SELECT id,coalesce(nullif(name,''),title),updated_at FROM threads
            WHERE archived=0 AND agent_nickname IS NULL
            ORDER BY updated_at DESC LIMIT 500
            """
            if sqlite3_prepare_v2(db,sql,-1,&statement,nil) == SQLITE_OK {
                while sqlite3_step(statement) == SQLITE_ROW {
                    guard let key = sqlite3_column_text(statement,0), let title = sqlite3_column_text(statement,1),
                          let c = Conversation(String(cString:key),String(cString:title),Date(timeIntervalSince1970:sqlite3_column_double(statement,2))) else {continue}
                    entries[c.id] = c
                }
            }
        }
        sqlite3_close(db)
        if entries.isEmpty, let data = try? Data(contentsOf:home.appendingPathComponent("session_index.jsonl")) {
            let fmt = ISO8601DateFormatter()
            let ms = ISO8601DateFormatter()
            ms.formatOptions = [.withInternetDateTime,.withFractionalSeconds]
            for line in data.split(separator:10).suffix(2000) {
                guard let o = try? JSONSerialization.jsonObject(with:Data(line)) as? [String:Any],
                      let id = o["id"] as? String, let name = o["thread_name"] as? String else { continue }
                let stamp = o["updated_at"] as? String ?? ""
                if let c = Conversation(id,name,ms.date(from:stamp) ?? fmt.date(from:stamp) ?? .distantPast) {entries[c.id]=c}
            }
        }
        if let bookmark, let data = try? Data(contentsOf:bookmark),
           let b = try? JSONDecoder().decode([String:String].self,from:data),
           let id = b["id"], let title = b["title"], entries[id] == nil,
           let c = Conversation(id,title,(try? bookmark.resourceValues(forKeys:[.contentModificationDateKey]).contentModificationDate) ?? .distantPast) {
            entries[c.id]=c
        }
        return entries.values.sorted { $0.updated > $1.updated }
    }
}
