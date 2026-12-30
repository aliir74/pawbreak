import Cocoa

@testable import PawBreak

/// The app's own `main.swift`, renamed by the build so both can live in one binary.
@_silgen_name("pawbreak_main")
func pawbreakMain(
  _ argc: Int32, _ argv: UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>
) -> Int32

_ = QuietApp.shared
Fronted.intercept()
useFreshStore()

// These two spin the run loop, so they go before any test creates a one-second work timer.
testMeetingMonitor()
testPushNudge()

useFreshStore()
let breaks = Breaks()
breaks.item.isVisible = false
breaks.setup()
runUITests(breaks)
testProgress()
testAbsences()
testBrowserMeeting()
testReturnActions()
testReminderNudge()
testNudgeSettings()
testMeetingProbes()
testControls()
testDrawing()
testBook()
testTimers()
testSettingsAndAlerts()
testLaunch()

useFreshStore()
_ = pawbreakMain(CommandLine.argc, CommandLine.unsafeArgv)
precondition(QuietApp.quiet.takeLog() == ["run"], "main.swift starts the app")

useFreshStore()
print("PASS: all PawBreak tests")
exit(0)
