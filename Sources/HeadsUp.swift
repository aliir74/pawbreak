import Cocoa

final class HeadsUp: NSView {
  override var isFlipped: Bool { true }
  var seconds = 30 { didSet { needsDisplay = true } }
  var accessory: Goodie?

  override func draw(_ dirtyRect: NSRect) {
    pill(0, 0, 388, 84, 22, 0x56528a)
    pill(1, 1, 386, 82, 21, 0x201d44)
    cat(44, 67, 2.1, true, 1, false, false, accessory: accessory)
    label(seconds > 0 ? "Walk in \(seconds)s" : "Ready to walk?", 166, 30, 19, 0xfff3d7)
    label(
      seconds > 0 ? "Misha is getting ready." : "Finish your thought.", 166, 54, 14, 0xbec5ea,
      .medium)
  }

  static func panel(for target: Breaks) -> NSPanel {
    let panel = NSPanel(
      contentRect: NSRect(x: 0, y: 0, width: 388, height: 84),
      styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    panel.backgroundColor = .clear
    panel.isOpaque = false
    panel.level = .floating
    panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
    panel.hidesOnDeactivate = false
    let view = HeadsUp(frame: NSRect(x: 0, y: 0, width: 388, height: 84))
    let button = TrailButton(title: "Walk now", target: target, action: #selector(Breaks.walkNow))
    button.frame = NSRect(x: 268, y: 21, width: 104, height: 42)
    button.gold = true
    view.addSubview(button)
    panel.contentView = view
    return panel
  }
}
