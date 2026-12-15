import Cocoa
import IOKit.pwr_mgt

let app = NSApplication.shared
#if UITEST
  let test = true
#else
  let test = false
#endif
let store = UserDefaults.standard
let nickname = test ? "" : String((store.string(forKey: "Nickname") ?? "").prefix(9))
enum Stage { case work, invite, walk, celebrate }
let quests = [
  (
    nickname.isEmpty ? "We need a human!" : "\(nickname), we need a human!",
    "Take us on a lap of the office. Find something that purrs.",
    "A printer counts. We’re generous."
  ),
  (
    "The water bowl is empty!", "Take the scenic route to refill your water.",
    "Misha insists on room service."
  ),
  (
    "Operation Sunbeam", "Walk to a window and scout the best spot for a nap.",
    "Hermes wants a corner office."
  ),
  (
    "The hunt for boxes", "See how many boxes you can spot on a five-minute walk.",
    "If we fit, we sit."
  ),
  (
    "The floor is lava!", "Take a different route around the office today.",
    "Fine. The floor is carpet."
  ),
  (
    "One small step for cats…", "Stand up and take us on a five-minute orbit of the office.",
    "Two cats. Eight paws. One human."
  ),
]
class Overlay: NSView {
  override var isFlipped: Bool { true }
  var reply: String?
  var speaker = 0
  var zone = 0, stage = Stage.invite, count = 0, quest = 0, left = 300
  override func draw(_ r: NSRect) {
    let s = min(bounds.height / 900, bounds.width / 950)
    let w = bounds.width / s
    let tr = NSAffineTransform()
    tr.translateX(by: 0, yBy: bounds.height - 900 * s)
    tr.scale(by: s)
    tr.concat()
    let x = w / 2
    let q = quests[quest]
    pill(35, 32, 229, 48, 24, 0x10152f, 0.65)
    sprite(
      ["...Y...", "..YYY..", ".YYYYY.", "..YYY..", ".YYYYY.", "YYYYYYY", "...B..."], 56, 42, 4,
      ["Y": 0x79e5b8, "B": 0xffb16d])
    label(zones[zone], 168, 56, 20)
    pill(w - 173, 32, 138, 48, 24, 0x10152f, 0.65)
    gem(w - 140, 56, 3.5)
    label(String(count * 5 + (stage == .walk ? (300 - left) / 60 : 0)), w - 86, 56, 23, 0xffe89d)
    func heading(_ text: String, _ size: F) {
      label(text, x, 230, size, 0x251641, .heavy)
      label(text, x, 225, size, 0xfff8e5, .heavy)
    }
    switch stage {
    case .invite:
      label(
        "✦    TRAIL  " + String(format: "%02d", zone + 1) + "    ✦", x, 143, 19, 0xffdb75, .heavy)
      heading(
        q.0,
        min(
          62,
          795 / max(1, (q.0 as NSString).size(withAttributes: [.font: font(62, .heavy)]).width) * 62
        ))
      label(q.1, x, 303, 25, 0xffffff, .medium)
      pill(x - 174, 367, 348, 68, 21, 0x663651)
      pill(x - 174, 360, 348, 68, 21, 0xffb938)
      pill(x - 174, 358, 348, 63, 21, 0xffdf70)
      label("Start a 5-minute walk   →", x, 390, 24, 0x271a3a, .heavy)
      pill(x - 195, 526, 390, 53, 18, 0xfff5db)
      let tip = x + (speaker == 0 ? -88 : 78)
      box(tip, 576, 18, 9, 0xfff5db)
      box(tip, 584, 9, 7, 0xfff5db)
      label(reply ?? q.2, x, 552, 19, 0x312442, .bold)
    case .walk:
      label("HERMES  +  MISHA    /    ON THE TRAIL", x, 137, 18, 0xffe394, .heavy)
      label(String(format: "%02d:%02d", left / 60, left % 60), x, 230, 110, 0xfffbeb, .bold, true)
      label("Go at your own pace. Stop if it hurts more.", x, 327, 23, 0xffffff, .medium)
      for i in 0..<5 { gem(x + F(i - 2) * 56, 397, 5, i < (300 - left) / 60) }
    case .celebrate:
      label("✦    TRAIL COMPLETE    ✦", x, 144, 19, 0xffdb75, .heavy)
      heading(nickname.isEmpty ? "High paws!" : "High paws, \(nickname)!", 66)
      label("You unlocked " + zones[(zone + 1) % zones.count] + " for your next walk.", x, 310, 25)
      for i in 0..<5 { gem(x + F(i - 2) * 59, 398, 6) }
      label("+5 gems", x, 466, 24, 0xffe699)
    case .work: break
    }
  }
}
class Action: NSButton {
  override func resetCursorRects() { addCursorRect(bounds, cursor: .pointingHand) }
  override func draw(_ dirtyRect: NSRect) {
    if identifier?.rawValue.hasPrefix("pet") == true { return }
    if identifier?.rawValue == "go" {
      if isHighlighted { pill(0, 0, bounds.width, bounds.height, 20, 0x7c3a16, 0.2) }
    } else {
      pill(
        0, 0, bounds.width, bounds.height, bounds.height / 2, 0x161334, isHighlighted ? 0.95 : 0.52)
      label(title, bounds.midX, bounds.midY, bounds.height * 0.46, 0xffffff, .medium)
    }
  }
}
/// Seconds since the last keyboard, mouse or trackpad event.
func inputIdleSeconds() -> Double {
  CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: ~0)!)
}
/// True while an app keeps the display awake, which browsers and players do during video playback.
func videoPlaying() -> Bool {
  var status: Unmanaged<CFDictionary>?
  guard IOPMCopyAssertionsStatus(&status) == kIOReturnSuccess,
    let dict = status?.takeRetainedValue() as? [String: Any]
  else { return false }
  return ["PreventUserIdleDisplaySleep", "NoDisplaySleepAssertion"].contains {
    (dict[$0] as? Int ?? 0) > 0
  }
}
class Breaks: NSObject {
  let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
  let pauseItem = NSMenuItem(title: "Pause reminders", action: #selector(toggle), keyEquivalent: "")
  let scoreItem = NSMenuItem()
  let nudgeItem = NSMenuItem(
    title: "Nudge my Apple Watch when a walk ends", action: #selector(toggleNudge),
    keyEquivalent: "")
  var nudge: Nudger = makeNudge()
  var nudging = !test && store.bool(forKey: "WatchNudge")
  var count = test ? 0 : store.integer(forKey: "trails")
  var stage = Stage.work, paused = false, remaining = 1200, zone = 0, quest = 0
  var windows = [NSPanel](), actors = [Actors](), overlays = [Overlay]()
  var end = Date(), animation: Timer?
  let reduced = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
  let duration: Double = test ? 6 : 300
  var started = ProcessInfo.processInfo.systemUptime
  /// After this much time without input, the work timer stops counting.
  let idleLimit: Double = 60
  var idleSeconds = inputIdleSeconds, watching = videoPlaying
  var away = false
  func setup() {
    item.button?.toolTip = "PawBreak"
    let m = NSMenu()
    for entry in [
      scoreItem, NSMenuItem.separator(),
      NSMenuItem(title: "Take a walk now", action: #selector(invite), keyEquivalent: ""), pauseItem,
      nudgeItem,
      NSMenuItem(title: "Quit PawBreak", action: #selector(quit), keyEquivalent: ""),
    ] {
      entry.target = self
      m.addItem(entry)
    }
    item.menu = m
    item.button?.image = NSImage(
      systemSymbolName: "figure.walk", accessibilityDescription: "Walk break")
    if nudging && nudge.ready { nudge.cancel() }
    update()
    Timer.scheduledTimer(withTimeInterval: test ? 0.1 : 1, repeats: true) { _ in self.tick() }
    NotificationCenter.default.addObserver(
      self, selector: #selector(refresh), name: NSApplication.didChangeScreenParametersNotification,
      object: nil)
  }
  @objc func refresh() { if stage != .work { show() } }
  func update() {
    let symbol = stage == .invite ? " 🐾" : stage == .celebrate ? " +5" : " \((remaining+59)/60)m"
    item.button?.title = paused ? " Ⅱ" : stage == .work && away ? " 💤" : symbol
    pauseItem.title = paused ? "Resume reminders" : "Pause reminders"
    nudgeItem.state = nudging ? .on : .off
    scoreItem.title = "\(count*5) gems   ·   \(zones[count%zones.count])"
  }
  func tick() {
    if paused { return }
    switch stage {
    case .work:
      let idle = idleSeconds()
      if idle >= idleLimit && !watching() {
        // Away from the Mac: stop counting. Five minutes away is a break already taken.
        if idle >= 300 { remaining = 1200 }
        away = true
        update()
        return
      }
      away = false
      remaining -= 1
      if remaining <= 0 { invite() }
    case .invite: return
    case .walk:
      remaining = max(0, min(300, Int(ceil(end.timeIntervalSinceNow * 300 / duration))))
      if remaining == 0 {
        count += 1
        if !test { store.set(count, forKey: "trails") }
        if nudging { nudge.finish() }
        stage = .celebrate
        end = Date().addingTimeInterval(test ? 3.5 : 5)
        show()
      } else {
        for o in overlays {
          o.left = remaining
          o.needsDisplay = true
        }
        if reduced { animate() }
      }
    case .celebrate: if Date() >= end { skip() }
    }
    update()
  }
  func hide() {
    animation?.invalidate()
    animation = nil
    for w in windows { w.orderOut(nil) }
    windows = []
    actors = []
    overlays = []
  }
  @objc func skip() {
    if stage == .walk { nudge.cancel() }
    hide()
    stage = .work
    remaining = 1200
    update()
  }
  @objc func confirmExit(_ sender: Action) {
    sender.title = "End this break now"
    sender.action = #selector(skip)
    sender.needsDisplay = true
  }
  @objc func toggle() {
    paused.toggle()
    skip()
  }
  @objc func quit() {
    if stage == .walk { nudge.cancel() }
    app.terminate(nil)
  }
  @objc func toggleNudge() {
    if nudging {
      nudging = false
      nudge.cancel()
    } else {
      nudge.enable { ok in
        self.nudging = ok
        if !ok {
          app.activate(ignoringOtherApps: true)
          let alert = NSAlert()
          alert.messageText = "PawBreak can’t reach Reminders"
          alert.informativeText =
            "Allow PawBreak in System Settings › Privacy & Security › Reminders, then turn the nudge on again."
          alert.runModal()
        }
        if !test { store.set(self.nudging, forKey: "WatchNudge") }
        self.update()
      }
      return
    }
    if !test { store.set(nudging, forKey: "WatchNudge") }
    update()
  }
  @objc func invite() {
    guard stage == .work else { return }
    paused = false
    zone = count % zones.count
    quest = zone
    stage = .invite
    show()
  }
  @objc func start() {
    guard stage == .invite else { return }
    remaining = 300
    end = Date().addingTimeInterval(duration)
    stage = .walk
    if nudging { nudge.start(until: end) }
    show()
  }
  var taps = [0, 0]
  @objc func pet(_ sender: Action) {
    guard stage == .invite else { return }
    let i = sender.identifier?.rawValue == "pet0" ? 0 : 1
    let jokes = [
      [
        "I’ve been training. Mostly naps.", "My step count is classified.",
        "You walk. I’ll supervise.",
      ], ["I packed one snack. I ate it.", "Are we there yet?", "My paws are ready. All four."],
    ]
    for a in actors {
      a.petTime = a.time
      a.petIndex = i
      a.needsDisplay = true
    }
    for o in overlays {
      o.reply = jokes[i][taps[i] % 3]
      o.speaker = i
      o.needsDisplay = true
    }
    taps[i] += 1
  }
  func animate() {
    let t = ProcessInfo.processInfo.systemUptime - started
    for a in actors {
      a.time = reduced ? 0 : t
      a.progress = max(0, min(1, 1 - end.timeIntervalSinceNow / duration))
      let h = a.bounds.height
      a.setNeedsDisplay(
        stage == .celebrate
          ? a.bounds : NSRect(x: 0, y: h * 0.44, width: a.bounds.width, height: h * 0.49))
    }
  }
  func show() {
    hide()
    update()
    for screen in NSScreen.screens {
      if test
        && CGDisplayIsBuiltin(
          (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as! NSNumber)
            .uint32Value) == 0
      {
        continue
      }
      let w = NSPanel(
        contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel],
        backing: .buffered, defer: false)
      w.hidesOnDeactivate = false
      w.level = .screenSaver
      w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
      let frame = NSRect(origin: .zero, size: screen.frame.size)
      let root = NSView(frame: frame)
      w.contentView = root
      root.wantsLayer = true
      let bg = Backdrop(frame: frame)
      bg.zone = zone
      let o = Overlay(frame: frame)
      o.stage = stage
      o.zone = zone
      o.count = count
      o.quest = quest
      o.left = remaining
      let a = Actors(frame: frame)
      a.walking = stage == .walk
      a.happy = stage == .celebrate
      for v in [bg as NSView, a, o] {
        v.wantsLayer = true
        root.addSubview(v)
      }
      actors.append(a)
      overlays.append(o)
      let s = min(frame.height / 900, frame.width / 950)
      func button(_ name: String, _ y: F, _ width: F, _ height: F, _ action: Selector, _ id: String)
      {
        let b = Action(title: name, target: self, action: action)
        b.identifier = NSUserInterfaceItemIdentifier(id)
        b.isBordered = false
        b.setAccessibilityLabel(name)
        b.frame = NSRect(
          x: frame.midX - width * s / 2, y: (900 - y - height / 2) * s, width: width * s,
          height: height * s)
        root.addSubview(b)
      }
      if stage == .invite {
        button("Start a 5-minute walk", 395, 348, 76, #selector(start), "go")
        for i in 0...1 {
          button(i == 0 ? "Pet Hermes" : "Pet Misha", 696, 156, 184, #selector(pet(_:)), "pet\(i)")
          root.subviews.last!.frame.origin.x += (i == 0 ? -82 : 82) * s
        }
        button("I can’t walk right now", 473, 222, 36, #selector(confirmExit(_:)), "exit")
      } else if stage == .walk {
        button("End break early", 476, 183, 38, #selector(skip), "exit")
      }
      windows.append(w)
      w.orderFrontRegardless()
    }
    started = ProcessInfo.processInfo.systemUptime
    animate()
    if !reduced {
      animation = Timer.scheduledTimer(withTimeInterval: 1 / 15.0, repeats: true) { [weak self] _ in
        self?.animate()
      }
    }
  }
}
