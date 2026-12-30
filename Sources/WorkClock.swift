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
  meetingActive(deviceInUse: callDeviceInUse(), assertions: processAssertions())
}
func meetingActive(deviceInUse: Bool, assertions: [NSNumber: [[String: Any]]]?) -> Bool {
  deviceInUse || assertions.map(hasActiveWebRTC) == true
}
private func processAssertions() -> [NSNumber: [[String: Any]]]? {
  var raw: Unmanaged<CFDictionary>?
  IOPMCopyAssertionsByProcess(&raw)
  return raw?.takeRetainedValue() as? [NSNumber: [[String: Any]]]
}

// No capture session, device stream or recording is opened.
private func callDeviceInUse() -> Bool {
  callDeviceInUse(
    camera: inUseElsewhere(.video), microphone: inUseElsewhere(.audio), processes: audioProcesses())
}
/// Core Audio reports input activity separately from playback, including non-default mics.
/// Without its process list, any use of the default microphone counts.
func callDeviceInUse(
  camera: Bool, microphone: Bool, processes: [AudioObjectID]?,
  recording: (AudioObjectID) -> Bool = isRecording,
  bundle: (AudioObjectID) -> String? = audioBundleID
) -> Bool {
  if camera { return true }
  guard let processes else { return microphone }
  return processes.contains { recording($0) && bundle($0).map(isCallClient) == true }
}
private func inUseElsewhere(_ media: AVMediaType) -> Bool {
  AVCaptureDevice.default(for: media)?.isInUseByAnotherApplication == true
}

/// The processes Core Audio knows, or nil when it does not answer. The list needs macOS 14.2.
func audioProcesses(
  supported: Bool = ProcessInfo.processInfo.isOperatingSystemAtLeast(
    OperatingSystemVersion(majorVersion: 14, minorVersion: 2, patchVersion: 0))
) -> [AudioObjectID]? {
  guard supported else { return nil }
  return audioObjects(
    AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyProcessObjectList)
}
func isRecording(_ process: AudioObjectID) -> Bool {
  audioFlag(process, AudioObjectPropertySelector(kAudioProcessPropertyIsRunningInput))
}
func audioBundleID(_ process: AudioObjectID) -> String? {
  audioString(process, AudioObjectPropertySelector(kAudioProcessPropertyBundleID))
}

private func globalAddress(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
  AudioObjectPropertyAddress(
    mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal,
    mElement: kAudioObjectPropertyElementMain)
}
func audioObjects(
  _ object: AudioObjectID, _ selector: AudioObjectPropertySelector
) -> [AudioObjectID]? {
  var address = globalAddress(selector)
  var size: UInt32 = 0
  AudioObjectGetPropertyDataSize(object, &address, 0, nil, &size)
  var found = [AudioObjectID](
    repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.stride)
  guard !found.isEmpty,
    AudioObjectGetPropertyData(object, &address, 0, nil, &size, &found) == noErr
  else { return nil }
  return found
}
func audioFlag(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector) -> Bool {
  var address = globalAddress(selector)
  var value: UInt32 = 0
  var size = UInt32(MemoryLayout.size(ofValue: value))
  // A failed read leaves the value at zero.
  AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value)
  return value != 0
}
func audioString(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector) -> String? {
  var address = globalAddress(selector)
  var value: Unmanaged<CFString>?
  var size = UInt32(MemoryLayout.size(ofValue: value))
  AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value)
  return value?.takeRetainedValue() as String?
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
  init(detect: @escaping () -> Bool = { meetingActive() }) {
    timer.schedule(deadline: .now(), repeating: 1, leeway: .milliseconds(150))
    timer.setEventHandler { [weak self] in
      let detected = detect()
      DispatchQueue.main.async { [weak self] in self?.active = detected }
    }
    timer.resume()
  }
  deinit { timer.cancel() }
}
