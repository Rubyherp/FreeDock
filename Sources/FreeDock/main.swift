import Cocoa

private let appDelegate = AppDelegate()
let app = NSApplication.shared

// One dock process per bundle id: a second copy duplicates the menu-bar item,
// cannot register the same global shortcuts, and races the first on the config.
if let existing = NSRunningApplication.runningApplications(
  withBundleIdentifier: Bundle.main.bundleIdentifier ?? "com.freedock.app"
).first(where: { $0.processIdentifier != getpid() }) {
  existing.activate()
  exit(0)
}

app.delegate = appDelegate
app.mainMenu = ApplicationMenu.make()
_ = NSApplicationMain(CommandLine.argc, CommandLine.unsafeArgv)
