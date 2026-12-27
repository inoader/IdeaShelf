import SwiftUI
import AppKit
import Carbon.HIToolbox

final class Shelf: ObservableObject {
    let storage: Storage
    @Published var all:[Book] = []
    @Published var recent:[Conversation] = []
    @Published var current = Book(id:Book.inbox,muted:true)
    @Published var info = ""
    @Published var problem = ""
    @Published var focus = 0
    var counter: (Int)->Void = { _ in }
    var locked = false
    init(storage:Storage = Storage()) {
        self.storage = storage
        do {
            all = try storage.read()
            if let inbox = all.first(where:{$0.isInbox}) { current = inbox }
        } catch { locked = true; problem = "无法读取记录，已暂停写入。 " + error.localizedDescription }
    }
    func refresh() {
        let home = ProcessInfo.processInfo.environment["CODEX_HOME"].map { URL(fileURLWithPath:$0) }
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".codex")
        recent = Conversations.list(home:home,bookmark:storage.root.deletingLastPathComponent().appendingPathComponent("Bookmark.json"))
    }
    var choices:[Book] {
        let saved = Set(all.map(\.id))
        var result = all.filter { !$0.isInbox }
        for c in recent where !saved.contains(c.id) { result.append(Book(id:c.id,name:c.title,updated:c.updated)) }
        return result
    }
    func book(_ id:String) -> Book {
        if let b = all.first(where:{$0.id==id}) {return b}
        if let c = recent.first(where:{$0.id==id}) {return Book(id:id,name:c.title,updated:c.updated)}
        return Book(id:id,muted:id==Book.inbox)
    }
    func persist(_ b:Book) throws {
        try storage.save(b)
        all.removeAll { $0.id==b.id }
        all.insert(b,at:0)
        counter(all.reduce(0) { $0+$1.count })
    }
    func update(_ body: (inout Book)->Void) {
        guard !locked else { return }
        var b = current
        body(&b)
        b.updated = Date()
        current = b
        do {
            try persist(b)
            info = ""
            problem = ""
        } catch {problem = "未保存，请先复制内容。 " + error.localizedDescription}
    }
    func select(_ id:String) {
        guard problem.isEmpty else {return}
        info = ""
        current = book(id)
        focus += 1
    }
    func move(_ note:Note,to id:String) {
        guard problem.isEmpty, current.id != id else { return }
        var dest = book(id)
        dest.items.removeAll { $0.id==note.id }
        dest.items.insert(note,at:0)
        dest.updated = Date()
        do {
            try persist(dest)
            update { $0.items.removeAll { $0.id==note.id } }
            if problem.isEmpty {select(id);info = "已移至「" + current.title + "」"}
        } catch {info = "移动失败，原记录已保留。"}
    }
    func capture() {
        guard let s = NSPasteboard.general.string(forType:.string), let id = Book.parse(s), id != Book.inbox else {
            info = "剪贴板里没有会话链接。可按标题选择，或直接写入收件箱。"
            return
        }
        select(id)
    }
    func add() {
        let text = current.draft.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        update { $0.items.insert(Note(text:text),at:0); $0.draft = "" }
        if problem.isEmpty {info = current.isInbox ? "已存入收件箱，随时可关联会话" : "已暂存到当前列表"}
        focus += 1
    }
    func copy(_ note:Note) {
        NSPasteboard.general.clearContents()
        info = NSPasteboard.general.setString(note.text,forType:.string) ? "已复制，回到原会话后自行粘贴" : "复制失败"
    }
}
