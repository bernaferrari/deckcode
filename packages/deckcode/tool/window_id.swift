// Prints the window id of the running Deckcode app, for `screencapture -l`.
// Read-only: it lists windows and sends nothing.
import AppKit

guard
  let app = NSRunningApplication.runningApplications(
    withBundleIdentifier: "com.bernaferrari.deckcode"
  ).first
else {
  FileHandle.standardError.write("Deckcode is not running\n".data(using: .utf8)!)
  exit(1)
}
let windows = CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]] ?? []
for w in windows {
  guard (w[kCGWindowOwnerPID as String] as? pid_t) == app.processIdentifier,
    (w[kCGWindowLayer as String] as? Int) == 0,
    let b = w[kCGWindowBounds as String] as? [String: CGFloat],
    (b["Height"] ?? 0) > 200,
    let id = w[kCGWindowNumber as String] as? Int
  else { continue }
  print(id)
  exit(0)
}
FileHandle.standardError.write("Deckcode has no window yet\n".data(using: .utf8)!)
exit(1)
