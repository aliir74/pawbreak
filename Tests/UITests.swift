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
    u == "https://api.day.app/KEY/%F0%9F%90%BE%20Walk%20complete/a%2Fb%20%26%20c%3F?level=active", u)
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
  var idle = 0.0, video = false
  breaks.idleSeconds = { idle }
  breaks.watching = { video }
  breaks.remaining = 100
  idle = 90
  breaks.tick()
  precondition(breaks.remaining == 100 && breaks.away)
  video = true
  breaks.tick()
  precondition(breaks.remaining == 99 && !breaks.away)
  video = false
  idle = 400
  breaks.tick()
  precondition(breaks.remaining == 1200 && breaks.stage == .work)
  idle = 0
  breaks.remaining = 1
  breaks.tick()
  precondition(!breaks.windows.isEmpty)
  DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
    click("pet1")
    precondition(breaks.overlays.first!.speaker == 1 && breaks.stage == .invite)
  }
  DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
    click("go")
    precondition(breaks.stage == .walk && spy.log == ["schedule"])
  }
  DispatchQueue.main.asyncAfter(deadline: .now() + 11) {
    precondition(breaks.stage == .celebrate && breaks.count == 1)
  }
  DispatchQueue.main.asyncAfter(deadline: .now() + 14) {
    precondition(breaks.stage == .work && breaks.windows.isEmpty && breaks.remaining > 1190)
    precondition(spy.log == ["schedule", "finish"], "a finished walk sends and keeps its nudge")
    breaks.invite()
    precondition(breaks.zone == 1)
    click("exit")
    precondition(breaks.stage == .invite)
    click("exit")
    precondition(breaks.stage == .work)
    breaks.invite()
    click("go")
    click("exit")
    precondition(breaks.count == 1 && breaks.remaining == 1200)
    precondition(
      spy.log == ["schedule", "finish", "schedule", "cancel"], "early stop must cancel, not finish")
    breaks.toggleNudge()
    precondition(!breaks.nudging && spy.log.last == "cancel")
    for i in 0..<6 {
      breaks.count = i
      breaks.invite()
      precondition(breaks.zone == i)
      let view = breaks.windows.first!.contentView!
      if let bmp = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
        view.cacheDisplay(in: view.bounds, to: bmp)
        try! bmp.representation(using: .png, properties: [:])!.write(
          to: URL(fileURLWithPath: "scene-\(i).png"))
      }
      breaks.skip()
    }
    breaks.toggle()
    breaks.tick()
    precondition(breaks.paused && breaks.remaining == 1200)
    print(
      "PASS: idle pause, video counts, idle reset, prompt, timer, reward, automatic reset, unlock,"
        + " dismissal, early stop, pause, watch nudge"
    )
    exit(0)
  }
}
