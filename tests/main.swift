import Foundation
let store = Storage(root: URL(fileURLWithPath:CommandLine.arguments[1]))
let original = try store.read()
precondition(original.isEmpty)
for bad in ["codex://threads/new","not a link","codex://threads/../abc123","https://example.org/threads/abcd12","codex://threads/a%2Fb12345","codex://threads/foo@bar"] {
    precondition(Book.parse(bad) == nil)
}
let a = Book.parse("codex://threads/ABcd1234-abc?test=1")!
let b = Book.parse("codex://threads/efgh1234-abc")!
precondition(a == "abcd1234-abc" && a != b)
var first = Book(id:a,name:"研究",draft:"草稿不计数",items:[Note(text:"保密内容"),Note(text:"已做",done:true)])
try store.save(first)
try store.save(Book(id:b,items:[Note(text:"第二组"),Note(text:"再测试")],muted:true))
first.items.insert(Note(text:"检查延迟"),at:0)
try store.save(first)
let books = try store.read()
precondition(books.count==2 && books.first(where:{$0.id==a})?.count==2)
precondition(books.first(where:{$0.id==a})?.draft=="草稿不计数")
precondition(books.first(where:{$0.id==b})?.muted==true)
precondition(first.link.absoluteString=="codex://threads/abcd1234-abc")
print("PASS · 会话链接过滤、分会话写入和读取、恢复草稿、计数、静音")
