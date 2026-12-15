import Cocoa

final class SpyNudge: Nudger {
  var log = [String]()
  var ready: Bool { true }
  func enable(_ done: @escaping (Bool) -> Void) { done(true) }
  func schedule(at date: Date) {
    precondition(abs(date.timeIntervalSinceNow - 6) < 0.5)
    log.append("schedule")
  }
  func cancel() { log.append("cancel") }
}

func runUITests(_ breaks: Breaks) {
  let spy = SpyNudge()
  breaks.nudge = spy
  breaks.toggleNudge()
  precondition(breaks.nudging && breaks.nudgeItem.state == .on)
  func click(_ id: String) {
    let b =
      breaks.windows.first!.contentView!.subviews.first { $0.identifier?.rawValue == id } as! Action
    b.performClick(nil)
  }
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
    precondition(spy.log == ["schedule"], "a finished walk must keep its nudge")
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
    precondition(spy.log == ["schedule", "schedule", "cancel"], "early stop must cancel")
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
      "PASS: prompt, timer, reward, automatic reset, unlock, dismissal, early stop, pause, watch nudge"
    )
    exit(0)
  }
}
