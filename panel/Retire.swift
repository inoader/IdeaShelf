// Only used by Replace-Mac.command with the verified v1 app.
import AppKit
let target=URL(fileURLWithPath:CommandLine.arguments[1]).standardizedFileURL
let matches=NSRunningApplication.runningApplications(withBundleIdentifier:"local.ideashelf.capture")
    .filter { $0.bundleURL?.standardizedFileURL.path == target.path }
for old in matches {
    if !old.isTerminated { _ = old.terminate() }
    for _ in 0..<60 {
        if old.isTerminated { break }
        RunLoop.current.run(until:Date().addingTimeInterval(0.1))
    }
    if !old.isTerminated { print("请先退出旧版灵感架。"); exit(1) }
}
if CommandLine.arguments[2] == "trash" {
    guard target.path == FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications/IdeaShelf.app").path,
          Bundle(url:target)?.bundleIdentifier == "local.ideashelf.capture" else {exit(2)}
    try FileManager.default.trashItem(at:target,resultingItemURL:nil)
}
