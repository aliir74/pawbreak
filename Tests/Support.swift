import Cocoa
import ObjectiveC

@testable import PawBreak

/// Stands in for the shared application. Tests drive the real code, but nothing takes focus,
/// blocks on an alert or quits.
final class QuietApp: NSApplication {
  static var quiet: QuietApp { shared as! QuietApp }
  var log = [String]()
  var alertResponse = NSApplication.ModalResponse.alertFirstButtonReturn

  override func activate(ignoringOtherApps flag: Bool) { log.append("activate") }
  override func terminate(_ sender: Any?) { log.append("terminate") }
  override func run() { log.append("run") }
  override func runModal(for window: NSWindow) -> NSApplication.ModalResponse {
    log.append("alert")
    return alertResponse
  }
  func takeLog() -> [String] {
    defer { log = [] }
    return log
  }
}

/// Records windows that would come to the front and keeps them off screen.
enum Fronted {
  static var windows = [NSWindow]()

  static func intercept() {
    let regardless: @convention(block) (NSWindow) -> Void = { windows.append($0) }
    let key: @convention(block) (NSWindow, Any?) -> Void = { window, _ in windows.append(window) }
    for (selector, block) in [
      (#selector(NSWindow.orderFrontRegardless), regardless as Any),
      (#selector(NSWindow.makeKeyAndOrderFront(_:)), key as Any),
    ] {
      method_setImplementation(
        class_getInstanceMethod(NSWindow.self, selector)!, imp_implementationWithBlock(block))
    }
  }
}

private let suiteName = "PawBreak.tests.\(UUID().uuidString)"

/// Points the app at empty settings that belong to this run only.
func useFreshStore() {
  store = UserDefaults(suiteName: suiteName)!
  store.removePersistentDomain(forName: suiteName)
}

private func bitmap(_ view: NSView) -> NSBitmapImageRep {
  let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
  // The buffer starts with whatever was in memory, which a transparent view leaves in place.
  memset(rep.bitmapData!, 0, rep.bytesPerPlane)
  view.cacheDisplay(in: view.bounds, to: rep)
  return rep
}

/// The view's pixels, for telling two states apart.
func render(_ view: NSView) -> Data {
  let rep = bitmap(view)
  return Data(bytes: rep.bitmapData!, count: rep.bytesPerPlane)
}

func snapshot(_ view: NSView, _ file: String) {
  try! bitmap(view).representation(using: .png, properties: [:])!.write(
    to: URL(fileURLWithPath: file + ".png"))
}
