import EventKit
import Foundation

/// Tells another device when a walk is over. The Watch mirrors iPhone alerts, not Mac ones,
/// so the nudge goes to the iPhone: a push to `PushURL` if one is set, otherwise a Reminders
/// alarm that iCloud syncs ahead of time.
protocol Nudger: AnyObject {
  var ready: Bool { get }
  func enable(_ done: @escaping (Bool) -> Void)
  /// The walk started and ends at `end`.
  func start(until end: Date)
  /// The walk timer reached zero.
  func finish()
  /// The walk ended early, or the nudge was switched off.
  func cancel()
}

func makeNudge() -> Nudger {
  if let url = store.string(forKey: "PushURL"), !url.isEmpty { return PushNudge(template: url) }
  return ReminderNudge()
}

/// Calls a push URL when the walk ends, for example Bark
/// (`https://api.day.app/<key>/{title}/{body}?level=timeSensitive`) or ntfy
/// (`https://ntfy.sh/<topic>/publish?title={title}&message={body}`).
/// It sends at the end rather than queueing ahead, so an early stop needs nothing cancelled,
/// and keeps the Mac from idle sleep during the walk so it is awake to send.
final class PushNudge: Nudger {
  let template: String
  var awake: NSObjectProtocol?
  init(template: String) { self.template = template }
  var ready: Bool { true }
  func enable(_ done: @escaping (Bool) -> Void) { done(url(title: "", body: "") != nil) }

  func url(title: String, body: String) -> URL? {
    var allowed = CharacterSet.urlPathAllowed
    allowed.remove(charactersIn: "/?&=+#")
    func enc(_ s: String) -> String {
      s.addingPercentEncoding(withAllowedCharacters: allowed) ?? ""
    }
    let filled = template.replacingOccurrences(of: "{title}", with: enc(title))
      .replacingOccurrences(of: "{body}", with: enc(body))
    guard let u = URL(string: filled), u.scheme == "https" || u.scheme == "http" else { return nil }
    return u
  }

  func start(until end: Date) {
    cancel()
    awake = ProcessInfo.processInfo.beginActivity(
      options: .idleSystemSleepDisabled, reason: "PawBreak sends a nudge when the walk ends")
  }

  func finish() {
    defer { cancel() }
    guard let u = url(title: "🐾 Walk complete", body: "Hermes and Misha saved your gems.")
    else { return }
    var req = URLRequest(url: u, timeoutInterval: 20)
    req.httpMethod = "GET"
    URLSession.shared.dataTask(with: req) { _, response, error in
      let code = (response as? HTTPURLResponse)?.statusCode ?? 0
      if error != nil || !(200..<300).contains(code) {
        NSLog("PawBreak: push failed (\(code)): \(String(describing: error))")
      }
    }.resume()
  }

  func cancel() {
    if let a = awake { ProcessInfo.processInfo.endActivity(a) }
    awake = nil
  }
}

final class ReminderNudge: Nudger {
  let events = EKEventStore()
  let key = "NudgeReminderID"

  var ready: Bool {
    // 3 is .fullAccess on macOS 14+ and .authorized on macOS 13.
    EKEventStore.authorizationStatus(for: .reminder).rawValue == 3
  }

  func enable(_ done: @escaping (Bool) -> Void) {
    let finish: (Bool, Error?) -> Void = { ok, _ in DispatchQueue.main.async { done(ok) } }
    if #available(macOS 14, *) {
      events.requestFullAccessToReminders(completion: finish)
    } else {
      events.requestAccess(to: .reminder, completion: finish)
    }
  }

  /// `defaults write io.github.aliir74.PawBreak NudgeList -string "<list>"` picks a list
  /// that your iPhone sees. Otherwise the default Reminders list is used.
  var list: EKCalendar? {
    if let name = store.string(forKey: "NudgeList"),
      let match = events.calendars(for: .reminder).first(where: { $0.title == name })
    {
      return match
    }
    return events.defaultCalendarForNewReminders()
  }

  /// Created when the walk starts, so iCloud has minutes to deliver it before the alarm.
  func start(until date: Date) {
    cancel()
    guard ready, let list else { return }
    let r = EKReminder(eventStore: events)
    r.calendar = list
    r.title = "🐾 Walk complete. Hermes and Misha saved your gems."
    r.notes = "From PawBreak. It removes this reminder when your next walk starts."
    r.timeZone = TimeZone.current
    r.dueDateComponents = Calendar.current.dateComponents(
      [.timeZone, .year, .month, .day, .hour, .minute, .second], from: date)
    r.addAlarm(EKAlarm(absoluteDate: date))
    do {
      try events.save(r, commit: true)
      store.set(r.calendarItemIdentifier, forKey: key)
    } catch {
      NSLog("PawBreak: could not save the walk reminder: \(error)")
    }
  }

  /// The alarm fires on its own. Deleting now could pull the alert back off the Watch.
  func finish() {}

  /// Removes the last reminder PawBreak made, whether it is still pending or already fired.
  func cancel() {
    guard let id = store.string(forKey: key) else { return }
    store.removeObject(forKey: key)
    guard ready, let r = events.calendarItem(withIdentifier: id) as? EKReminder else { return }
    do { try events.remove(r, commit: true) } catch {
      NSLog("PawBreak: could not remove the walk reminder: \(error)")
    }
  }
}
