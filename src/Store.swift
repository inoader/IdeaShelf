import Foundation

struct Note: Identifiable, Codable {
    var id = UUID()
    var text: String
    var done = false
    var date = Date()
}
struct Book: Identifiable, Codable {
    var id: String
    var name = ""
    var draft = ""
    var items: [Note] = []
    var muted = false
    var updated = Date()
    var count: Int { items.filter { !$0.done }.count }
    static let inbox = "ideashelf-local-inbox"
    var isInbox: Bool { id == Book.inbox }
    var title: String { if isInbox { return "收件箱" }; return  name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "未命名会话" : name }
    var link: URL { URL(string: "codex://threads/" + id)! }
    static func parse(_ raw: String) -> String? {
        let str = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard str.count <= 1024, let url = URLComponents(string: str),
              url.user == nil, url.password == nil, url.port == nil,
              ["codex","chatgpt"].contains(url.scheme?.lowercased() ?? ""),
              url.host?.lowercased() == "threads", url.path.hasPrefix("/") else { return nil }
        let key = String(url.path.dropFirst()).lowercased()
        guard key.range(of:"^[a-z0-9_-]{6,128}$", options:.regularExpression) != nil,
              !key.contains(where: { $0.isNewline }) else { return nil }
        return key
    }
}
struct Storage {
    var root = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/IdeaShelf/Threads")
    func read() throws -> [Book] {
        let fm = FileManager.default
        try fm.createDirectory(at: root, withIntermediateDirectories:true, attributes:[.posixPermissions:0o700])
        return try fm.contentsOfDirectory(at:root, includingPropertiesForKeys:nil)
            .filter { $0.pathExtension == "json" }
            .map { url in
                let book = try JSONDecoder().decode(Book.self, from: Data(contentsOf:url))
                guard book.id + ".json" == url.lastPathComponent,
                      Book.parse("codex://threads/" + book.id) == book.id else { throw CocoaError(.fileReadCorruptFile) }
                return book
            }.sorted { $0.updated > $1.updated }
    }
    func save(_ book: Book) throws {
        guard Book.parse("codex://threads/" + book.id) == book.id else { throw CocoaError(.fileWriteInvalidFileName) }
        try JSONEncoder().encode(book).write(to:root.appendingPathComponent(book.id + ".json"),options:.atomic)
    }
}
