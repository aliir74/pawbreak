import Cocoa

app.setActivationPolicy(.accessory)
#if !UITEST
  if let id = Bundle.main.bundleIdentifier,
    NSRunningApplication.runningApplications(withBundleIdentifier: id).contains(where: {
      $0.processIdentifier != ProcessInfo.processInfo.processIdentifier && !$0.isTerminated
    })
  {
    exit(0)
  }
#endif
let breaks = Breaks()
breaks.setup()
#if UITEST
  runUITests(breaks)
#endif
app.run()
