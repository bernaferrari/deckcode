import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController.init()
    self.contentViewController = flutterViewController

    // A quiet title bar in the sidebar's colour: no title text, just the
    // window controls, so the app reads as one surface.
    self.title = "Deckcode"
    self.titleVisibility = .hidden
    self.titlebarAppearsTransparent = true
    self.appearance = NSAppearance(named: .darkAqua)
    self.backgroundColor = NSColor(
      red: 10.0 / 255.0,
      green: 22.0 / 255.0,
      blue: 17.0 / 255.0,
      alpha: 1.0
    )
    self.minSize = NSSize(width: 1040, height: 720)

    let targetSize = NSSize(width: 1360, height: 860)
    if let screenFrame = NSScreen.main?.visibleFrame {
      let originX = screenFrame.midX - targetSize.width / 2
      let originY = screenFrame.midY - targetSize.height / 2
      self.setFrame(
        NSRect(origin: NSPoint(x: originX, y: originY), size: targetSize),
        display: true
      )
    } else {
      self.setContentSize(targetSize)
    }

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }
}
