import Cocoa

final class TrailButton: NSButton {
  var gold = false
  var selected = false
  var textSize: F = 14
  override func resetCursorRects() {
    if isEnabled { addCursorRect(bounds, cursor: .pointingHand) }
  }
  override func draw(_ dirtyRect: NSRect) {
    let color = gold ? 0xffd967 : selected ? 0x97ebd5 : 0x393864
    pill(0, 0, bounds.width, bounds.height, 10, color, isEnabled ? 1 : 0.48)
    let text = !isEnabled ? 0xaaaacd : gold || selected ? 0x1b1c42 : 0xeeeaff
    label(title, bounds.midX, bounds.midY, textSize, text)
    if isHighlighted { pill(0, 0, bounds.width, bounds.height, 10, 0x100e26, 0.22) }
  }
}

enum BookPage { case shop, journal }

final class TrailBook: NSView {
  override var isFlipped: Bool { true }
  private let choose: (Goodie) -> Void
  private let clear: () -> Void
  private(set) var page: BookPage = .shop
  private var progress = Progress()
  private var week: [(date: Date, day: WalkDay)] = []

  init(choose: @escaping (Goodie) -> Void, clear: @escaping () -> Void) {
    self.choose = choose
    self.clear = clear
    super.init(frame: NSRect(x: 0, y: 0, width: 640, height: 534))
  }
  required init?(coder: NSCoder) { fatalError() }

  @discardableResult
  private func button(_ title: String, _ rect: NSRect, _ selector: Selector) -> TrailButton {
    let b = TrailButton(title: title, target: self, action: selector)
    b.frame = rect
    b.setAccessibilityLabel(title)
    addSubview(b)
    return b
  }

  func display(_ newPage: BookPage, progress: Progress, today: Date) {
    self.progress = progress
    page = newPage
    week = progress.week(ending: today)
    for child in subviews { child.removeFromSuperview() }
    for (i, title) in ["Trail shop", "Walk journal"].enumerated() {
      let b = button(
        title, NSRect(x: 24 + 300 * i, y: 89, width: 292, height: 38), #selector(switchPage(_:)))
      b.tag = i
      b.selected = (i == 0) == (page == .shop)
      b.setAccessibilityValue(b.selected ? "Selected" : "")
    }
    setAccessibilityLabel("Trail shop")
    switch page {
    case .shop:
      for (i, item) in Goodie.allCases.enumerated() {
        let card = cardFrame(i)
        let owned = progress.owns(item)
        let title =
          progress.equipped(item)
          ? "Remove"
          : owned
            ? "Equip"
            : progress.gems >= item.price
              ? "Buy for \(item.price) gems" : "Need \(item.price - progress.gems) more"
        let b = button(
          title, NSRect(x: card.minX + 108, y: card.minY + 79, width: 160, height: 36),
          #selector(selectItem(_:)))
        b.tag = i
        b.identifier = NSUserInterfaceItemIdentifier(item.rawValue)
        b.isEnabled = owned || progress.gems >= item.price
        b.gold = !owned && b.isEnabled
        b.setAccessibilityLabel("\(item.title), \(title)")
      }
    case .journal:
      button(
        "Clear journal…", NSRect(x: 480, y: 478, width: 136, height: 34), #selector(clearTapped)
      )
      .isEnabled = week.contains { $0.day != WalkDay() }
      setAccessibilityLabel(
        week.map { row in
          let d = row.day
          return
            "\(row.date.formatted(date:.abbreviated,time:.omitted)), \(d.finished) finished, \(d.manual) manual, \(d.skipped) skipped, \(d.early) ended early, \(d.away) away"
        }.joined(separator: ". "))
    }
    needsDisplay = true
  }

  @objc private func switchPage(_ sender: NSButton) {
    display(sender.tag == 0 ? .shop : .journal, progress: progress, today: Date())
  }
  @objc private func selectItem(_ sender: NSButton) { choose(Goodie.allCases[sender.tag]) }
  @objc private func clearTapped() { clear() }

  private func cardFrame(_ i: Int) -> NSRect {
    NSRect(x: 24 + (i % 2) * 300, y: 174 + (i / 2) * 151, width: 292, height: 140)
  }

  override func draw(_ dirtyRect: NSRect) {
    box(0, 0, bounds.width, bounds.height, 0x181735)
    cat(60, 71, 2.15, false, 0.5, false, false, accessory: progress.accessory)
    cat(119, 71, 2.1, true, 1, false, false, accessory: progress.accessory)
    label("PawBreak", 239, 41, 29, 0xfff5d9, .heavy)
    pill(453, 22, 163, 42, 16, 0x313052)
    gem(479, 43, 2.3)
    label("\(progress.gems) gems", 550, 43, 17, 0xffdf71)
    if page == .shop { drawShop() } else { drawJournal() }
  }

  private func drawShop() {
    label("Buy once. Mix one accessory with one sky on any trail.", 320, 151, 14, 0xc2c4e7, .medium)
    for (i, item) in Goodie.allCases.enumerated() {
      let r = cardFrame(i)
      let active = progress.equipped(item)
      pill(r.minX, r.minY, r.width, r.height, 17, active ? 0x86dfcd : 0x383859)
      pill(r.minX + 1, r.minY + 1, r.width - 2, r.height - 2, 16, 0x252449)
      let x = r.minX + 54
      let y = r.minY + 67
      if item.scenery {
        NSGraphicsContext.saveGraphicsState()
        let t = NSAffineTransform()
        t.translateX(by: x - 42, yBy: y - 43)
        t.concat()
        let path = NSBezierPath(
          roundedRect: NSRect(x: 0, y: 0, width: 84, height: 86), xRadius: 11, yRadius: 11)
        path.addClip()
        NSGradient(starting: ink(0x101036), ending: ink(0x7463c7))!.draw(in: path, angle: 90)
        skyEffect(item, width: 84, height: 100)
        for j in 0..<10 {
          let h = F(6 + (j * 7) % 19)
          box(F(j * 9), 86 - h, 9, h, 0x141435)
        }
        NSGraphicsContext.restoreGraphicsState()
      } else {
        cat(x, y + 32, 3.1, i == 0, 0.8, false, false, accessory: item)
      }
      let mid = r.minX + 188
      label(item.title, mid, r.minY + 34, 19, 0xfff5df)
      let status = active ? "Equipped" : progress.owns(item) ? "Owned" : "\(item.price) gems"
      label(status, mid, r.minY + 58, 14, active ? 0x96edcc : 0xbdbde0, .medium)
    }
    label("Each completed walk earns 5 gems.", 320, 499, 14, 0xbcbde2, .medium)
  }

  private func drawJournal() {
    let total = week.reduce(0) { $0 + $1.day.finished }
    label(
      "Last 7 days   ·   \(total) \(total == 1 ? "walk" : "walks")   ·   \(total * 5) min timed",
      320, 159, 20, 0xffe28a)
    let headers = ["Day", "Finished", "Manual", "Skipped", "Early", "Away"]
    let columns: [F] = [85, 207, 314, 400, 484, 568]
    for (i, text) in headers.enumerated() { label(text, columns[i], 199, 14, 0xc2c4e7) }
    let format = DateFormatter()
    format.setLocalizedDateFormatFromTemplate("EEEd")
    let peak = max(1, week.map { $0.day.finished }.max() ?? 1)
    for (i, row) in week.enumerated() {
      let d = row.day
      let y = F(232 + 35 * i)
      let today = i == 6
      pill(24, y - 16, 592, 32, 8, today ? 0x343663 : 0x222242)
      label(today ? "Today" : format.string(from: row.date), 85, y, 14, today ? 0x98eccf : 0xeae8ff)
      if d.finished > 0 {
        pill(150, y - 3, 74 * F(d.finished) / F(peak), 6, 3, 0x98eccf)
      }
      label(String(d.finished), 245, y, 14, 0x98eccf)
      for (j, n) in [d.manual, d.skipped, d.early, d.away].enumerated() {
        label(n == 0 ? "·" : String(n), columns[j + 2], y, 14, 0xdad9f0)
      }
    }
    label(
      "Finished includes manual walks. Early means stopped early.", 241, 484, 13, 0xc2c4e7, .medium)
    label(
      "Away counts idle breaks. Only finished timers earn gems.", 241, 505, 13, 0xc2c4e7, .medium)
  }
}
