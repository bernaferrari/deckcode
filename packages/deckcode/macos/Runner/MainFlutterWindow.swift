import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    // Before Flutter reads any saved state.
    Self.migrateFromOldIdentifier()

    let flutterViewController = FlutterViewController.init()
    self.contentViewController = flutterViewController

    // No title bar at all: the app runs to the top edge, the window controls
    // sit in its own top bar, and that bar moves the window.
    self.title = "Deckcode"
    self.titleVisibility = .hidden
    self.titlebarAppearsTransparent = true
    self.styleMask.insert(.fullSizeContentView)
    self.isMovableByWindowBackground = false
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
    registerWindowChannel(flutterViewController)

    super.awakeFromNib()

    for name in [
      NSWindow.didResizeNotification,
      NSWindow.didEndLiveResizeNotification,
      NSWindow.didExitFullScreenNotification,
      NSWindow.didBecomeKeyNotification,
      NSWindow.didResignKeyNotification,
    ] {
      NotificationCenter.default.addObserver(
        forName: name, object: self, queue: .main
      ) { [weak self] _ in self?.placeTrafficLights() }
    }
    placeTrafficLights()
  }

  // MARK: Window controls in the app's own top bar

  /// Where the controls' centre line sits, from the top of the window. Matches
  /// the centre of the app's header row (12 pt inset + a 36 pt row).
  static let trafficLightCentreY: CGFloat = 30
  static let trafficLightLeading: CGFloat = 14

  /// Moves the close, minimise and zoom buttons down into the app's top bar.
  /// AppKit puts them back on every relayout, so this runs again after each.
  func placeTrafficLights() {
    guard
      let close = standardWindowButton(.closeButton),
      let mini = standardWindowButton(.miniaturizeButton),
      let zoom = standardWindowButton(.zoomButton),
      let titlebar = close.superview,
      let container = titlebar.superview
    else { return }
    if styleMask.contains(.fullScreen) { return }

    let buttonHeight = close.frame.height
    let barHeight = Self.trafficLightCentreY * 2
    let spacing = mini.frame.minX - close.frame.minX
    // Only as wide as the three buttons. The titlebar sits above the
    // Flutter view and takes every click that lands on it, so spanning the
    // window it swallowed clicks on the whole top bar (the app drags the
    // window itself from there).
    let width = Self.trafficLightLeading * 2 + spacing * 2 + zoom.frame.width
    container.frame = NSRect(
      x: 0, y: self.frame.height - barHeight, width: width, height: barHeight)
    titlebar.frame = NSRect(x: 0, y: 0, width: width, height: barHeight)

    let y = (barHeight - buttonHeight) / 2
    for (i, button) in [close, mini, zoom].enumerated() {
      button.setFrameOrigin(
        NSPoint(x: Self.trafficLightLeading + CGFloat(i) * spacing, y: y))
    }
  }

  /// `deckcode/window`: lets the Flutter top bar drag and zoom the window.
  private func registerWindowChannel(_ controller: FlutterViewController) {
    let channel = FlutterMethodChannel(
      name: "deckcode/window",
      binaryMessenger: controller.engine.binaryMessenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else { return result(nil) }
      switch call.method {
      case "version":
        result(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString"))
      case "reveal":
        if let path = call.arguments as? String {
          NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
        }
        result(nil)
      case "playCue":
        if let bytes = call.arguments as? FlutterStandardTypedData,
           let sound = NSSound(data: bytes.data) {
          sound.play()
        }
        result(nil)
      case "startDrag":
        if let event = NSApp.currentEvent { self.performDrag(with: event) }
        result(nil)
      case "doubleClick":
        // Do what the user set in System Settings › Desktop & Dock.
        let action =
          UserDefaults.standard.string(forKey: "AppleActionOnDoubleClick")
          ?? "Maximize"
        if action == "Minimize" {
          self.miniaturize(nil)
        } else if action != "None" {
          self.zoom(nil)
        }
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  /// The app used to be `com.example.simpleCmd`. macOS keeps saved state per
  /// bundle identifier, so on the first launch under the new one, copy the
  /// old preferences (sessions, settings, progress) across. Nothing is
  /// overwritten and the old data is left in place.
  private static func migrateFromOldIdentifier() {
    let oldIdentifier = "com.example.simpleCmd"
    let doneKey = "deckcode.migratedFromSimpleCmd"
    let defaults = UserDefaults.standard
    guard !defaults.bool(forKey: doneKey) else { return }
    if let old = defaults.persistentDomain(forName: oldIdentifier) {
      for (key, value) in old where defaults.object(forKey: key) == nil {
        defaults.set(value, forKey: key)
      }
    }
    defaults.set(true, forKey: doneKey)
  }
}
