import EventKit
import Foundation

/// Tells another device when a walk is over. The Watch mirrors iPhone alerts, not Mac ones,
/// so the nudge travels as a Reminders alarm that iCloud syncs to the iPhone ahead of time.
protocol Nudger: AnyObject {
  var ready: Bool { get }
  func enable(_ done: @escaping (Bool) -> Void)
  func schedule(at date: Date)
  func cancel()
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
  func schedule(at date: Date) {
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
