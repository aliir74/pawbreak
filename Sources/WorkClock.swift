import AVFoundation
import CoreAudio
import IOKit.pwr_mgt

// Browser audio and calls can run in a helper process. Do not let background mic listeners
// such as system dictation suppress every reminder.
func isCallClient(_ bundleID: String) -> Bool {
  let id = bundleID.lowercased()
  let clients = [
    "us.zoom", "com.microsoft.teams", "com.microsoft.teams2", "com.tinyspeck.slackmacgap",
    "com.apple.facetime", "com.apple.avconferenced", "com.cisco.webex",
    "com.cisco.webexmeetingsapp",
    "com.hnc.discord", "net.whatsapp.whatsapp", "org.whispersystems.signal-desktop",
    "ru.keepcoder.telegram", "org.telegram.desktop", "com.apple.safari", "com.apple.webkit",
    "com.google.chrome", "org.chromium.chromium", "org.mozilla.firefox", "com.microsoft.edgemac",
    "com.brave.browser", "company.thebrowser.browser", "app.zen-browser.zen", "com.ardia.browser",
  ]
  return clients.contains { id == $0 || id.hasPrefix($0 + ".") }
}

// Chromium keeps this power assertion while connected, even with the mic and camera off.
// Ordinary playback and display wake locks are not meeting signals.
func hasActiveWebRTC(_ assertions: [NSNumber: [[String: Any]]]) -> Bool {
  assertions.values.contains { entries in
    entries.contains {
      $0[kIOPMAssertionNameKey] as? String == "WebRTC has active PeerConnections"
        && $0[kIOPMAssertionLevelKey] as? Int == kIOPMAssertionLevelOn
    }
  }
}

func meetingActive() -> Bool {
  if callDeviceInUse() { return true }
  var raw: Unmanaged<CFDictionary>?
  guard IOPMCopyAssertionsByProcess(&raw) == kIOReturnSuccess,
    let assertions = raw?.takeRetainedValue() as? [NSNumber: [[String: Any]]]
  else { return false }
  return hasActiveWebRTC(assertions)
}

// No capture session, device stream or recording is opened.
private func callDeviceInUse() -> Bool {
  if AVCaptureDevice.default(for: .video)?.isInUseByAnotherApplication == true { return true }
  // Core Audio reports input activity separately from playback, including non-default mics.
  if #available(macOS 14.2, *) {
    let system = AudioObjectID(kAudioObjectSystemObject)
    var list = AudioObjectPropertyAddress(
      mSelector: kAudioHardwarePropertyProcessObjectList, mScope: kAudioObjectPropertyScopeGlobal,
      mElement: kAudioObjectPropertyElementMain)
    var size: UInt32 = 0
    if AudioObjectGetPropertyDataSize(system, &list, 0, nil, &size) == noErr && size > 0 {
      var processes = [AudioObjectID](
        repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.stride)
      if AudioObjectGetPropertyData(system, &list, 0, nil, &size, &processes) == noErr {
        var input = AudioObjectPropertyAddress(
          mSelector: kAudioProcessPropertyIsRunningInput, mScope: kAudioObjectPropertyScopeGlobal,
          mElement: kAudioObjectPropertyElementMain)
        return processes.contains { process in
          var active: UInt32 = 0
          var length = UInt32(MemoryLayout.size(ofValue: active))
          guard AudioObjectGetPropertyData(process, &input, 0, nil, &length, &active) == noErr,
            active != 0
          else { return false }
          var bundle = AudioObjectPropertyAddress(
            mSelector: kAudioProcessPropertyBundleID, mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
          var value: Unmanaged<CFString>?
          length = UInt32(MemoryLayout.size(ofValue: value))
          guard AudioObjectGetPropertyData(process, &bundle, 0, nil, &length, &value) == noErr,
            let value
          else { return false }
          return isCallClient(value.takeRetainedValue() as String)
        }
      }
    }
  }
  return AVCaptureDevice.default(for: .audio)?.isInUseByAnotherApplication == true
}

struct WorkClock {
  static let interval = 20 * 60
  static let snoozeMinutes = 5
  static let warning = 30
  var remaining = interval
  private(set) var away = false
  private(set) var held = false
  private var grace = 0
  private var creditedAbsence = false
  private var lastPassiveWork: Date?

  var warningSeconds: Int? { !away && !held && remaining <= Self.warning ? remaining : nil }
  enum Event { case none, invite, naturalBreak }

  mutating func restartInterval() {
    // Keep the playback cutoff, but allow a new absence after the invitation.
    creditedAbsence = false
    remaining = Self.interval
    grace = 0
    held = false
    away = false
  }

  mutating func notePassiveWork(at now: Date) {
    lastPassiveWork = now
    creditedAbsence = false
  }

  mutating func snooze() {
    remaining = Self.snoozeMinutes * 60
    grace = 0
  }

  mutating func hold() {
    held = true
    away = false
    grace = 0
  }

  mutating func tick(at now: Date, idle: Double, video: Bool, meeting: Bool) -> Event {
    if meeting {
      hold()
      remaining = max(0, remaining - 1)
      return .none
    }
    // Calls and playback count as work even with no input. Each ends the previous absence.
    if held || video {
      notePassiveWork(at: now)
    }
    if held {
      held = false
      // Give an overdue walk one minute, including a fresh 30-second warning.
      remaining = max(60, remaining)
    }
    // A quiet call isn't an idle break. After it ends, wait for input if the desk is empty.
    away = idle >= 60 && !video
    if idle < 60 { creditedAbsence = false }
    if away {
      let idleTime = min(idle, lastPassiveWork.map { now.timeIntervalSince($0) } ?? idle)
      if idleTime >= 300 && !creditedAbsence {
        creditedAbsence = true
        remaining = Self.interval
        grace = 0
        return .naturalBreak
      }
      return .none
    }
    remaining = max(0, remaining - 1)
    guard remaining == 0 else { return .none }
    if idle >= 2 || grace >= 30 { return .invite }
    grace += 1
    return .none
  }
}

// Discovering an audio device for the first time can block for a second.
final class MeetingMonitor {
  private let timer = DispatchSource.makeTimerSource(
    queue: DispatchQueue(label: "PawBreak.meetings", qos: .utility))
  private(set) var active = false
  init() {
    timer.schedule(deadline: .now(), repeating: 1, leeway: .milliseconds(150))
    timer.setEventHandler { [weak self] in
      let detected = meetingActive()
      DispatchQueue.main.async { [weak self] in self?.active = detected }
    }
    timer.resume()
  }
  deinit { timer.cancel() }
}
