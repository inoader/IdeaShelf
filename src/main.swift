import SwiftUI
import AppKit
import Carbon.HIToolbox

struct PickerPanel: View {
    @ObservedObject var model:Shelf
    let moving: Note?
    let dismiss: ()->Void
    @State private var query = ""
    @FocusState var search:Bool
    func choose(_ key:String) {
        dismiss()
        if let moving { model.move(moving,to:key) } else { model.select(key) }
    }
    var body:some View {
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Text(moving == nil ? "选择会话" : "将这条灵感移至").font(.headline)
                Spacer()
                Button("取消",action:dismiss).keyboardShortcut(.cancelAction)
            }
            TextField("按标题搜索",text:$query).textFieldStyle(.roundedBorder).focused($search)
            if moving == nil || !model.current.isInbox {
                Button {choose(Book.inbox)} label:{Label("收件箱",systemImage:"tray")}
            }
            Divider()
            let choices = model.choices.filter { b in
                (moving == nil || b.id != model.current.id) && (query.isEmpty || b.title.localizedCaseInsensitiveContains(query))
            }
            if choices.isEmpty {Text("没有匹配的本地会话。可先存收件箱。").foregroundStyle(.secondary)}
            ScrollView {
                LazyVStack(spacing:8) {
                    ForEach(choices) { b in
                        Button {choose(b.id)} label: {
                            VStack(alignment:.leading,spacing:4) {
                                Text(b.title).lineLimit(2).multilineTextAlignment(.leading)
                                HStack {
                                    if b.updated != .distantPast {
                                        Text(b.updated.formatted(.dateTime.year().month().day().hour().minute()))
                                    }
                                    if !b.draft.isEmpty { Text("有草稿") }
                                    if b.count > 0 {Text("\(b.count) 待讨论")}
                                }.font(.caption).foregroundStyle(.secondary)
                            }.frame(maxWidth:.infinity,alignment:.leading).padding(6).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                        Divider()
                    }
                }
            }
        }.padding(18).frame(width:392,height:450).onAppear{search = true}
    }
}
struct Panel: View {
    @ObservedObject var model:Shelf
    @FocusState var typing: Bool
    @State var archive = false
    @State var deleting: UUID?
    @State var picking = false
    @State var moving: Note?
    let close: ()->Void
    func pick(_ n:Note?=nil) {
        model.refresh()
        moving = n
        picking = true
    }
    var body: some View {
        let book = model.current
        VStack(alignment:.leading,spacing:13) {
            HStack {
                Image(systemName:"lightbulb.fill").foregroundStyle(.orange)
                Text("灵感架").font(.title2.bold())
                Spacer()
                Button("选择会话") { pick() }
                Menu {
                    Button("收件箱") {model.select(Book.inbox)}
                    Button("从剪贴板读取会话链接") {model.capture()}
                    Button("打开数据目录") {NSWorkspace.shared.open(model.storage.root)}
                    Divider()
                    Button("退出灵感架") {NSApp.terminate(nil)}
                } label:{Image(systemName:"ellipsis.circle")}.menuStyle(.borderlessButton).fixedSize()
            }
            if book.isInbox {
                Label("收件箱",systemImage:"tray").font(.headline)
                Text("直接记下灵感，稍后点「关联会话」按标题归档。").font(.callout).foregroundStyle(.secondary)
            } else {
                HStack {
                    TextField("会话名称",text:Binding(get:{model.current.name},set:{ val in model.update{$0.name=val} })).font(.headline).textFieldStyle(.plain)
                    Button("回到原会话") {
                        if NSWorkspace.shared.open(book.link) { close() }
                        else {model.info = "请手动切回原会话。"}
                    }
                }
            }
            ZStack(alignment:.topLeading) {
                if book.draft.isEmpty { Text("先记下来，等主线聊完再看…").foregroundStyle(.secondary).padding(.leading,5) }
                TextEditor(text:Binding(get:{model.current.draft},set:{val in model.update{$0.draft=val}}))
                    .scrollContentBackground(.hidden).focused($typing)
            }.font(.body).padding(10).frame(height:96).background(.background,in:RoundedRectangle(cornerRadius:10))
            HStack {
                if !book.isInbox {
                    Toggle("每轮结束提醒", isOn:Binding(get:{!book.muted},set:{ v in model.update { $0.muted = !v } })).toggleStyle(.switch).controlSize(.small)
                } else { Text("草稿自动保存").font(.caption).foregroundStyle(.secondary) }
                Spacer()
                Button("暂存  ⌘↩") { archive = false; model.add() }.keyboardShortcut(.return, modifiers:.command).buttonStyle(.borderedProminent)
                    .disabled(book.draft.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty || model.locked)
            }
            Picker("",selection:$archive) {
                Text("待讨论  \(book.count)").tag(false)
                Text("已完成  \(book.items.count-book.count)").tag(true)
            }.labelsHidden().pickerStyle(.segmented)
            ScrollView {
                LazyVStack(alignment:.leading,spacing:10) {
                    if !book.items.contains(where:{$0.done == archive}) {
                        Text(archive ? "还没有已完成的灵感" : "没有待讨论的灵感").foregroundStyle(.secondary).padding(.top,12)
                    }
                    ForEach(book.items.filter { $0.done == archive }) { note in
                        VStack(alignment:.leading,spacing:8) {
                            Text(note.text).textSelection(.enabled).fixedSize(horizontal:false,vertical:true)
                            HStack {
                                Text(note.date.formatted(.dateTime.month().day().hour().minute())).font(.caption).foregroundStyle(.secondary)
                                Spacer()
                                Button(book.isInbox ? "关联会话" : "移动") {pick(note)}
                                Button("复制") { model.copy(note) }
                                Button(archive ? "恢复" : "完成") {
                                    model.update { b in
                                        if let i = b.items.firstIndex(where:{$0.id == note.id}) { b.items[i].done.toggle() }
                                    }
                                }
                                Button { deleting = note.id } label: { Image(systemName:"trash") }.help("删除")
                            }.controlSize(.small)
                        }.padding(11).frame(maxWidth:.infinity,alignment:.leading)
                         .background(.quaternary.opacity(0.55),in:RoundedRectangle(cornerRadius:10))
                    }
                }
            }
            if !model.problem.isEmpty { Text(model.problem).foregroundStyle(.red) }
            Text(model.info.isEmpty ? "仅存本机  ·  不排队，不自动发送" : model.info)
                .font(.caption).foregroundStyle(.secondary).lineLimit(2)
        }.padding(18).frame(width:450,height:540)
        .onAppear {typing = true}
        .onChange(of:model.focus) { _ in archive = false; typing = true }
        .sheet(isPresented:$picking) { PickerPanel(model:model,moving:moving,dismiss:{picking=false}) }
        .alert("永久删除这条灵感？",isPresented: Binding(get:{deleting != nil},set:{if !$0 { deleting=nil }}),presenting: deleting) { id in
            Button("删除",role:.destructive) { model.update { $0.items.removeAll { $0.id == id } } }
            Button("取消",role:.cancel) {}
        }
    }
}

final class Agent: NSObject, NSApplicationDelegate {
    let shelf = Shelf()
    var item:NSStatusItem!
    var window:NSWindow!
    var hotkey:EventHotKeyRef?
    func applicationDidFinishLaunching(_ notification:Notification) {
        let menu = NSMenu()
        let appMenu = NSMenu()
        menu.addItem(withTitle:"",action:nil,keyEquivalent:"").submenu = appMenu
        appMenu.addItem(withTitle:"隐藏灵感架",action:#selector(NSApplication.hide(_:)),keyEquivalent:"h")
        appMenu.addItem(withTitle:"退出灵感架",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        let edit = NSMenu(title:"编辑")
        menu.addItem(withTitle:"",action:nil,keyEquivalent:"").submenu = edit
        for (name,key,selector) in [("撤销","z","undo:"),("剪切","x","cut:"),("复制","c","copy:"),("粘贴","v","paste:"),("全选","a","selectAll:")] {
            edit.addItem(withTitle:name,action:NSSelectorFromString(selector),keyEquivalent:key)
        }
        let winMenu = NSMenu(title:"窗口")
        menu.addItem(withTitle:"",action:nil,keyEquivalent:"").submenu = winMenu
        winMenu.addItem(withTitle:"关闭窗口",action:#selector(NSWindow.performClose(_:)),keyEquivalent:"w")
        winMenu.addItem(withTitle:"显示灵感架",action:#selector(present),keyEquivalent:"1").target=self
        NSApp.mainMenu = menu
        let icon = NSImage(size:NSSize(width:256,height:256),flipped:false) { rect in
            NSColor(calibratedRed:0.11,green:0.15,blue:0.24,alpha:1).setFill()
            NSBezierPath(roundedRect:rect.insetBy(dx:14,dy:14),xRadius:52,yRadius:52).fill()
            if let lamp = NSImage(systemSymbolName:"lightbulb.fill",accessibilityDescription:"灵感架")?.withSymbolConfiguration(.init(paletteColors:[.systemYellow])) {
                lamp.draw(in:NSRect(x:67,y:48,width:122,height:160))
            }
            return true
        }
        NSApp.applicationIconImage=icon
        item = NSStatusBar.system.statusItem(withLength:NSStatusItem.variableLength)
        item.button?.image = NSImage(systemSymbolName:"lightbulb.fill",accessibilityDescription:"灵感架")
        item.button?.imagePosition = .imageLeading
        item.button?.toolTip = "灵感架  ⌃⌥L"
        item.button?.target = self
        item.button?.action = #selector(present)
        shelf.counter = { [weak self] count in
            self?.item.button?.title = count > 0 ? " \(count)" : ""
            NSApp.dockTile.badgeLabel = count > 0 ? String(count) : nil
        }
        shelf.counter(shelf.all.reduce(0){$0+$1.count})
        window = NSWindow(contentRect:NSMakeRect(0,0,450,540),styleMask:[.titled,.closable,.miniaturizable],backing:.buffered,defer:false)
        window.title="IdeaShelf · 灵感架"
        window.isReleasedWhenClosed=false
        window.collectionBehavior = [.moveToActiveSpace,.fullScreenAuxiliary]
        window.contentView = NSHostingView(rootView:Panel(model:shelf,close:{[weak self] in self?.window.orderOut(nil)}))
        window.center()
        var ev = EventTypeSpec(eventClass:OSType(kEventClassKeyboard),eventKind:UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _,_,_ in
            DispatchQueue.main.async { agent.present() }
            return noErr
        },1,&ev,nil,nil)
        let status = RegisterEventHotKey(UInt32(kVK_ANSI_L),UInt32(controlKey | optionKey),EventHotKeyID(signature:0x49534846,id:1),GetApplicationEventTarget(),0,&hotkey)
        present()
        if status != noErr {shelf.info="快捷键已被占用。可点击 Dock 中的灵感架图标打开窗口。"}
    }
    @objc func present() {
        guard let window else {return}
        NSApp.unhide(nil)
        NSApp.activate(ignoringOtherApps:true)
        if window.isMiniaturized {window.deminiaturize(nil)}
        window.makeKeyAndOrderFront(nil)
        shelf.focus += 1
    }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool)->Bool {
        present()
        return true
    }
}
let agent=Agent()
let app=NSApplication.shared
app.setActivationPolicy(.regular)
app.delegate=agent
app.run()
