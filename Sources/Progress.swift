import Foundation

enum Goodie: String, Codable, CaseIterable {
  case bows, crowns, fireflies, aurora

  var scenery: Bool { self == .fireflies || self == .aurora }
  var title: String {
    switch self {
    case .bows: return "Berry bows"
    case .crowns: return "Trail crowns"
    case .fireflies: return "Firefly woods"
    case .aurora: return "Northern lights"
    }
  }
  var price: Int {
    switch self {
    case .bows: return 10
    case .crowns: return 20
    case .fireflies: return 15
    case .aurora: return 30
    }
  }
}

struct WalkDay: Codable, Equatable {
  var scheduled = 0, manual = 0, skipped = 0, early = 0, away = 0
  var finished: Int { scheduled + manual }
}

struct Progress: Codable {
  var trails = 0
  // Keep actual prices paid so catalog changes never reprice previous purchases.
  private var purchases: [String: Int] = [:]
  // A newer release may have equipped an item this version doesn't know yet.
  private var accessoryID: String?
  private var sceneryID: String?
  var accessory: Goodie? { accessoryID.flatMap(Goodie.init(rawValue:)) }
  var scenery: Goodie? { sceneryID.flatMap(Goodie.init(rawValue:)) }
  private var days: [String: WalkDay] = [:]

  private enum CodingKeys: String, CodingKey {
    case trails, purchases, days
    case accessoryID = "accessory"
    case sceneryID = "scenery"
  }

  var gems: Int { trails * 5 - purchases.values.reduce(0, +) }
  func owns(_ item: Goodie) -> Bool { purchases[item.rawValue] != nil }
  func equipped(_ item: Goodie) -> Bool { item == accessory || item == scenery }

  mutating func choose(_ item: Goodie) {
    if !owns(item) {
      guard gems >= item.price else { return }
      purchases[item.rawValue] = item.price
    }
    let selection = equipped(item) ? nil : item.rawValue
    if item.scenery { sceneryID = selection } else { accessoryID = selection }
  }

  // A walk belongs to the local day on which it ended, even after a time zone change.
  private func key(_ date: Date) -> String {
    let c = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
    return "\(c.year!)-\(c.month!)-\(c.day!)"
  }
  func week(ending today: Date) -> [(date: Date, day: WalkDay)] {
    let calendar = Calendar(identifier: .gregorian)
    return (-6...0).map {
      let date = calendar.date(byAdding: .day, value: $0, to: today)!
      return (date, days[key(date)] ?? WalkDay())
    }
  }
  mutating func record(_ event: WritableKeyPath<WalkDay, Int>, at date: Date) {
    if event == \.scheduled || event == \.manual { trails += 1 }
    days[key(date), default: WalkDay()][keyPath: event] += 1
    prune(at: date)
  }
  mutating func prune(at date: Date) {
    let keep = Set(week(ending: date).map { key($0.date) })
    days = days.filter { keep.contains($0.key) }
  }
  mutating func clearJournal() { days.removeAll() }

  static func load(from defaults: UserDefaults) -> Progress {
    if let data = defaults.data(forKey: "progress.v1") {
      do {
        return try PropertyListDecoder().decode(Progress.self, from: data)
      } catch {
        // Keep the unmodified data before startup pruning writes a fresh save.
        defaults.set(data, forKey: "progress.recovery.v1")
        NSLog("Retained unreadable PawBreak progress for recovery: %@", error.localizedDescription)
      }
    }
    var progress = Progress()
    progress.trails = defaults.integer(forKey: "trails")
    return progress
  }
  func encoded() throws -> Data { try PropertyListEncoder().encode(self) }
  func save(to defaults: UserDefaults, encode: (Progress) throws -> Data = { try $0.encoded() }) {
    do {
      defaults.set(try encode(self), forKey: "progress.v1")
      defaults.set(trails, forKey: "trails")
    } catch {
      NSLog("Could not save PawBreak progress: %@", error.localizedDescription)
    }
  }
}
