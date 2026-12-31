import Cocoa
import CoreAudio
import EventKit

@testable import PawBreak

private func freshBreaks() -> Breaks {
  useFreshStore()
  return existingBreaks()
}
private func existingBreaks() -> Breaks {
  let b = Breaks()
  b.item.isVisible = false
  b.makeMonitor = { MeetingMonitor(detect: { false }) }
  b.idleSeconds = { 0 }
  b.watching = { false }
  b.setup()
  return b
}

// MARK: - Watch nudge

/// Answers every request locally. Nothing in the tests reaches the network.
final class StubServer: URLProtocol {
  static var status: Int?
  static var requested = [URL]()
  override class func canInit(with request: URLRequest) -> Bool { true }
  override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
  override func startLoading() {
    let url = request.url!
    Self.requested.append(url)
    if let status = Self.status {
      let response = HTTPURLResponse(
        url: url, statusCode: status, httpVersion: nil, headerFields: nil)!
      client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
      client?.urlProtocolDidFinishLoading(self)
    } else {
      client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
    }
  }
  override func stopLoading() {}
}

/// Lets a test wait until every completion handler of a session has returned.
private final class SessionEnd: NSObject, URLSessionDelegate {
  let done = DispatchSemaphore(value: 0)
  func urlSession(_ session: URLSession, didBecomeInvalidWithError error: Error?) { done.signal() }
}

func testPushNudge() {
  let template = "https://push.invalid/{title}/{body}"
  func send(_ status: Int?) -> [String] {
    StubServer.status = status
    let configuration = URLSessionConfiguration.ephemeral
    configuration.protocolClasses = [StubServer.self]
    let end = SessionEnd()
    let session = URLSession(configuration: configuration, delegate: end, delegateQueue: nil)
    var reports = [String]()
    let nudge = PushNudge(template: template, session: session) { reports.append($0) }
    precondition(nudge.ready)
    nudge.start(until: Date())
    precondition(nudge.awake != nil, "The Mac stays awake to send")
    nudge.finish()
    precondition(nudge.awake == nil)
    session.finishTasksAndInvalidate()
    precondition(end.done.wait(timeout: .now() + 30) == .success, "Push never completed")
    return reports
  }
  precondition(send(200).isEmpty)
  let rejected = send(500)
  precondition(rejected.count == 1 && rejected[0].hasPrefix("push failed (500)"))
  let offline = send(nil)
  precondition(offline.count == 1 && offline[0].hasPrefix("push failed (0)"))
  precondition(StubServer.requested.count == 3)
  precondition(StubServer.requested[0].absoluteString.contains("Walk%20complete"))

  let broken = PushNudge(template: "ftp://push.invalid/{title}")
  broken.start(until: Date())
  broken.finish()
  precondition(broken.awake == nil && StubServer.requested.count == 3)
  var enabled = [Bool]()
  broken.enable { enabled.append($0) }
  PushNudge(template: template).enable { enabled.append($0) }
  precondition(enabled == [false, true])
  logNudge("test message")
  print("PASS: push delivery, rejection, lost connection and invalid URLs")
}

/// An in-memory Reminders database. The real one is never opened for reading or writing.
private final class FakeReminders: EKEventStore {
  static var status = EKAuthorizationStatus(rawValue: 3)!
  struct Refused: Error {}
  var requests = [String]()
  var lists = [EKCalendar]()
  var fallback: EKCalendar?
  var saved = [EKReminder]()
  var refuses = false

  override class func authorizationStatus(for entityType: EKEntityType) -> EKAuthorizationStatus {
    status
  }
  @available(macOS 14, *)
  override func requestFullAccessToReminders(
    completion: @escaping EKEventStoreRequestAccessCompletionHandler
  ) {
    requests.append("full")
    completion(true, nil)
  }
  override func requestAccess(
    to entityType: EKEntityType, completion: @escaping EKEventStoreRequestAccessCompletionHandler
  ) {
    requests.append("legacy")
    completion(false, nil)
  }
  override func calendars(for entityType: EKEntityType) -> [EKCalendar] { lists }
  override func defaultCalendarForNewReminders() -> EKCalendar? { fallback }
  override func save(_ reminder: EKReminder, commit: Bool) throws {
    if refuses { throw Refused() }
    saved.append(reminder)
  }
  override func remove(_ reminder: EKReminder, commit: Bool) throws {
    if refuses { throw Refused() }
    saved.removeAll { $0 === reminder }
  }
  override func calendarItem(withIdentifier identifier: String) -> EKCalendarItem? {
    saved.first { $0.calendarItemIdentifier == identifier }
  }
}

func testReminderNudge() {
  useFreshStore()
  let events = FakeReminders()
  func list(_ title: String) -> EKCalendar {
    let list = EKCalendar(for: .reminder, eventStore: events)
    list.title = title
    return list
  }
  let nudge = ReminderNudge(events: events)
  let end = Date().addingTimeInterval(300)

  FakeReminders.status = .denied
  nudge.start(until: end)
  FakeReminders.status = EKAuthorizationStatus(rawValue: 3)!
  nudge.start(until: end)
  precondition(events.saved.isEmpty, "Needs permission and a list")

  events.fallback = list("Reminders")
  events.lists = [list("Work"), list("Personal")]
  precondition(nudge.list?.title == "Reminders")
  store.set("Missing", forKey: "NudgeList")
  precondition(nudge.list?.title == "Reminders")
  store.set("Personal", forKey: "NudgeList")
  precondition(nudge.list?.title == "Personal")

  nudge.start(until: end)
  let first = events.saved[0]
  precondition(first.calendar.title == "Personal" && first.alarms?.count == 1)
  precondition(abs(first.alarms![0].absoluteDate!.timeIntervalSince(end)) < 1)
  nudge.finish()
  precondition(events.saved.count == 1, "The alarm stays until the next walk")
  nudge.start(until: end)
  precondition(events.saved.count == 1 && events.saved[0] !== first)
  nudge.cancel()
  precondition(events.saved.isEmpty && store.string(forKey: nudge.key) == nil)
  nudge.cancel()

  events.refuses = true
  nudge.start(until: end)
  precondition(events.saved.isEmpty && store.string(forKey: nudge.key) == nil)
  events.refuses = false
  nudge.start(until: end)
  events.refuses = true
  nudge.cancel()
  precondition(events.saved.count == 1 && store.string(forKey: nudge.key) == nil)
  store.set("gone", forKey: nudge.key)
  nudge.cancel()
  precondition(store.string(forKey: nudge.key) == nil)

  var answers = [Bool]()
  nudge.enable { answers.append($0) }
  ReminderNudge(events: events, fullAccess: false).enable { answers.append($0) }
  let limit = Date().addingTimeInterval(60)
  while answers.count < 2 && Date() < limit {
    _ = RunLoop.main.run(mode: .eventTracking, before: Date().addingTimeInterval(0.05))
  }
  precondition(answers == [true, false] && events.requests == ["full", "legacy"])
  print("PASS: reminder list, creation, replacement, refusal and both permission requests")
}

func testNudgeSettings() {
  useFreshStore()
  precondition(makeNudge() is ReminderNudge)
  store.set("", forKey: "PushURL")
  precondition(makeNudge() is ReminderNudge)
  store.set("https://push.invalid/{title}", forKey: "PushURL")
  precondition(makeNudge() is PushNudge)

  final class Refusing: Nudger {
    var cancelled = 0
    var ready: Bool { true }
    func enable(_ done: @escaping (Bool) -> Void) { done(false) }
    func start(until end: Date) {}
    func finish() {}
    func cancel() { cancelled += 1 }
  }
  // A nudge left over from the previous run is removed at launch.
  store.set(true, forKey: "WatchNudge")
  let b = Breaks()
  b.item.isVisible = false
  b.makeMonitor = { MeetingMonitor(detect: { false }) }
  let nudge = Refusing()
  b.nudge = nudge
  b.setup()
  precondition(b.nudging && nudge.cancelled == 1)
  b.toggleNudge()
  precondition(!b.nudging && !store.bool(forKey: "WatchNudge") && nudge.cancelled == 2)
  _ = QuietApp.quiet.takeLog()
  b.toggleNudge()
  precondition(!b.nudging && b.nudgeItem.state == .off)
  precondition(QuietApp.quiet.takeLog() == ["activate", "alert"], "Refusal explains itself")
}

// MARK: - meetings

private struct WeakMonitor { weak var value: MeetingMonitor? }

func testMeetingMonitor() {
  var monitor: MeetingMonitor? = MeetingMonitor(detect: { true })
  precondition(monitor?.active == false)
  let limit = Date().addingTimeInterval(60)
  while monitor?.active == false && Date() < limit {
    _ = RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.05))
  }
  precondition(monitor?.active == true)
  let observer = WeakMonitor(value: monitor)
  monitor = nil
  precondition(observer.value == nil, "Turning the setting off stops the checks")
}

func testMeetingProbes() {
  let system = AudioObjectID(kAudioObjectSystemObject)
  let unknown = AudioObjectID(kAudioObjectUnknown)
  precondition(audioProcesses(supported: false) == nil)
  precondition(audioObjects(unknown, kAudioHardwarePropertyDevices) == nil)
  precondition(audioObjects(system, kAudioObjectPropertyOwnedObjects)?.isEmpty == false)
  precondition(!audioFlag(unknown, kAudioHardwarePropertyProcessIsMain))
  precondition(audioString(unknown, kAudioObjectPropertyName) == nil)
  precondition(!isRecording(unknown) && audioBundleID(unknown) == nil)

  func inCall(
    camera: Bool = false, microphone: Bool = false, _ processes: [AudioObjectID: String]?
  ) -> Bool {
    callDeviceInUse(
      camera: camera, microphone: microphone, processes: processes?.keys.sorted(),
      recording: { $0 != 9 }, bundle: { processes?[$0] })
  }
  precondition(inCall(camera: true, [:]))
  precondition(inCall(microphone: true, nil) && !inCall(nil), "Older systems use the microphone")
  precondition(!inCall(microphone: true, [:]), "The process list is more precise")
  precondition(inCall([1: "com.apple.corespeechd", 2: "us.zoom.xos"]))
  precondition(!inCall([1: "com.apple.corespeechd", 9: "us.zoom.xos"]), "Zoom is not recording")

  let call: [NSNumber: [[String: Any]]] = [
    1: [["AssertName": "WebRTC has active PeerConnections", "AssertLevel": 255]]
  ]
  precondition(meetingActive(deviceInUse: true, assertions: nil))
  precondition(meetingActive(deviceInUse: false, assertions: call))
  precondition(!meetingActive(deviceInUse: false, assertions: [:]))
  precondition(!meetingActive(deviceInUse: false, assertions: nil))
  // The live probes only read. Their answers depend on this Mac, so just run them.
  _ = meetingActive()
  _ = MeetingMonitor()

  func playback(_ name: String, _ type: String, _ level: Int = 255) -> Bool {
    hasVideoPlayback([1: [["AssertName": name, "AssertType": type, "AssertLevel": level]]])
  }
  let webKit = "com.apple.WebCore: HTMLMediaElement playback"
  let display = "PreventUserIdleDisplaySleep"
  precondition(!hasVideoPlayback(nil) && !hasVideoPlayback([:]))
  precondition(playback(webKit, display) && playback("Video Wake Lock", "NoDisplaySleepAssertion"))
  precondition(!playback(webKit, display, 0) && !playback(webKit, "PreventUserIdleSystemSleep"))
  precondition(!playback("caffeinate", display) && !playback("Playing audio", display))
  _ = videoPlaying()
  precondition(inputIdleSeconds() >= 0)
  print("PASS: camera, microphone, WebRTC and playback detection")
}

// MARK: - drawing

private func hover(_ type: NSEvent.EventType) -> NSEvent {
  NSEvent.enterExitEvent(
    with: type, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil,
    eventNumber: 0, trackingNumber: 0, userData: nil)!
}

/// Every button must look pressed while it is pressed.
private func assertHighlights(_ button: NSButton) {
  let idle = render(button)
  button.highlight(true)
  precondition(render(button) != idle, "No pressed state: \(button.title)")
  button.highlight(false)
  precondition(render(button) == idle)
  button.resetCursorRects()
}

func testControls() {
  let b = freshBreaks()
  let card = HeadsUp.panel(for: b).contentView as! HeadsUp
  for button in card.subviews.compactMap({ $0 as? CardButton }) {
    assertHighlights(button)
    precondition(button.acceptsFirstMouse(for: nil))
    button.updateTrackingAreas()
    button.updateTrackingAreas()
    precondition(button.trackingAreas.count == 1)
    let idle = render(button)
    button.mouseEntered(with: hover(.mouseEntered))
    precondition(button.hovering && render(button) != idle)
    button.mouseExited(with: hover(.mouseExited))
    precondition(!button.hovering && render(button) == idle)
  }

  let bar = card.bar
  bar.reduced = false
  bar.show(20, presented: nil)
  precondition(bar.fill.animation(forKey: "drain") != nil)
  let near = CALayer()
  near.bounds.size.width = bar.fill.bounds.width - 1
  bar.show(19, presented: near)
  func start() -> F? {
    (bar.fill.animation(forKey: "drain") as? CABasicAnimation)?.fromValue as? F
  }
  precondition(start() == near.bounds.width, "Starts from what is on screen")
  near.bounds.size.width = 0
  bar.show(17, presented: near)
  precondition(start() == bar.fill.bounds.width, "Too far off to glide")
  bar.reduced = true
  bar.show(18, presented: nil)
  precondition(bar.fill.animation(forKey: "drain") == nil)

  b.invite()
  for button in b.windows[0].contentView!.subviews.compactMap({ $0 as? Action }) {
    if button.identifier!.rawValue.hasPrefix("pet") {
      button.resetCursorRects()
    } else {
      assertHighlights(button)
    }
  }
  b.skip()

  let coder = NSKeyedArchiver(requiringSecureCoding: false)
  precondition(DrainBar(coder: coder) == nil && HeadsUp(coder: coder) == nil)
  precondition(TrailBook(coder: coder) == nil)
}

func testDrawing() {
  let base = NSFont.systemFont(ofSize: 12)
  precondition(font(nil, 12, fallback: base) === base)

  // Wide and narrow displays place the moon and the fireflies differently.
  for size in [NSSize(width: 475, height: 450), NSSize(width: 800, height: 450)] {
    let scene = Backdrop(frame: NSRect(origin: .zero, size: size))
    var looks = Set<Data>()
    for zone in zones.indices {
      scene.zone = zone
      looks.insert(render(scene))
    }
    precondition(looks.count == zones.count, "Every trail looks different")
    for scenery in [Goodie.fireflies, .aurora] {
      scene.scenery = scenery
      precondition(looks.insert(render(scene)).inserted, "\(scenery) shows in the sky")
    }
  }
  let blank = Overlay(frame: NSRect(x: 0, y: 0, width: 475, height: 450))
  let invited = render(blank)
  blank.stage = .returning
  precondition(render(blank) != invited, "No invitation while you are away")

  let b = freshBreaks()
  b.walkNow()
  let actors = b.actors[0]
  let start = render(actors)
  actors.progress = 0.5
  precondition(render(actors) != start, "The cats move along the trail")
  // Just past a gem, it bursts into stars.
  actors.progress = 0.401
  snapshot(actors, "gem-burst")
  let burst = render(actors)
  actors.progress = 0.41
  precondition(render(actors) != burst)
  let overlay = b.overlays[0]
  overlay.left = 60
  snapshot(overlay, "walk")
  b.skip()

  b.invite()
  let invitation = b.overlays[0]
  let hermes = render(invitation)
  b.pet(
    b.windows[0].contentView!.subviews.compactMap { $0 as? Action }
      .first { $0.identifier?.rawValue == "pet1" }!)
  precondition(invitation.speaker == 1 && render(invitation) != hermes)
  b.skip()

  // The name in the greeting is optional and limited to nine characters.
  precondition(quests[0].title == "We need a human!")
  b.celebrate()
  let plain = render(b.overlays[0])
  store.set("Bartholomew", forKey: "Nickname")
  precondition(nickname == "Bartholom" && quests[0].title == "Bartholom, we need a human!")
  precondition(render(b.overlays[0]) != plain)
  b.skip()
}

func testBook() {
  var cleared = 0
  let book = TrailBook(choose: { _ in }, clear: { cleared += 1 })
  var progress = Progress()
  func buttons() -> [TrailButton] { book.subviews.compactMap { $0 as? TrailButton } }
  func press(_ title: String) { buttons().first { $0.title == title }!.performClick(nil) }
  book.display(.shop, progress: progress, today: Date())
  for button in buttons() { button.resetCursorRects() }
  assertHighlights(buttons()[0])
  let poor = render(book)
  progress.trails = 2
  book.display(.shop, progress: progress, today: Date())
  precondition(buttons().contains { $0.gold } && render(book) != poor)
  press("Walk journal")
  precondition(book.page == .journal)
  precondition(!buttons().first { $0.title == "Clear journal…" }!.isEnabled)
  let empty = render(book)
  press("Trail shop")
  precondition(book.page == .shop)

  progress.record(\.manual, at: Date())
  book.display(.journal, progress: progress, today: Date())
  let single = render(book)
  precondition(single != empty)
  progress.record(\.scheduled, at: Date())
  book.display(.journal, progress: progress, today: Date())
  precondition(render(book) != single)
  press("Clear journal…")
  precondition(cleared == 1)

  progress.choose(.bows)
  progress.choose(.bows)
  book.display(.shop, progress: progress, today: Date())
  snapshot(book, "shop-owned")
  precondition(buttons().contains { $0.title == "Equip" })
}

// MARK: - app

func testTimers() {
  let b = freshBreaks()
  let before = b.clock.remaining
  b.workTimer!.fire()
  precondition(b.clock.remaining == before - 1)

  b.reduced = false
  b.walkNow()
  b.actors[0].time = -1
  b.animation!.fire()
  precondition(b.actors[0].time >= 0, "The scene moves")
  b.reduced = true
  b.show()
  precondition(b.animation == nil && b.actors[0].time == 0)
  b.actors[0].progress = -1
  b.end = Date().addingTimeInterval(150)
  b.tick()
  precondition(abs(b.actors[0].progress - 0.5) < 0.02, "Reduce Motion still advances each second")

  // A timer that outlived its invitation does nothing.
  b.skip()
  b.invite()
  let stale = b.invitationTimer!
  b.stage = .work
  stale.fire()
  precondition(b.invitationActivity != nil)
  b.stage = .invite
  b.skip()

  b.stage = .returning
  b.refresh()
  precondition(b.windows.isEmpty)
  b.stage = .work
  b.refresh()
  b.newDay()
}

func testSettingsAndAlerts() {
  let quiet = QuietApp.quiet
  let b = freshBreaks()
  precondition(b.meetingMonitor != nil && !b.meetingDetected())
  b.toggleMeetings()
  precondition(b.meetingMonitor == nil && !b.meetingDetected())
  precondition(!existingBreaks().protectMeetings, "The choice survives a relaunch")
  b.toggleMeetings()

  let hold = NSMenuItem(
    title: "", action: #selector(Breaks.holdMeeting(_:)), keyEquivalent: "")
  hold.tag = 30
  let invite = NSMenuItem(title: "", action: #selector(Breaks.invite), keyEquivalent: "")
  let quit = NSMenuItem(title: "", action: #selector(Breaks.quit), keyEquivalent: "")
  func valid() -> [Bool] { [hold, invite, quit].map(b.validateMenuItem) }
  precondition(valid() == [true, true, true])
  b.invite()
  precondition(valid() == [true, false, true])
  Fronted.windows = []
  b.start()
  precondition(Fronted.windows == b.windows, "The trail covers every display")
  precondition(valid() == [false, false, true])

  // Actions that make no sense in this state change nothing.
  let end = b.end
  b.holdMeeting(hold)
  b.snooze()
  b.skipTurn()
  b.start()
  b.invite()
  b.pet(Action())
  precondition(b.stage == .walk && b.end == end && b.holdUntil == nil)

  _ = quiet.takeLog()
  b.quit()
  precondition(b.progress.week(ending: Date()).last!.day.early == 1)
  b.skip()
  b.quit()
  precondition(quiet.takeLog() == ["terminate", "terminate"])

  Fronted.windows = []
  b.journal()
  precondition(Fronted.windows == [b.bookWindow!] && quiet.takeLog() == ["activate"])
  func early() -> Int { b.progress.week(ending: Date()).last!.day.early }
  let recorded = early()
  quiet.alertResponse = .alertFirstButtonReturn
  b.clearJournal()
  precondition(early() == recorded, "Cancel keeps the journal")
  quiet.alertResponse = .alertSecondButtonReturn
  b.clearJournal()
  precondition(early() == 0 && quiet.takeLog() == ["alert", "alert"])

  // The closures handed to the book reach the same actions.
  b.progress.trails = 2
  b.saveProgress()
  let buy = b.book.subviews.compactMap { $0 as? TrailButton }
  precondition(!buy.isEmpty)
  b.record(\.skipped)
  b.book.subviews.compactMap { $0 as? TrailButton }.first { $0.title == "Clear journal…" }!
    .performClick(nil)
  precondition(b.progress.week(ending: Date()).last!.day == WalkDay())
  _ = quiet.takeLog()

  struct Unwritable: Error {}
  let saved = store.data(forKey: "progress.v1")
  b.progress.save(to: store, encode: { _ in throw Unwritable() })
  precondition(store.data(forKey: "progress.v1") == saved, "A failed save keeps the last one")
  print("PASS: menu validation, quitting, clearing the journal and saved settings")
}

func testLaunch() {
  precondition(!isAlreadyRunning(nil) && !isAlreadyRunning("io.github.aliir74.PawBreak.none"))
  precondition(isAlreadyRunning("com.apple.finder"))
  useFreshStore()
  _ = QuietApp.quiet.takeLog()
  launch(alreadyRunning: true)
  precondition(QuietApp.quiet.takeLog() == ["terminate"])
  launch(alreadyRunning: false)
  precondition(QuietApp.quiet.takeLog() == ["run"])
}
