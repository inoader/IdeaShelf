import SwiftUI
import AppKit
import Carbon.HIToolbox

final class Shelf: ObservableObject {
    let storage = Storage()
    @Published var all: [Book] = []
    @Published var current: Book?
    @Published var info = ""
    @Published var problem = ""
    @Published var focus = 0
    var locked = false
    var counter: (Int)->Void = { _ in }
    init() {
        do { all = try storage.read() }
        catch { locked = true; problem = "读取失败，已暂停写入。请检查数据目录。 " + error.localizedDescription }
    }
    func update(_ body: (inout Book)->Void) {
        guard var b = current, !locked else { return }
        body(&b)
        b.updated = Date()
        current = b
        do {
            try storage.save(b)
            all.removeAll { $0.id == b.id }
            all.insert(b,at:0)
            counter(all.reduce(0) { $0 + $1.count })
            problem = ""
            info = ""
        } catch { problem = "未保存，请先复制内容。 " + error.localizedDescription }
    }
    func select(_ id: String?) {
        guard problem.isEmpty else { return }
        info = ""
        current = id.map { key in all.first { $0.id == key } ?? Book(id:key) }
        focus += 1
    }
    func capture() {
        guard let s = NSPasteboard.general.string(forType:.string), let id = Book.parse(s) else {
            select(nil)
            info = "没有识别到本地会话链接。请在 Codex 按 ⌘⌥L 后重试。"
            return
        }
        select(id)
    }
    func add() {
        guard let text = current?.draft.trimmingCharacters(in:.whitespacesAndNewlines), !text.isEmpty else { return }
        update { $0.items.insert(Note(text:text),at:0); $0.draft = "" }
        if problem.isEmpty { info = "已暂存 · 没有向 Codex 发送消息" }
        focus += 1
    }
    func copy(_ note: Note) {
        NSPasteboard.general.clearContents()
        info = NSPasteboard.general.setString(note.text, forType:.string) ? "已复制，回到原会话后自行粘贴" : "复制失败"
    }
}
struct Panel: View {
    @ObservedObject var model: Shelf
    @FocusState var typing: Bool
    @State var archive = false
    @State var deleting: UUID?
    let close: ()->Void
    func field(_ key: WritableKeyPath<Book,String>) -> Binding<String> {
        Binding(get:{model.current?[keyPath:key] ?? ""},set:{ val in model.update { $0[keyPath:key] = val } })
    }
    var body: some View {
        VStack(alignment:.leading,spacing:14) {
            HStack {
                Image(systemName:"lightbulb.fill").foregroundStyle(.orange)
                Text("灵感架").font(.title2.bold())
                Spacer()
                if model.current != nil {
                    Button("全部会话") { model.select(nil) }
                }
                Menu {
                    Button("从剪贴板读取会话链接") { model.capture() }
                    Button("打开数据目录") { NSWorkspace.shared.open(model.storage.root) }
                    Divider()
                    Button("退出灵感架") { NSApp.terminate(nil) }
                } label: { Image(systemName:"ellipsis.circle") }.menuStyle(.borderlessButton).fixedSize()
                Button(action:close) { Image(systemName:"xmark") }.buttonStyle(.plain).keyboardShortcut(.cancelAction)
            }
            if let book = model.current {
                HStack {
                    TextField("给会话起个名字（可选）", text:field(\.name)).textFieldStyle(.plain).font(.headline)
                    Text(String(book.id.suffix(8))).font(.caption.monospaced()).foregroundStyle(.secondary).help(book.id)
                    Button("回到原会话") {
                        if NSWorkspace.shared.open(book.link) { close() }
                        else { model.info = "未能打开 Codex，请手动切回原会话。" }
                    }
                }
                ZStack(alignment:.topLeading) {
                    if book.draft.isEmpty { Text("先记下来，等主线聊完再看…").foregroundStyle(.secondary).padding(.leading,5) }
                    TextEditor(text:field(\.draft)).scrollContentBackground(.hidden).focused($typing)
                }.font(.body).padding(10).frame(height:86).background(.background,in:RoundedRectangle(cornerRadius:10))
                HStack {
                    Toggle("每轮结束提醒", isOn:Binding(get:{book.muted == false},set:{ v in model.update { $0.muted = !v } })).toggleStyle(.switch).controlSize(.small)
                        .help("需要已启用的 Codex Stop 钩子。仅显示待讨论条数。")
                    Spacer()
                    Button("暂存  ⌘↩") { model.add() }.keyboardShortcut(.return, modifiers:.command).buttonStyle(.borderedProminent)
                        .disabled(book.draft.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                }
                Picker("",selection:$archive) {
                    Text("待讨论  \(book.count)").tag(false)
                    Text("已完成  \(book.items.count-book.count)").tag(true)
                }.labelsHidden().pickerStyle(.segmented)
                ScrollView {
                    LazyVStack(alignment:.leading,spacing:10) {
                        if !book.items.contains(where:{$0.done == archive}) {
                            Text(archive ? "还没有已完成的灵感" : "没有待讨论的灵感").foregroundStyle(.secondary).padding(.top,15)
                        }
                        ForEach(book.items.filter { $0.done == archive }) { note in
                            VStack(alignment:.leading,spacing:8) {
                                Text(note.text).textSelection(.enabled).fixedSize(horizontal:false,vertical:true)
                                HStack {
                                    Text(note.date.formatted(.dateTime.month().day().hour().minute())).font(.caption).foregroundStyle(.secondary)
                                    Spacer()
                                    Button("复制") { model.copy(note) }
                                    Button(archive ? "恢复" : "完成") {
                                        model.update { b in
                                            if let i = b.items.firstIndex(where:{$0.id == note.id}) { b.items[i].done.toggle() }
                                        }
                                    }
                                    Button { deleting = note.id } label: { Image(systemName:"trash") }.help("删除")
                                }.controlSize(.small)
                            }.padding(12).frame(maxWidth:.infinity,alignment:.leading)
                             .background(.quaternary.opacity(0.55),in:RoundedRectangle(cornerRadius:10))
                        }
                    }
                }
            } else {
                Text("在 Codex 里按 ⌘⌥L 复制会话链接，再按 ⌃⌥L 记下灵感。").fixedSize(horizontal:false,vertical:true)
                Button("读取已复制的会话链接") { model.capture() }.buttonStyle(.borderedProminent)
                Divider()
                Text("最近会话").font(.headline)
                ScrollView {
                    LazyVStack(spacing:12) {
                        if model.all.isEmpty { Text("记录第一条灵感后，会话会出现在这里。").foregroundStyle(.secondary) }
                        ForEach(model.all) { b in
                            Button { model.select(b.id) } label: {
                                VStack(alignment:.leading, spacing:5) {
                                    HStack { Text(b.title).lineLimit(1).bold(); Spacer(); Text("\(b.count) 待讨论").foregroundStyle(.secondary) }
                                    Text(!b.draft.isEmpty ? "草稿 · " + b.draft : b.items.first(where:{!$0.done})?.text ?? "全部完成")
                                        .lineLimit(1).foregroundStyle(.secondary)
                                }.contentShape(Rectangle())
                            }.buttonStyle(.plain)
                            Divider()
                        }
                    }
                }
            }
            Spacer(minLength:0)
            if !model.problem.isEmpty { Text(model.problem).foregroundStyle(.red) }
            Text(model.info.isEmpty ? "仅存本机  ·  不排队，不自动发送" : model.info)
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
        }.padding(20).frame(width:420,height:540)
        .onChange(of:model.focus) { _ in archive = false; typing = model.current != nil }
        .alert("永久删除这条灵感？",isPresented: Binding(get:{deleting != nil},set:{if !$0 { deleting=nil }}),presenting: deleting) { id in
            Button("删除",role:.destructive) { model.update { $0.items.removeAll { $0.id == id } } }
            Button("取消",role:.cancel) {}
        }
    }
}
class KeyPanel: NSPanel { override var canBecomeKey: Bool { true } }
final class Agent: NSObject, NSApplicationDelegate {
    let shelf = Shelf()
    var item: NSStatusItem!
    var panel: KeyPanel!
    var hotkey: EventHotKeyRef?
    func applicationDidFinishLaunching(_ notification: Notification) {
        item = NSStatusBar.system.statusItem(withLength:NSStatusItem.variableLength)
        item.button?.image = NSImage(systemSymbolName:"lightbulb",accessibilityDescription:"灵感架")
        item.button?.imagePosition = .imageLeading
        item.button?.target = self
        item.button?.action = #selector(showList)
        shelf.counter = { [weak self] count in self?.item.button?.title = count > 0 ? " \(count)" : "" }
        shelf.counter(shelf.all.reduce(0){ $0+$1.count })
        panel = KeyPanel(contentRect:NSMakeRect(0,0,420,540),styleMask:[.titled,.fullSizeContentView],backing:.buffered,defer:false)
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isMovableByWindowBackground = true
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = true
        panel.collectionBehavior = [.moveToActiveSpace,.fullScreenAuxiliary]
        panel.contentView = NSHostingView(rootView:Panel(model:shelf,close:{ [weak self] in self?.panel.orderOut(nil); NSApp.hide(nil) }))
        panel.center()
        var event = EventTypeSpec(eventClass:OSType(kEventClassKeyboard),eventKind:UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _,_,_ in
            DispatchQueue.main.async { agent.present(capture:true) }
            return noErr
        },1,&event,nil,nil)
        let status = RegisterEventHotKey(UInt32(kVK_ANSI_L),UInt32(controlKey | optionKey),EventHotKeyID(signature:0x49534846,id:1),GetApplicationEventTarget(),0,&hotkey)
        showList()
        if status != noErr { shelf.info = "⌃⌥L 已被占用。请点菜单栏灯泡，再点读取会话链接。" }
    }
    @objc func showList() { present(capture:false) }
    func present(capture:Bool) {
        NSApp.activate(ignoringOtherApps:true)
        panel.makeKeyAndOrderFront(nil)
        if capture { shelf.capture() } else { shelf.select(nil) }
    }
}
let agent = Agent()
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
app.delegate = agent
app.run()
