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
enum Stage { case work, invite, walk, returning, celebrate }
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
  var zone = 0, stage = Stage.invite, balance = 0, quest = 0, left = 300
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
    label(String(balance + (stage == .walk ? (300 - left) / 60 : 0)), w - 86, 56, 23, 0xffe89d)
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
    case .work, .returning: break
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
  CGEventSource.secondsSinceLastEventType(
    .combinedSessionState, eventType: CGEventType(rawValue: ~0)!)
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
  var progress = test ? Progress() : Progress.load(from: store)
  var clock = WorkClock()
  var stage = Stage.work, paused = false, zone = 0, quest = 0
  var remaining = 300
  static let invitationTimeout: TimeInterval = 3 * 60
  var manual = false
  var holdUntil: Date?
  var meetingMonitor: MeetingMonitor?
  var protectMeetings = test || (store.object(forKey: "meetingProtection") as? Bool ?? true)
  var meetingDetected: () -> Bool = { false }
  let meetingItem = NSMenuItem(
    title: "Hold reminders during meetings", action: #selector(toggleMeetings), keyEquivalent: "")
  var warning: NSPanel?
  var bookWindow: NSWindow?
  lazy var book = TrailBook(
    choose: { [weak self] item in self?.buyOrEquip(item) },
    clear: { [weak self] in self?.clearJournal() })
  var windows = [NSPanel](), actors = [Actors](), overlays = [Overlay]()
  var end = Date(), animation: Timer?
  private(set) var invitationTimer: Timer?

  private(set) var invitationActivity: NSObjectProtocol?

  // The work clock can stall in AppKit tracking mode. Give the invitation
  // its own deadline that also fires while the user is tracking a menu.
  private func armInvitation() {
    invitationTimer?.invalidate()
    if invitationActivity == nil {
      invitationActivity = ProcessInfo.processInfo.beginActivity(
        options: .userInitiatedAllowingIdleSystemSleep, reason: "Dismiss the walk invitation on time")
    }
    end = Date().addingTimeInterval(Self.invitationTimeout)
    let timer = Timer(fire: end, interval: 0, repeats: false) { [weak self] timer in
      guard let self, self.stage == .invite, self.invitationTimer === timer else { return }
      self.checkInvitation(meeting: self.inMeeting(), expired: true)
    }
    invitationTimer = timer
    RunLoop.main.add(timer, forMode: .common)
  }

  private func checkInvitation(meeting: Bool, expired: Bool) {
    if meeting || watching() { clock.notePassiveWork(at: Date()) }
    if meeting && !manual {
      hide()
      stage = .work
      clock.hold()
      update()
    } else if expired {
      skipTurn()
    }
  }
  let reduced = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
  let duration: Double = test ? 6 : 300
  var started = ProcessInfo.processInfo.systemUptime
  var idleSeconds = inputIdleSeconds, watching = videoPlaying

  func setup() {
    if test { item.isVisible = false }
    progress.prune(at: Date())
    saveProgress()
    configureMonitor()
    let m = NSMenu()
    let halfHour = NSMenuItem(
      title: "Meeting for 30 minutes", action: #selector(holdMeeting(_:)), keyEquivalent: "")
    halfHour.tag = 30
    let hour = NSMenuItem(
      title: "Meeting for 1 hour", action: #selector(holdMeeting(_:)), keyEquivalent: "")
    hour.tag = 60
    for entry in [
      scoreItem,
      NSMenuItem(title: "Trail shop…", action: #selector(shop), keyEquivalent: ""),
      NSMenuItem(title: "Walk journal…", action: #selector(journal), keyEquivalent: ""),
      NSMenuItem.separator(),
      NSMenuItem(title: "Take a walk now", action: #selector(invite), keyEquivalent: ""), pauseItem,
      halfHour, hour, meetingItem, NSMenuItem.separator(), nudgeItem, NSMenuItem.separator(),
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
    if !test {
      Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in self.tick() }
      NotificationCenter.default.addObserver(
        self, selector: #selector(refresh),
        name: NSApplication.didChangeScreenParametersNotification,
        object: nil)
      NotificationCenter.default.addObserver(
        self, selector: #selector(newDay), name: .NSCalendarDayChanged, object: nil)
    }
  }

  func configureMonitor() {
    guard !test else { return }
    meetingMonitor = protectMeetings ? MeetingMonitor() : nil
    meetingDetected = { [weak self] in self?.meetingMonitor?.active ?? false }
  }
  @objc func holdMeeting(_ sender: NSMenuItem) {
    guard stage == .work || stage == .invite else { return }
    holdUntil = Date().addingTimeInterval(TimeInterval(sender.tag * 60))
    paused = false
    if stage == .invite {
      hide()
      stage = .work
    }
    clock.hold()
    update()
  }
  @objc func toggleMeetings() {
    protectMeetings.toggle()
    if !test { store.set(protectMeetings, forKey: "meetingProtection") }
    configureMonitor()
    update()
  }
  @objc func refresh() {
    switch stage {
    case .work: updateWarning()
    case .returning: break
    default: show()
    }
  }

  func update() {
    let symbol: String
    switch stage {
    case .work:
      if paused {
        symbol = "Ⅱ"
      } else if clock.held {
        symbol = "🎙"
      } else if clock.away {
        symbol = "💤"
      } else if let seconds = clock.warningSeconds {
        symbol = seconds == 0 ? "🐾" : "\(seconds)s"
      } else {
        symbol = "\((clock.remaining+59)/60)m"
      }
    case .invite: symbol = "🐾"
    case .walk: symbol = "\((remaining+59)/60)m"
    case .celebrate, .returning: symbol = "+5"
    }
    item.button?.title = " " + symbol
    let held = stage == .work && clock.held
    item.button?.toolTip =
      held ? "PawBreak will resume after your meeting" : "PawBreak"
    pauseItem.title =
      holdUntil != nil ? "End timed meeting" : paused ? "Resume reminders" : "Pause reminders"
    nudgeItem.state = nudging ? .on : .off
    meetingItem.state = protectMeetings ? .on : .off
    if let holdUntil {
      scoreItem.title = "Meeting until " + holdUntil.formatted(date: .omitted, time: .shortened)
      item.button?.toolTip = scoreItem.title
    } else {
      scoreItem.title =
        held
        ? "On hold · Meeting detected"
        : "\(progress.gems) gems   ·   \(zones[progress.trails%zones.count])"
    }
    updateWarning()
  }

  @objc func validateMenuItem(_ item: NSMenuItem) -> Bool {
    switch item.action {
    case #selector(holdMeeting(_:)): return stage == .work || stage == .invite
    case #selector(invite): return stage == .work
    default: return true
    }
  }

  func updateWarning() {
    guard !paused, stage == .work, let seconds = clock.warningSeconds,
      let screen = NSScreen.main
    else {
      warning?.orderOut(nil)
      warning = nil
      return
    }
    let panel = warning ?? HeadsUp.panel(for: self)
    warning = panel
    let view = panel.contentView as! HeadsUp
    view.accessory = progress.accessory
    view.seconds = seconds
    panel.setFrameOrigin(
      NSPoint(
        x: screen.visibleFrame.midX - panel.frame.width / 2,
        y: screen.visibleFrame.maxY - panel.frame.height - 14))
    if !test && !panel.isVisible { panel.orderFrontRegardless() }
  }

  private func inMeeting() -> Bool {
    if let until = holdUntil, Date() >= until { holdUntil = nil }
    return holdUntil != nil || (protectMeetings && meetingDetected())
  }

  func tick() {
    if paused { return }
    let meeting = inMeeting()
    switch stage {
    case .work:
      let idle = idleSeconds()
      switch clock.tick(at: Date(), idle: idle, video: watching(), meeting: meeting) {
      case .invite: beginWalk(manual: false)
      case .naturalBreak: record(\.away)
      case .none: break
      }
    case .invite:
      checkInvitation(meeting: meeting, expired: Date() >= end)
      return
    case .walk:
      remaining = max(0, min(300, Int(ceil(end.timeIntervalSinceNow * 300 / duration))))
      if remaining == 0 {
        record(manual ? \.manual : \.scheduled)
        if nudging { nudge.finish() }
        hide()
        stage = .returning
        if !meeting && idleSeconds() < 2 { celebrate() }
      } else {
        for o in overlays {
          o.left = remaining
          o.needsDisplay = true
        }
        if reduced { animate() }
      }
    case .returning:
      if !meeting && idleSeconds() < 2 { celebrate() }
    case .celebrate: if meeting || Date() >= end { skip() }
    }
    update()
  }

  func celebrate() {
    stage = .celebrate
    end = Date().addingTimeInterval(test ? 3.5 : 5)
    show()
  }
  @objc func newDay() {
    progress.prune(at: Date())
    saveProgress()
  }
  func record(_ event: WritableKeyPath<WalkDay, Int>) {
    progress.record(event, at: Date())
    saveProgress()
  }
  func saveProgress() {
    if !test { progress.save(to: store) }
    if bookWindow != nil { book.display(book.page, progress: progress, today: Date()) }
  }
  func buyOrEquip(_ item: Goodie) {
    progress.choose(item)
    saveProgress()
    update()
  }
  func clearJournal() {
    let alert = NSAlert()
    alert.messageText = "Clear the last seven days?"
    alert.informativeText = "Your gems, purchases and trail progress will stay."
    alert.addButton(withTitle: "Cancel")
    alert.addButton(withTitle: "Clear journal")
    if alert.runModal() == .alertSecondButtonReturn {
      progress.clearJournal()
      saveProgress()
    }
  }

  @objc func shop() { openBook(.shop) }
  @objc func journal() { openBook(.journal) }
  func openBook(_ page: BookPage) {
    if stage == .returning || stage == .celebrate { skip() }
    if bookWindow == nil {
      let window = NSWindow(
        contentRect: book.bounds, styleMask: [.titled, .closable, .miniaturizable],
        backing: .buffered, defer: false)
      window.title = "PawBreak"
      window.isReleasedWhenClosed = false
      window.appearance = NSAppearance(named: .darkAqua)
      window.contentView = book
      window.center()
      bookWindow = window
    }
    book.display(page, progress: progress, today: Date())
    if !test {
      app.activate(ignoringOtherApps: true)
      bookWindow?.makeKeyAndOrderFront(nil)
    }
  }
  func hide(keepingInvitation: Bool = false) {
    if !keepingInvitation {
      invitationTimer?.invalidate()
      invitationTimer = nil
      if let invitationActivity {
        ProcessInfo.processInfo.endActivity(invitationActivity)
        self.invitationActivity = nil
      }
    }
    animation?.invalidate()
    animation = nil
    for w in windows { w.orderOut(nil) }
    windows = []
    actors = []
    overlays = []
  }
  static let snoozeTitle = "Snooze \(WorkClock.snoozeMinutes) min"
  static let skipTitle = "Skip this turn"
  var canPostpone: Bool { stage == .invite || (stage == .work && warning != nil) }

  @objc func snooze() {
    guard canPostpone else { return }
    hide()
    stage = .work
    clock.snooze()
    update()
  }

  @objc func skipTurn() {
    guard canPostpone else { return }
    record(\.skipped)
    skip()
  }
  @objc func skip() {
    if stage == .walk {
      nudge.cancel()
      record(\.early)
    }
    hide()
    stage = .work
    clock.restartInterval()
    update()
  }
  @objc func toggle() {
    if holdUntil != nil {
      holdUntil = nil
      tick()
      return
    }
    paused.toggle()
    skip()
  }
  @objc func quit() {
    if stage == .walk {
      nudge.cancel()
      record(\.early)
    }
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
    beginWalk(manual: true)
  }
  @objc func walkNow() {
    beginWalk(manual: false, immediately: true)
  }
  func beginWalk(manual: Bool, immediately: Bool = false) {
    guard stage == .work else { return }
    self.manual = manual
    holdUntil = nil
    paused = false
    zone = progress.trails % zones.count
    quest = zone
    stage = .invite
    if immediately {
      start()
    } else {
      armInvitation()
      show()
    }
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
    armInvitation()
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
    hide(keepingInvitation: stage == .invite)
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
      bg.scenery = progress.scenery
      let o = Overlay(frame: frame)
      o.stage = stage
      o.zone = zone
      o.balance = progress.gems
      o.quest = quest
      o.left = remaining
      let a = Actors(frame: frame)
      a.accessory = progress.accessory
      a.walking = stage == .walk
      a.happy = stage == .celebrate
      for v in [bg as NSView, a, o] {
        v.wantsLayer = true
        root.addSubview(v)
      }
      actors.append(a)
      overlays.append(o)
      let s = min(frame.height / 900, frame.width / 950)
      func button(
        _ name: String, _ y: F, _ width: F, _ height: F, _ action: Selector, _ id: String,
        offset: F = 0
      ) {
        let b = Action(title: name, target: self, action: action)
        b.identifier = NSUserInterfaceItemIdentifier(id)
        b.isBordered = false
        b.setAccessibilityLabel(name)
        b.frame = NSRect(
          x: frame.midX + (offset - width / 2) * s, y: (900 - y - height / 2) * s, width: width * s,
          height: height * s)
        root.addSubview(b)
      }
      if stage == .invite {
        button("Start a 5-minute walk", 395, 348, 76, #selector(start), "go")
        for i in 0...1 {
          button(i == 0 ? "Pet Hermes" : "Pet Misha", 696, 156, 184, #selector(pet(_:)), "pet\(i)")
          root.subviews.last!.frame.origin.x += (i == 0 ? -82 : 82) * s
        }
        button(Self.snoozeTitle, 473, 154, 36, #selector(snooze), "snooze", offset: -83)
        button(Self.skipTitle, 473, 154, 36, #selector(skipTurn), "skip", offset: 83)
      } else if stage == .walk {
        button("End break early", 476, 183, 38, #selector(skip), "exit")
      } else if stage == .celebrate {
        button("Trail shop", 537, 155, 42, #selector(shop), "shop", offset: -91)
        button("Back to work", 537, 172, 42, #selector(skip), "done", offset: 86)
      }
      windows.append(w)
      if !test { w.orderFrontRegardless() }
    }
    started = ProcessInfo.processInfo.systemUptime
    animate()
    if !reduced && !test {
      animation = Timer.scheduledTimer(withTimeInterval: 1 / 15.0, repeats: true) { [weak self] _ in
        self?.animate()
      }
    }
  }
}
