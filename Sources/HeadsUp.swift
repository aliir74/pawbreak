import Cocoa

private func textWidth(_ text: String, _ size: F, _ weight: NSFont.Weight) -> F {
  (text as NSString).size(withAttributes: [.font: font(size, weight)]).width
}

/// Draws text from its left edge and returns where it ends.
@discardableResult
private func leading(
  _ text: String, _ x: F, _ y: F, _ size: F, _ color: Int, _ weight: NSFont.Weight = .bold
) -> F {
  let width = textWidth(text, size, weight)
  label(text, x + width / 2, y, size, color, weight)
  return x + width
}

/// The gold capsule and the two borderless footer actions on the countdown card.
final class CardButton: NSButton {
  enum Symbol { case walk, snooze, skip }
  var symbol = Symbol.walk
  var hovering = false { didSet { needsDisplay = true } }
  override var isFlipped: Bool { true }
  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
  override func resetCursorRects() { addCursorRect(bounds, cursor: .pointingHand) }
  override func updateTrackingAreas() {
    super.updateTrackingAreas()
    trackingAreas.forEach(removeTrackingArea)
    // The panel never activates the app, so hover has to work while another app is in front.
    addTrackingArea(
      NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways], owner: self))
  }
  override func mouseEntered(with event: NSEvent) { hovering = true }
  override func mouseExited(with event: NSEvent) { hovering = false }

  override func draw(_ dirtyRect: NSRect) {
    let w = bounds.width
    let h = bounds.height
    if symbol == .walk {
      pill(0, 2, w, h - 2, (h - 2) / 2, 0xd4932a)
      let face = NSBezierPath(
        roundedRect: NSRect(x: 0, y: isHighlighted ? 1.5 : 0, width: w, height: h - 2),
        xRadius: (h - 2) / 2, yRadius: (h - 2) / 2)
      NSGradient(starting: ink(hovering ? 0xfff0a8 : 0xffe580), ending: ink(0xffd55c))!
        .draw(in: face, angle: 90)
      label(title, w / 2, h / 2 - (isHighlighted ? 0 : 1), 13, 0x1d193d)
      return
    }
    if hovering || isHighlighted {
      pill(5, 4, w - 10, h - 8, 10, 0x393864, isHighlighted ? 1 : 0.75)
    }
    let x = (w - textWidth(title, 12.5, .semibold) - 16) / 2
    let y = h / 2
    ink(hovering ? 0xffd967 : 0x8f97cb).set()
    if symbol == .snooze {
      let clock = NSBezierPath(ovalIn: NSRect(x: x + 0.9, y: y - 4.6, width: 9.2, height: 9.2))
      clock.move(to: NSPoint(x: x + 5.5, y: y - 2.4))
      clock.line(to: NSPoint(x: x + 5.5, y: y + 0.2))
      clock.line(to: NSPoint(x: x + 7.3, y: y + 1.3))
      clock.lineWidth = 1.35
      clock.lineCapStyle = .round
      clock.lineJoinStyle = .round
      clock.stroke()
    } else {
      let arrow = NSBezierPath()
      arrow.move(to: NSPoint(x: x + 1.5, y: y - 3.5))
      arrow.line(to: NSPoint(x: x + 7, y: y))
      arrow.line(to: NSPoint(x: x + 1.5, y: y + 3.5))
      arrow.close()
      arrow.fill()
      NSRect(x: x + 8, y: y - 3.5, width: 1.6, height: 7).fill()
    }
    leading(title, x + 16, y, 12.5, hovering ? 0xffffff : 0xcdd3f4, .semibold)
  }
}

/// The gold time-left bar. The clock ticks once a second, so Core Animation fills in between.
final class DrainBar: NSView {
  let fill = CALayer()
  var reduced = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
  private var shown: Int?

  override init(frame: NSRect) {
    super.init(frame: frame)
    let track = CALayer()
    track.backgroundColor = ink(0x2d2a58).cgColor
    layer = track
    wantsLayer = true
    fill.backgroundColor = ink(0xffd967).cgColor
    fill.anchorPoint = .zero
    track.addSublayer(fill)
  }
  required init?(coder: NSCoder) { nil }

  /// `presented` is the layer as it looks on screen now, mid-animation.
  func show(_ seconds: Int, presented: CALayer?) {
    // The card also refreshes between ticks. Only a new second carries timing.
    guard seconds != shown else { return }
    shown = seconds
    let step = bounds.width / F(WorkClock.warning)
    let width = step * F(seconds)
    let onScreen = presented?.bounds.width ?? width
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    fill.bounds = NSRect(x: 0, y: 0, width: width, height: bounds.height)
    CATransaction.commit()
    guard seconds > 0, !reduced else {
      fill.removeAnimation(forKey: "drain")
      return
    }
    // Drain only this second, then hold. An open menu stops the ticks, and the bar must stop too.
    let drain = CABasicAnimation(keyPath: "bounds.size.width")
    // Start from what is on screen, so an early or late tick never shows as a jump.
    drain.fromValue = abs(onScreen - width) < step ? onScreen : width
    drain.toValue = width - step
    drain.duration = 1
    drain.fillMode = .forwards
    drain.isRemovedOnCompletion = false
    fill.add(drain, forKey: "drain")
  }
}

final class HeadsUp: NSView {
  static let size = NSSize(width: 348, height: 98)
  static let footer: F = 62
  override var isFlipped: Bool { true }
  // Time left drains along the seam.
  let bar = DrainBar(frame: NSRect(x: 1, y: footer - 2, width: size.width - 2, height: 2))
  var seconds = WorkClock.warning {
    didSet {
      needsDisplay = true
      bar.show(seconds, presented: bar.fill.presentation())
    }
  }
  var accessory: Goodie?

  override init(frame: NSRect) {
    super.init(frame: frame)
    addSubview(bar)
  }
  required init?(coder: NSCoder) { nil }

  override func draw(_ dirtyRect: NSRect) {
    let w = bounds.width
    let h = bounds.height
    pill(0, 0, w, h, 20, 0x56528a)
    NSGraphicsContext.saveGraphicsState()
    NSBezierPath(
      roundedRect: bounds.insetBy(dx: 1, dy: 1), xRadius: 19, yRadius: 19
    ).addClip()
    NSGradient(starting: ink(0x25224d), ending: ink(0x1f1c42))!
      .draw(in: NSRect(x: 0, y: 0, width: w, height: Self.footer), angle: 90)
    box(0, Self.footer, w, h - Self.footer, 0x151332)
    box(w / 2 - 0.5, Self.footer + 9, 1, 17, 0x2f2c5b)
    NSGraphicsContext.restoreGraphicsState()
    cat(34, 52, 1.65, true, 1, false, false, accessory: accessory)
    if seconds > 0 {
      let end = leading("Walk in ", 67, 22.5, 16, 0xfff3d7)
      leading("\(seconds)s", end, 22.5, 16, 0xffd967)
    } else {
      leading("Ready to walk?", 67, 22.5, 16, 0xfff3d7)
    }
    leading(
      seconds > 0 ? "Misha is getting ready." : "Finish your thought.", 67, 42, 12, 0xb4bce6,
      .medium)
  }

  static func panel(for target: Breaks) -> NSPanel {
    let frame = NSRect(origin: .zero, size: size)
    let panel = NSPanel(
      contentRect: frame,
      styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    panel.backgroundColor = .clear
    panel.isOpaque = false
    panel.level = .floating
    panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
    panel.hidesOnDeactivate = false
    let view = HeadsUp(frame: frame)
    func add(_ title: String, _ symbol: CardButton.Symbol, _ action: Selector, _ rect: NSRect) {
      let button = CardButton(title: title, target: target, action: action)
      button.symbol = symbol
      button.isBordered = false
      button.frame = rect
      view.addSubview(button)
    }
    let half = size.width / 2
    let tray = size.height - footer
    add(
      "Walk now", .walk, #selector(Breaks.walkNow), NSRect(x: 242, y: 15, width: 90, height: 32))
    add(
      Breaks.snoozeTitle, .snooze, #selector(Breaks.snooze),
      NSRect(x: 0, y: footer, width: half, height: tray))
    add(
      Breaks.skipTitle, .skip, #selector(Breaks.skipTurn),
      NSRect(x: half, y: footer, width: half, height: tray))
    panel.contentView = view
    return panel
  }
}
