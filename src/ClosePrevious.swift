// Used only by Upgrade.command. Ask our own previous version to quit normally.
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
