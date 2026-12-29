import Cocoa

final class SpyNudge: Nudger {
  var log = [String]()
  var ready: Bool { true }
  func enable(_ done: @escaping (Bool) -> Void) { done(true) }
  func start(until date: Date) {
    precondition(abs(date.timeIntervalSinceNow - 6) < 0.5)
    log.append("schedule")
  }
  func finish() { log.append("finish") }
  func cancel() { log.append("cancel") }
}

func runUITests(_ breaks: Breaks) {
  let bark = PushNudge(template: "https://api.day.app/KEY/{title}/{body}?level=active")
  let u = bark.url(title: "🐾 Walk complete", body: "a/b & c?")!.absoluteString
  precondition(
    u == "https://api.day.app/KEY/%F0%9F%90%BE%20Walk%20complete/a%2Fb%20%26%20c%3F?level=active", u
  )
  precondition(PushNudge(template: "not a url {title}").url(title: "x", body: "y") == nil)
  let spy = SpyNudge()
  breaks.nudge = spy
  breaks.toggleNudge()
  precondition(breaks.nudging && breaks.nudgeItem.state == .on)
  func click(_ id: String) {
    let b =
      breaks.windows.first!.contentView!.subviews.first { $0.identifier?.rawValue == id } as! Action
    b.performClick(nil)
  }
  func clickWarning(_ action: Selector) {
    let button = breaks.warning!.contentView!.subviews.compactMap { $0 as? NSButton }
      .first { $0.action == action }!
    button.performClick(nil)
  }
  var idle = 0.0
  var video = false
  breaks.idleSeconds = { idle }
  breaks.watching = { video }
  func snapshot(_ view: NSView, _ file: String) {
    let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
    view.cacheDisplay(in: view.bounds, to: rep)
    try! rep.representation(using: .png, properties: [:])!.write(
      to: URL(fileURLWithPath: file + ".png"))
  }
  func day() -> WalkDay { breaks.progress.week(ending: Date()).last!.day }

  idle = 400
  for _ in 1...10 { breaks.tick() }
  precondition(day().away == 1 && breaks.clock.remaining == 1200 && breaks.stage == .work)
  breaks.clock.remaining = 100
  idle = 90
  breaks.tick()
  precondition(breaks.clock.remaining == 100 && breaks.clock.away)
  video = true
  breaks.tick()
  precondition(breaks.clock.remaining == 99 && !breaks.clock.away)
  video = false
  idle = 400
  breaks.tick()
  precondition(day().away == 1 && breaks.clock.remaining == 99 && breaks.clock.away)
  idle = 0
  breaks.clock.remaining = 32
  breaks.tick()
  precondition(breaks.warning == nil)
  breaks.tick()
  precondition((breaks.warning?.contentView as? HeadsUp)?.seconds == 30)
  snapshot(breaks.warning!.contentView!, "warning")
  let card = HeadsUp.panel(for: breaks).contentView as! HeadsUp
  // The bar glides to empty instead of stepping with the label.
  func drain() -> CABasicAnimation? {
    card.bar.fill.animation(forKey: "drain") as? CABasicAnimation
  }
  let still = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
  let second = card.bar.bounds.width / 30
  // Each tick drains one second and holds there, so a stalled clock stalls the bar too.
  for seconds in [30, 29] {
    card.seconds = seconds
    precondition(abs(card.bar.fill.bounds.width - second * F(seconds)) < 0.01)
    // Reduce Motion keeps the plain one-second steps.
    precondition(still ? drain() == nil : drain()?.duration == 1)
    precondition(still || abs((drain()?.toValue as! F) - second * F(seconds - 1)) < 0.01)
    precondition(still || (drain()?.fillMode == .forwards && drain()?.isRemovedOnCompletion == false))
  }
  // A refresh within the same second leaves the motion alone.
  let running = drain()
  card.seconds = 29
  precondition(drain() === running)
  card.seconds = 9
  card.accessory = .crowns
  let hovered = card.subviews.compactMap { $0 as? CardButton }.first { $0.symbol == .skip }!
  hovered.hovering = true
  snapshot(card, "warning-hover")
  card.seconds = 0
  precondition(drain() == nil && card.bar.fill.bounds.width == 0)
  hovered.hovering = false
  snapshot(card, "warning-ready")

  clickWarning(#selector(Breaks.snooze))
  precondition(breaks.warning == nil && breaks.clock.remaining == 300)
  for _ in 1...269 { breaks.tick() }
  precondition(breaks.warning == nil)
  breaks.tick()
  precondition(breaks.clock.warningSeconds == 30 && breaks.warning != nil)

  precondition(isCallClient("com.google.Chrome.helper") && isCallClient("us.zoom.xos"))
  precondition(isCallClient("com.microsoft.teams2") && isCallClient("com.apple.FaceTime"))
  precondition(!isCallClient("com.apple.corespeechd") && !isCallClient("org.example.Dictation"))
  precondition(!isCallClient("com.google.chromecast") && !isCallClient(""))
  var meeting = true
  breaks.meetingDetected = { meeting }
  idle = 500
  for _ in 1...90 { breaks.tick() }
  precondition(breaks.clock.held && breaks.clock.remaining == 0 && breaks.warning == nil)
  precondition(day().away == 1 && breaks.windows.isEmpty)
  meeting = false
  for _ in 1...65 { breaks.tick() }
  precondition(breaks.clock.away && breaks.warning == nil && breaks.clock.remaining == 60)
  precondition(breaks.stage == .work && day().away == 1)
  idle = 0
  for _ in 1...30 { breaks.tick() }
  precondition(breaks.clock.warningSeconds == 30 && breaks.warning != nil)
  for _ in 1...30 { breaks.tick() }
  precondition(breaks.stage == .work && breaks.clock.warningSeconds == 0)
  idle = 2
  breaks.tick()
  precondition(breaks.warning == nil && !breaks.windows.isEmpty)
  // A call starting while the invitation is visible must put it back on hold.
  meeting = true
  breaks.tick()
  precondition(breaks.windows.isEmpty && day().skipped == 0 && breaks.clock.held)
  meeting = false
  idle = 0
  for _ in 1...89 { breaks.tick() }
  precondition(breaks.stage == .work)
  breaks.tick()
  precondition(breaks.stage == .invite && breaks.warning == nil)
  snapshot(breaks.windows.first!.contentView!, "invite")
  click("snooze")
  precondition(breaks.stage == .work && breaks.windows.isEmpty && breaks.clock.remaining == 300)
  precondition(day().skipped == 0 && spy.log.isEmpty)
  for _ in 1...300 { breaks.tick() }
  precondition(breaks.stage == .work && breaks.clock.warningSeconds == 0)
  idle = 2
  breaks.tick()
  precondition(breaks.stage == .invite && !breaks.manual)
  idle = 0
  breaks.end = .distantPast
  click("pet1")
  precondition((179...180).contains(breaks.end.timeIntervalSinceNow))
  breaks.tick()
  precondition(breaks.overlays.first!.speaker == 1)
  click("go")
  precondition(breaks.stage == .walk && spy.log == ["schedule"])
  breaks.end = Date().addingTimeInterval(3)
  breaks.tick()
  precondition((145...151).contains(breaks.remaining))
  idle = 300
  breaks.end = .distantPast
  for _ in 1...15 { breaks.tick() }
  precondition(breaks.stage == .returning && breaks.windows.isEmpty)
  precondition(breaks.progress.trails == 1 && breaks.progress.gems == 5)
  precondition(day().scheduled == 1 && day().away == 1 && spy.log == ["schedule", "finish"])
  idle = 0
  meeting = true
  breaks.tick()
  precondition(breaks.stage == .returning)
  meeting = false
  breaks.tick()
  precondition(breaks.stage == .celebrate && spy.log == ["schedule", "finish"])
  snapshot(breaks.windows.first!.contentView!, "celebrate")
  breaks.end = .distantPast
  breaks.tick()
  precondition(breaks.stage == .work && breaks.windows.isEmpty && breaks.clock.remaining == 1200)
  breaks.invite()
  precondition(breaks.zone == 1)
  click("skip")
  precondition(breaks.stage == .work && breaks.windows.isEmpty && day().skipped == 1)
  breaks.skipTurn()
  precondition(day().skipped == 1)
  breaks.clock.remaining = 31
  breaks.tick()
  clickWarning(#selector(Breaks.skipTurn))
  precondition(breaks.stage == .work && breaks.warning == nil && breaks.clock.remaining == 1200)
  precondition(day().skipped == 2 && spy.log == ["schedule", "finish"])
  breaks.clock.remaining = 31
  breaks.tick()
  precondition(breaks.warning != nil)
  breaks.toggle()
  breaks.toggle()
  precondition(!breaks.paused && breaks.warning == nil && day().skipped == 2)
  breaks.invite()
  breaks.toggle()
  breaks.toggle()
  precondition(!breaks.paused && breaks.stage == .work && day().skipped == 2)
  breaks.invite()
  click("go")
  click("exit")
  precondition(breaks.progress.trails == 1 && day().early == 1 && breaks.clock.remaining == 1200)
  precondition(spy.log == ["schedule", "finish", "schedule", "cancel"])
  breaks.toggleNudge()
  precondition(!breaks.nudging && spy.log.last == "cancel")

  breaks.invite()
  click("go")
  breaks.end = .distantPast
  breaks.tick()
  precondition(day().manual == 1 && day().finished == 2)
  click("shop")
  func product(_ item: Goodie) -> TrailButton {
    breaks.book.subviews.first { $0.identifier?.rawValue == item.rawValue } as! TrailButton
  }
  precondition(!product(.crowns).isEnabled && product(.bows).isEnabled)
  product(.bows).performClick(nil)
  precondition(breaks.progress.accessory == .bows && breaks.progress.gems == 0)
  product(.bows).performClick(nil)
  precondition(breaks.progress.accessory == nil)
  product(.bows).performClick(nil)
  precondition(breaks.progress.accessory == .bows && breaks.progress.gems == 0)
  snapshot(breaks.book, "shop")
  breaks.journal()
  precondition(breaks.book.page == .journal)
  snapshot(breaks.book, "journal")
  breaks.clock.remaining = 31
  breaks.tick()
  clickWarning(#selector(Breaks.walkNow))
  precondition(breaks.stage == .walk && breaks.warning == nil && !breaks.manual)
  click("exit")
  precondition(day().early == 2 && day().finished == 2)
  for i in 0..<6 {
    breaks.progress.trails = i + 12
    breaks.invite()
    precondition(breaks.zone == i && breaks.actors.first!.accessory == .bows)
    snapshot(breaks.windows.first!.contentView!, "scene-\(i)")
    breaks.skip()
  }
  breaks.toggle()
  breaks.tick()
  precondition(breaks.paused && breaks.stage == .work && breaks.clock.remaining == 1200)
  breaks.toggle()
  let timed = NSMenuItem()
  timed.tag = 30
  breaks.holdMeeting(timed)
  precondition(breaks.clock.held && breaks.holdUntil!.timeIntervalSinceNow > 1795)
  meeting = true
  breaks.toggle()
  precondition(breaks.holdUntil == nil && breaks.clock.held)
  meeting = false
  breaks.tick()
  precondition(!breaks.clock.held)
  breaks.holdMeeting(timed)
  breaks.holdUntil = .distantPast
  breaks.tick()
  precondition(breaks.holdUntil == nil && !breaks.clock.held)
  breaks.clock = WorkClock()
  breaks.clock.remaining = 1
  idle = 2
  breaks.tick()
  precondition(breaks.stage == .invite && !breaks.manual)
  precondition((179...180).contains(breaks.end.timeIntervalSinceNow))
  let skipped = day().skipped
  breaks.end.addTimeInterval(-179)
  let awayBeforeTimeout = day().away
  idle = 1380
  video = true
  breaks.tick()
  precondition(breaks.stage == .invite && !breaks.windows.isEmpty)
  video = false
  breaks.end.addTimeInterval(-1)
  breaks.tick()
  precondition(breaks.stage == .work && breaks.windows.isEmpty)
  precondition(day().skipped == skipped + 1 && breaks.clock.remaining == 1200)
  breaks.tick()
  precondition(day().skipped == skipped + 1 && breaks.clock.remaining == 1200)
  precondition(day().away == awayBeforeTimeout, "Playback counted as an idle break")
  // A manual invitation can open before the first work tick after returning.
  breaks.clock = WorkClock()
  idle = 301
  breaks.tick()
  let firstAbsence = day().away
  idle = 0
  breaks.invite()
  idle = 180
  breaks.end = .distantPast
  breaks.tick()
  idle = 301
  breaks.tick()
  precondition(day().away == firstAbsence + 1, "New absence after manual timeout")
  idle = 0
  breaks.toggleMeetings()
  meeting = true
  breaks.clock.remaining = 31
  breaks.tick()
  precondition(!breaks.clock.held && breaks.warning != nil)
  breaks.toggle()
  precondition(breaks.warning == nil)
  // No work ticks. AppKit must dismiss the invitation even during tracking.
  breaks.toggle()
  breaks.invite()
  let activity = breaks.invitationActivity!
  let original = breaks.invitationTimer!
  click("pet0")
  precondition(!original.isValid)
  let deadline = breaks.invitationTimer!
  breaks.refresh()
  precondition(breaks.invitationActivity === activity)
  precondition(breaks.invitationTimer === deadline && deadline.isValid)
  breaks.clock = WorkClock()
  video = true
  let previousAway = day().away
  let previousSkips = day().skipped
  deadline.fireDate = Date().addingTimeInterval(0.05)
  // A tracking pass can spend a second processing pending AppKit work.
  // Give the timer another pass without waiting out the entire test budget.
  let limit = Date().addingTimeInterval(5)
  while breaks.stage == .invite && Date() < limit {
    _ = RunLoop.main.run(mode: .eventTracking, before: Date().addingTimeInterval(0.05))
  }
  precondition(breaks.stage == .work && breaks.windows.isEmpty)
  precondition(breaks.invitationActivity == nil)
  precondition(breaks.invitationTimer == nil && day().skipped == previousSkips + 1)
  video = false
  idle = 400
  breaks.tick()
  precondition(day().away == previousAway, "Playback at expiry counted as absence")
  idle = 0
  breaks.invite()
  let pending = breaks.invitationTimer!
  click("go")
  precondition(!pending.isValid && breaks.stage == .walk)
  click("exit")
  precondition(breaks.invitationActivity == nil)
  breaks.toggleMeetings()
  meeting = true
  breaks.beginWalk(manual: false)
  breaks.invitationTimer!.fire()
  precondition(breaks.clock.held && breaks.stage == .work && day().skipped == previousSkips + 1)
  precondition(breaks.invitationActivity == nil)
  meeting = false
  for dismiss in [breaks.snooze, breaks.skipTurn, breaks.toggle, { breaks.holdMeeting(timed) }] {
    breaks.invite()
    let timer = breaks.invitationTimer!
    dismiss()
    precondition(!timer.isValid && breaks.invitationActivity == nil && breaks.windows.isEmpty)
  }
  testProgress()
  testAbsences()
  testBrowserMeeting()
  testReturnActions()
  print(
    "PASS: idle, playback, warning, snooze, typing cap, meeting holds, petting, return, Watch, invitation timeout, skips, pause, shop, journal, all six scenes"
  )
  exit(0)
}

func testBrowserMeeting() {
  precondition(isCallClient("com.ardia.browser") && isCallClient("com.ardia.browser.helper"))
  precondition(!isCallClient("com.ardia.browserextension"))
  let peer = "WebRTC has active PeerConnections"
  let playback: [NSNumber: [[String: Any]]] = [
    1: [["AssertName": "Playing audio", "AssertLevel": 255],
        ["AssertName": "Video Wake Lock", "AssertLevel": 255]],
    2: [["AssertName": peer, "AssertLevel": 0]],
  ]
  var assertions = playback
  let b = Breaks()
  b.setup()
  b.idleSeconds = { 3 }
  b.watching = { true }
  b.meetingDetected = { hasActiveWebRTC(assertions) }
  b.clock.remaining = 2
  b.tick()
  precondition(b.warning != nil && !b.clock.held)

  // Join with both devices off just as the invitation comes due.
  assertions[3] = [["AssertName": peer, "AssertLevel": 255]]
  for _ in 1...90 {
    b.tick()
    precondition(b.clock.held && b.warning == nil && b.stage == .work && b.windows.isEmpty)
  }
  assertions = playback
  for _ in 1...29 { b.tick() }
  precondition(!b.clock.held && b.warning == nil && b.clock.remaining == 31)
  b.tick()
  precondition(b.warning != nil && b.clock.warningSeconds == 30)
  print("PASS: Ardia helper, muted WebRTC call, playback and post-call countdown")
}

func testAbsences() {
  let start = Date()
  var clock = WorkClock()
  func tick(_ seconds: Double, video: Bool = false, meeting: Bool = false) -> WorkClock.Event {
    clock.tick(
      at: start.addingTimeInterval(seconds), idle: 600 + seconds, video: video, meeting: meeting)
  }
  precondition(tick(0, video: true) == .none)
  precondition(tick(1) == .none && clock.remaining == 1199)
  precondition(tick(299) == .none && tick(300) == .naturalBreak)
  precondition(tick(301) == .none && tick(302, meeting: true) == .none)
  precondition(tick(303) == .none && tick(602) == .none)
  precondition(tick(603) == .naturalBreak && tick(604) == .none)
}

func testReturnActions() {
  class TestBreaks: Breaks {
    var shown: [Stage] = []
    override func show() {
      shown.append(stage)
      super.show()
    }
  }
  let b = TestBreaks()
  b.setup()
  var idle = 0.0
  b.idleSeconds = { idle }
  b.watching = { false }
  for page in [BookPage.shop, .journal] {
    b.shown = []
    b.walkNow()
    precondition(b.shown == [.walk])
    idle = 300
    b.end = .distantPast
    b.tick()
    precondition(b.stage == .returning)
    let balance = b.progress.gems
    idle = 0
    b.openBook(page)
    b.tick()
    precondition(b.stage == .work && b.windows.isEmpty && b.book.page == page)
    precondition(b.progress.gems == balance && b.shown == [.walk])
  }
  print("PASS: breaks after playback and calls, direct walk, shop and journal while returning")
}

func testProgress() {
  let name = "PawBreak.tests.\(UUID().uuidString)"
  let defaults = UserDefaults(suiteName: name)!
  defer { defaults.removePersistentDomain(forName: name) }
  defaults.set(6, forKey: "trails")
  var p = Progress.load(from: defaults)
  precondition(p.gems == 30 && p.trails == 6)
  p.choose(.bows)
  p.choose(.aurora)
  precondition(p.gems == 20 && !p.owns(.aurora))
  p.choose(.fireflies)
  precondition(p.gems == 5 && p.scenery == .fireflies && p.accessory == .bows)
  let today = Date()
  let dates = p.week(ending: today).map { $0.date }
  p.record(\.manual, at: Calendar.current.date(byAdding: .day, value: -7, to: today)!)
  for date in dates { p.record(\.scheduled, at: date) }
  p.choose(.crowns)
  p.save(to: defaults)
  p = Progress.load(from: defaults)
  precondition(p.trails == 14 && p.gems == 25 && p.accessory == .crowns && p.owns(.bows))
  let original = defaults.data(forKey: "progress.v1")!
  var fields =
    try! PropertyListSerialization.propertyList(from: original, format: nil) as! [String: Any]
  fields["accessory"] = "futureHat"
  defaults.set(
    try! PropertyListSerialization.data(fromPropertyList: fields, format: .binary, options: 0),
    forKey: "progress.v1")
  let future = Progress.load(from: defaults)
  precondition(future.accessory == nil && future.owns(.crowns) && future.gems == 25)
  precondition(future.week(ending: today).last!.day.scheduled == 1)
  let damaged = Data("unreadable".utf8)
  defaults.set(damaged, forKey: "progress.v1")
  let recovered = Progress.load(from: defaults)
  recovered.save(to: defaults)
  precondition(recovered.trails == 14 && defaults.data(forKey: "progress.recovery.v1") == damaged)
  precondition(p.week(ending: today).allSatisfy { $0.day == WalkDay(scheduled: 1) })
  precondition(p.week(ending: dates[0]).dropLast().allSatisfy { $0.day.finished == 0 })
  p.clearJournal()
  precondition(p.gems == 25 && p.trails == 14 && p.scenery == .fireflies)
  precondition(p.week(ending: today).allSatisfy { $0.day == WalkDay() })
  print(
    "PASS: legacy balance, purchases, reload, unknown items, save recovery, seven days and clearing history"
  )
}
