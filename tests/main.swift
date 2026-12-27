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
import SQLite3
let temp=store.root.deletingLastPathComponent().appendingPathComponent("TestTitles")
try FileManager.default.createDirectory(at:temp,withIntermediateDirectories:true)
let names=temp.appendingPathComponent("session_index.jsonl")
try """
{"id":"abcd1234-abc","thread_name":"旧标题","updated_at":"2026-01-01T01:01:01Z"}
{"id":"abcd1234-abc","thread_name":"新标题","updated_at":"2026-01-02T01:01:01Z"}
{"id":"../../bad","thread_name":"路径"}
broken
""".write(to:names,atomically:true,encoding:.utf8)
let jsonList = Conversations.list(home:temp)
precondition(jsonList.count==1 && jsonList[0].title=="新标题")
var db:OpaquePointer?
precondition(sqlite3_open(temp.appendingPathComponent("state_5.sqlite").path,&db)==SQLITE_OK)
let sql="""
CREATE TABLE threads (id TEXT,name TEXT,title TEXT,updated_at INTEGER,archived INTEGER,agent_nickname TEXT);
INSERT INTO threads VALUES('thread-a',NULL,'同名',1,0,NULL),('thread-b','同名','B',2,0,NULL),('thread-c','归档','C',3,1,NULL),('thread-d','其他','D',4,0,'worker');
"""
precondition(sqlite3_exec(db,sql,nil,nil,nil)==SQLITE_OK)
sqlite3_close(db)
let list=Conversations.list(home:temp)
precondition(list.map(\.id)==["thread-b","thread-a"])
let bookmark=temp.appendingPathComponent("Bookmark.json")
try #"{"id":"thread-e","title":"当前窗口"}"#.write(to:bookmark,atomically:true,encoding:.utf8)
let withBookmark=Conversations.list(home:temp,bookmark:bookmark)
precondition(withBookmark.first?.id=="thread-e")
let isolated=Storage(root:temp.appendingPathComponent("New"))
let model=Shelf(storage:isolated)
model.recent=list
precondition(model.current.isInbox && model.choices.count==2)
model.select("thread-b")
model.update{$0.draft="之前的草稿"}
model.select(Book.inbox)
model.update{$0.draft="灵感"}
model.add()
let idea=model.current.items[0]
model.move(idea,to:"thread-b")
let again=Shelf(storage:isolated)
precondition(again.current.isInbox && again.current.count==0)
precondition(again.book("thread-b").items.first?.id==idea.id && again.book("thread-b").draft=="之前的草稿")
precondition(again.book("thread-a").count==0)
print("PASS · 标题列表、收件箱、旧版兼容、同名会话不合并、移动后草稿和记录保留")
