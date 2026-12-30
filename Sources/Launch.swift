import Cocoa

/// True when another copy of the app with this bundle identifier is already running.
func isAlreadyRunning(_ bundleID: String?) -> Bool {
  guard let bundleID else { return false }
  return NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).contains {
    $0.processIdentifier != ProcessInfo.processInfo.processIdentifier && !$0.isTerminated
  }
}

func launch(alreadyRunning: Bool) {
  app.setActivationPolicy(.accessory)
  guard !alreadyRunning else {
    app.terminate(nil)
    return
  }
  let breaks = Breaks()
  breaks.setup()
  withExtendedLifetime(breaks) { app.run() }
}
